import Foundation
import Research
import Testing

@main
enum ResearchTestCLI {
    static func main() async {
        let output = ClosureTestTextOutput { text in
            FileHandle.standardOutput.write(Data(text.utf8))
        }
        let reporter = PlainTextTestReporter(
            verbose: CommandLine.arguments.contains("--verbose"),
            output: output
        )
        let result = await TestRunner.run(ResearchTestSuite.suite, sink: reporter)
        Foundation.exit(result.isFailure ? 1 : 0)
    }
}

enum ResearchTestSuite {
    static let person = Provenance(.human("A. Writer"), date: "2026-12-20")
    static let model = try! Model(.init(provider: "Provider", name: "Model", generation: "1.0", identifier: "model-x"))
    static let assisted = Provenance(.assisted(human: "A. Writer", model: model), date: "2026-12-19")
    static let agent = Provenance(.agent(model: model, run: "run-1"), date: "2026-12-21")
    static let checked = QuoteCheck.event(date: "2026-12-21")

    static func finding(
        _ id: ResearchID,
        by provenance: Provenance = assisted,
        quote: String? = "Een herhaald commando kost een punt.",
        basis: Basis = .authoritative,
        review: [ReviewEvent] = []
    ) -> Finding {
        Finding(id: id, source: "rules.book", title: "Repeat", claim: "A repeated command costs a point.", quote: quote.map { Quote($0, language: "nl") }, locator: "p. 4", basis: basis, provenance: provenance, review: review)
    }

    static func statement(
        _ id: ResearchID,
        grounds: [Statement.Ground],
        by provenance: Provenance = assisted,
        confidence: Statement.Confidence = .medium,
        review: [ReviewEvent] = []
    ) -> Statement {
        Statement(id: id, kind: .correction, title: "Repeats", body: "Only the repeat costs.", assumption: "Every command costs.", grounds: grounds, confidence: confidence, provenance: provenance, review: review)
    }

    static func errors(
        _ notebook: Notebook,
        sources: Set<String>? = nil
    ) -> [String] {
        notebook.diagnostics(sources: sources).filter { $0.severity == .error }.map(\.message)
    }

    static let suite = TestSuite(
        "research",
        title: "Research tests"
    ) {
        idSuite
        standingSuite
        rulesSuite
        feedSuite
        quoteSuite
        codingSuite
    }

    static let idSuite = TestSuite(
        "ids",
        title: "Ids: lowercase, dotted, stable",
        tags: ["research"]
    ) {
        Test("valid and invalid ids") {
            let valid = "ph1-2025.afd3.repeat_command"
            try Expect.equal(try ResearchID(valid).raw, valid, "valid")
            for bad in ["", "Upper", ".lead", "with space", "a/b", String(repeating: "a", count: 121)] {
                try Expect.true((try? ResearchID(bad)) == nil, "rejects \(bad.prefix(20))")
            }
        }
        Test("a model is complete, trimmed, and labelled") {
            let model = try Model(.init(provider: " Provider ", name: "Flash", generation: "3", variant: "1017", identifier: " "))
            try Expect.equal(model.provider, "Provider", "trimmed")
            try Expect.equal(model.label, "Flash 3 (1017)", "label")
            try Expect.true(model.identifier == nil, "blank identifier dropped")
            try Expect.true((try? Model(.init(provider: "P", name: "", generation: "1"))) == nil, "rejects a nameless model")
            let author = Provenance.Author.agent(model: model, run: "run-1")
            try Expect.true(author.isMachine && author.human == nil && author.model == model, "agent")
        }
    }

    static let standingSuite = TestSuite(
        "standing",
        title: "Standing follows the review events",
        tags: ["research"]
    ) {
        Test("drafted, checked, reviewed, disputed, withdrawn") {
            try Expect.equal(Standing([]), .drafted, "none")
            try Expect.equal(Standing([checked]), .checked, "checked")
            try Expect.equal(Standing([checked, .init(.agreed, by: "A", date: "2026-12-22")]), .reviewed, "agreed")
            // a later check does not undo a person's verdict
            try Expect.equal(Standing([.init(.disputed, by: "A", date: "2026-12-22"), .init(.checked, by: "c", date: "2026-12-23")]), .disputed, "disputed stays")
            try Expect.equal(Standing([.init(.agreed, by: "A", date: "2026-12-22"), .init(.retracted, by: "A", date: "2026-12-20")]), .retracted, "a withdrawal wins")
        }

        Test("questioned until a person settles it; removed is a withdrawal") {
            let doubt = ReviewEvent(.questioned, by: "agent", date: "2026-12-22", note: "Two copies disagree.")
            try Expect.equal(Standing([checked, doubt]), .questioned, "questioned")
            try Expect.equal(Standing([doubt, .init(.agreed, by: "A", date: "2026-12-23")]), .reviewed, "settled by agreement")
            try Expect.equal(Standing([doubt, .corrected(.source, field: "claim", previous: "Old.", by: "A", date: "2026-12-23")]), .reviewed, "settled by correction")
            try Expect.equal(Standing([.init(.agreed, by: "A", date: "2026-12-21"), doubt]), .questioned, "a later doubt reopens it")
            let removed = Standing([.init(.agreed, by: "A", date: "2026-12-21"), .init(.removed, by: "A", date: "2026-12-22", note: "Names a private person.")])
            try Expect.equal(removed, .removed, "removed")
            try Expect.true(removed.isWithdrawn && !Standing.questioned.isWithdrawn, "withdrawn")
        }
    }

    static let rulesSuite = TestSuite(
        "rules",
        title: "The notebook's rules",
        tags: ["research"]
    ) {
        Test("a sound notebook has no diagnostics") {
            let notebook = Notebook(
                findings: [finding("f.one")],
                statements: [statement("s.one", grounds: [.init("f.one")])],
                analyses: [Analysis(id: "a.one", title: "On repeats", href: "/analyses/repeats/", provenance: person, cites: ["s.one", "f.one"])]
            )
            try Expect.equal(notebook.diagnostics(sources: ["rules.book"]).map(\.description), [], "diagnostics")
        }

        Test("duplicates, unresolved grounds, empty grounds, unknown sources") {
            let notebook = Notebook(
                findings: [finding("f.one"), finding("f.one")],
                statements: [statement("s.one", grounds: [.init("f.missing")]), statement("s.two", grounds: [])]
            )
            let found = errors(notebook, sources: ["other"])
            try Expect.true(found.contains("declared more than once"), "duplicate")
            try Expect.true(found.contains("cites f.missing, which is not declared"), "unresolved")
            try Expect.true(found.contains("a statement needs at least one ground"), "no ground")
            try Expect.true(found.contains("names an unknown source rules.book"), "source")
        }

        Test("an agent's finding: must quote, must pass the checks before use") {
            let unquoted = Notebook(findings: [finding("f.agent", by: agent, quote: nil, review: [checked])])
            try Expect.true(errors(unquoted).contains("an agent's finding must quote its source"), "quote")

            let unchecked = Notebook(findings: [finding("f.agent", by: agent)], statements: [statement("s.one", grounds: [.init("f.agent")])])
            try Expect.true(errors(unchecked).contains("rests on f.agent, an agent's finding that has not passed the checks"), "unchecked")

            let passed = Notebook(findings: [finding("f.agent", by: agent, review: [checked])], statements: [statement("s.one", grounds: [.init("f.agent")])])
            try Expect.equal(errors(passed), [], "checked")
        }

        Test("an analysis cites an agent's statement only once a person reviewed it") {
            let draft = statement("s.agent", grounds: [.init("f.one")], by: agent)
            let analysis = Analysis(id: "a.one", title: "T", href: "/t/", provenance: person, cites: ["s.agent"])
            let before = Notebook(findings: [finding("f.one")], statements: [draft], analyses: [analysis])
            try Expect.true(errors(before).contains("cites s.agent, an agent's statement no person has reviewed"), "unreviewed")

            let reviewed = statement("s.agent", grounds: [.init("f.one")], by: agent, review: [.init(.agreed, by: "A. Writer", date: "2026-12-22")])
            try Expect.equal(errors(Notebook(findings: [finding("f.one")], statements: [reviewed], analyses: [analysis])), [], "reviewed")

            // statements may build on an agent's draft: it is a notebook
            let chained = Notebook(findings: [finding("f.one")], statements: [draft, statement("s.next", grounds: [.init("s.agent", .qualifies)], by: agent)])
            try Expect.equal(errors(chained), [], "chained drafts")
        }

        Test("analyses are a person's; cycles and self-grounds are errors") {
            let machine = Notebook(findings: [finding("f.one")], analyses: [Analysis(id: "a.one", title: "T", href: "/t/", provenance: agent, cites: ["f.one"])])
            try Expect.true(errors(machine).contains("an analysis is a person's work, not an agent's"), "agent analysis")

            let cycle = Notebook(findings: [finding("f.one")], statements: [
                statement("s.a", grounds: [.init("f.one"), .init("s.b")]),
                statement("s.b", grounds: [.init("s.c")]),
                statement("s.c", grounds: [.init("s.a")]),
                statement("s.self", grounds: [.init("s.self")]),
            ])
            let found = cycle.diagnostics().filter { $0.severity == .error }
            try Expect.equal(Set(found.filter { $0.message == "its grounds lead back to itself" }.map(\.id.raw)), ["s.a", "s.b", "s.c", "s.self"], "cycle")
            try Expect.true(found.contains { $0.id == "s.self" && $0.message == "cites itself" }, "self")
        }

        Test("withdrawn: replacement required; resting on it warns") {
            let superseded = finding("f.old", review: [.init(.superseded, by: "A", date: "2026-12-22")])
            let notebook = Notebook(findings: [superseded], statements: [statement("s.one", grounds: [.init("f.old")])])
            try Expect.true(errors(notebook).contains("superseded without naming its replacement"), "replacement")
            try Expect.true(notebook.diagnostics().contains { $0.severity == .warning && $0.message == "rests on f.old, which is superseded" }, "warning")
        }

        Test("a correction says what it replaced; doubts and withdrawals say why") {
            let bare = finding("f.one", review: [.init(.corrected, by: "A", date: "2026-12-22", note: "Fixed.")])
            try Expect.true(errors(Notebook(findings: [bare])).contains("corrected without saying what it replaced"), "bare correction")
            let full = finding("f.one", review: [.corrected(.transcription, field: "claim", previous: "A repeated command costs two points.", by: "A", date: "2026-12-22")])
            try Expect.equal(errors(Notebook(findings: [full])), [], "correction with its previous wording")
            try Expect.equal(full.review.first?.correction?.previous, "A repeated command costs two points.", "previous kept")

            for verdict in [ReviewEvent.Verdict.questioned, .disputed, .retracted, .removed] {
                let silent = finding("f.one", review: [.init(verdict, by: "A", date: "2026-12-22")])
                try Expect.true(errors(Notebook(findings: [silent])).contains("\(verdict.rawValue) without a note saying why"), "\(verdict.rawValue) needs a note")
            }
            let misplaced = finding("f.one", review: [ReviewEvent(.agreed, by: "A", date: "2026-12-22", correction: Correction(.source, field: "claim", previous: "x"))])
            try Expect.true(errors(Notebook(findings: [misplaced])).contains("a agreed event carries a correction"), "correction only on corrected")

            let questioned = finding("f.one", review: [.init(.questioned, by: "agent", date: "2026-12-22", note: "Two copies disagree.")])
            let resting = Notebook(findings: [questioned], statements: [statement("s.one", grounds: [.init("f.one")])])
            try Expect.true(resting.diagnostics().contains { $0.severity == .warning && $0.message == "rests on f.one, which is questioned" }, "resting on a questioned item warns")
        }

        Test("a removed item keeps its address and its reasons, not its words") {
            let gone = finding("f.gone", review: [.init(.removed, by: "A", date: "2026-12-22", note: "Names a private person.")])
            let said = statement("s.gone", grounds: [.init("f.one")], review: [.init(.removed, by: "A", date: "2026-12-22", note: "Rights.")])
            let shown = Notebook(findings: [finding("f.one"), gone], statements: [said]).redactingRemoved
            try Expect.equal(shown.findings.map(\.id.raw), ["f.one", "f.gone"], "ids kept")
            try Expect.equal(shown.findings[0], finding("f.one"), "others untouched")
            try Expect.true(shown.findings[1].claim.isEmpty && shown.findings[1].quote == nil && shown.findings[1].locator == nil && shown.findings[1].title == "Removed finding", "finding's words gone")
            try Expect.equal(shown.findings[1].review.last?.note, "Names a private person.", "reason kept")
            try Expect.true(shown.statements[0].body.isEmpty && shown.statements[0].assumption == nil && shown.statements[0].title == "Removed statement", "statement's words gone")
            try Expect.equal(shown.statements[0].standing, .removed, "still removed")
        }

        Test("basis: inferred has no quote; high confidence needs strong evidence") {
            let inferredQuoted = Notebook(findings: [finding("f.one", basis: .inferred)])
            try Expect.true(errors(inferredQuoted).contains { $0.hasPrefix("an inferred finding has no quote") }, "inferred with a quote")
            let agentInferred = Notebook(findings: [finding("f.sum", by: agent, quote: nil, basis: .inferred, review: [checked])])
            try Expect.equal(errors(agentInferred), [], "an agent may infer without a quote")
            let onInference = Notebook(findings: [finding("f.sum", by: agent, quote: nil, basis: .inferred)], statements: [statement("s.one", grounds: [.init("f.sum")])])
            try Expect.equal(errors(onInference), [], "resting on an agent's inference is not an error")
            try Expect.true(onInference.diagnostics().contains { $0.severity == .warning && $0.message == "rests on f.sum, an agent's inference that nothing has checked" }, "but it warns")

            let weak = Notebook(findings: [finding("f.club", basis: .secondary), finding("f.sum", quote: nil, basis: .inferred)],
                statements: [statement("s.one", grounds: [.init("f.club"), .init("f.sum")], confidence: .high)])
            try Expect.true(errors(weak).contains("high confidence needs a supporting ground that is strong evidence"), "high on weak evidence")
            let context = Notebook(findings: [finding("f.one"), finding("f.club", basis: .secondary)],
                statements: [statement("s.one", grounds: [.init("f.club"), .init("f.one", .context)], confidence: .high)])
            try Expect.true(errors(context).contains("high confidence needs a supporting ground that is strong evidence"), "context does not carry it")
            let strong = Notebook(findings: [finding("f.one"), finding("f.club", basis: .secondary)],
                statements: [
                    statement("s.one", grounds: [.init("f.club"), .init("f.one")], confidence: .high),
                    statement("s.two", grounds: [.init("s.one")], confidence: .high),
                    statement("s.three", grounds: [.init("f.club")], confidence: .medium),
                ])
            try Expect.equal(errors(strong), [], "strong evidence, or a statement of high confidence")
            try Expect.true(Basis.allCases.filter(\.isStrong) == [.authoritative, .translation, .contemporary, .scholarly, .minutes], "strong bases")
        }
    }

    static let feedSuite = TestSuite(
        "feed",
        title: "Feeds and citations",
        tags: ["research"]
    ) {
        Test("machine and human feeds, newest first; citations") {
            let notebook = Notebook(
                findings: [finding("f.one"), finding("f.agent", by: agent, review: [checked])],
                statements: [statement("s.one", grounds: [.init("f.one"), .init("f.agent")])],
                analyses: [Analysis(id: "a.one", title: "T", href: "/t/", provenance: person, cites: ["s.one"])]
            )
            try Expect.equal(notebook.feed(machine: true).map(\.id.raw), ["f.agent"], "machine")
            try Expect.equal(notebook.feed(machine: false).map(\.id.raw), ["a.one", "f.one", "s.one"], "people, newest first")
            try Expect.equal(notebook.citations(of: "f.one").map(\.id.raw), ["s.one"], "cited by")
            try Expect.equal(notebook.citations(of: "s.one").map(\.id.raw), ["a.one"], "used in")
        }
    }

    static let quoteSuite = TestSuite(
        "quotes",
        title: "The quote check: verbatim, forgiving only of layout",
        tags: ["research"]
    ) {
        Test("layout differences pass; a paraphrase does not") {
            let text = "Art. 4\n“Een  herhaald\ncommando” kost een pu\u{00AD}nt – altijd."
            let findings = [
                finding("f.layout", quote: "\"Een herhaald commando\" kost een punt - altijd."),
                finding("f.paraphrase", quote: "Een tweede commando kost een punt."),
                finding("f.none", quote: nil),
            ]
            let results = QuoteCheck.check(findings) { $0 == "rules.book" ? text : nil }
            try Expect.equal(results["f.layout"], .verified, "layout")
            try Expect.equal(results["f.paraphrase"], .missing, "paraphrase")
            try Expect.equal(results["f.none"], .noQuote, "no quote")
            try Expect.equal(QuoteCheck.check([finding("f.x")]) { _ in nil }["f.x"], .noText, "no text")
        }
    }

    static let codingSuite = TestSuite(
        "coding",
        title: "Data files: decode through the invariants",
        tags: ["research"]
    ) {
        Test("a notebook file round-trips; a bad id is rejected") {
            let json = """
            {"statements": [{"id": "s.one", "kind": "hypothesis", "title": "T", "body": "B",
              "grounds": [{"target": "f.one", "relation": "supports"}], "confidence": "low",
              "provenance": {"author": {"agent": {"model": {"provider": "Provider", "name": "Model", "generation": "1.0", "identifier": "model-x"}, "run": "run-1"}}, "date": "2026-12-21"}}],
             "findings": [{"id": "f.one", "source": "rules.book", "title": "T", "claim": "C",
              "quote": {"text": "Q", "language": "nl"}, "basis": "authoritative", "provenance": {"author": {"human": {"_0": "A"}}, "date": "2026-12-20"}}]}
            """
            let notebook = try JSONDecoder().decode(Notebook.self, from: Data(json.utf8))
            try Expect.equal(notebook.statements.first?.provenance.author.isMachine, true, "agent")
            try Expect.equal(notebook.findings.first?.review, [], "review defaults")
            try Expect.equal(notebook.analyses.count, 0, "analyses default")
            let again = try JSONDecoder().decode(Notebook.self, from: JSONEncoder().encode(notebook))
            try Expect.equal(again.statements, notebook.statements, "round trip")

            let unsure = json.replacingOccurrences(of: ", \"confidence\": \"low\"", with: "")
            try Expect.true((try? JSONDecoder().decode(Notebook.self, from: Data(unsure.utf8))) == nil, "a statement without confidence is rejected")
            let baseless = json.replacingOccurrences(of: "\"basis\": \"authoritative\", ", with: "")
            try Expect.true((try? JSONDecoder().decode(Notebook.self, from: Data(baseless.utf8))) == nil, "a finding without basis is rejected")

            try Expect.equal(notebook.findings.first?.quote?.shown, "Q", "a quote shows unless withheld")
            let held = Quote("Les mots du règlement.", language: "fr", withheld: true)
            try Expect.true(held.shown == nil && held.text == "Les mots du règlement.", "a withheld quote keeps its words, shows none")
            try Expect.equal(try JSONDecoder().decode(Quote.self, from: JSONEncoder().encode(held)), held, "withheld round-trips")

            let bad = json.replacingOccurrences(of: "\"s.one\"", with: "\"S One\"")
            try Expect.true((try? JSONDecoder().decode(Notebook.self, from: Data(bad.utf8))) == nil, "bad id")
        }
    }
}
