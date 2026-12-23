/// Every finding, statement and analysis of one body of research, with
/// the rules that keep it honest. A site builds one notebook, asks it for
/// `diagnostics` in its tests (none may be errors), and renders from it:
/// the feeds, an item's grounds, and what cites it.
public struct Notebook: Sendable, Codable {
    public var findings: [Finding]
    public var statements: [Statement]
    public var analyses: [Analysis]

    public init(
        findings: [Finding] = [],
        statements: [Statement] = [],
        analyses: [Analysis] = []
    ) {
        self.findings = findings
        self.statements = statements
        self.analyses = analyses
    }

    private enum CodingKeys: String, CodingKey {
        case findings, statements, analyses
    }

    /// A data file may hold any of the three lists.
    public init(
        from decoder: Decoder
    ) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            findings: try c.decodeIfPresent([Finding].self, forKey: .findings) ?? [],
            statements: try c.decodeIfPresent([Statement].self, forKey: .statements) ?? [],
            analyses: try c.decodeIfPresent([Analysis].self, forKey: .analyses) ?? []
        )
    }

    /// Several notebooks as one (a site's KNPV findings, its agents' files).
    public static func merged(
        _ notebooks: [Notebook]
    ) -> Notebook {
        Notebook(
            findings: notebooks.flatMap(\.findings),
            statements: notebooks.flatMap(\.statements),
            analyses: notebooks.flatMap(\.analyses)
        )
    }

    /// The notebook as it may be shown: an item that was removed keeps
    /// its id, source, provenance and review, so its address still answers
    /// and says why, but its words are gone (title, claim, quote, body).
    /// Build pages from this, never from the raw notebook.
    public var redactingRemoved: Notebook {
        Notebook(
            findings: findings.map { finding in
                guard finding.standing == .removed else { return finding }
                return Finding(id: finding.id, source: finding.source, title: "Removed finding", claim: "", basis: finding.basis, provenance: finding.provenance, review: finding.review)
            },
            statements: statements.map { statement in
                guard statement.standing == .removed else { return statement }
                return Statement(id: statement.id, kind: statement.kind, title: "Removed statement", body: "", grounds: statement.grounds, confidence: statement.confidence, provenance: statement.provenance, review: statement.review)
            },
            analyses: analyses
        )
    }

    /// One item of any layer.
    public enum Item: Sendable, Hashable {
        case finding(Finding)
        case statement(Statement)
        case analysis(Analysis)

        public var id: ResearchID {
            switch self {
            case .finding(let f): f.id
            case .statement(let s): s.id
            case .analysis(let a): a.id
            }
        }

        public var provenance: Provenance {
            switch self {
            case .finding(let f): f.provenance
            case .statement(let s): s.provenance
            case .analysis(let a): a.provenance
            }
        }

        /// An analysis has no review of its own: its author answers for it.
        public var standing: Standing {
            switch self {
            case .finding(let f): f.standing
            case .statement(let s): s.standing
            case .analysis: .reviewed
            }
        }

        /// What the item rests on.
        public var cites: [ResearchID] {
            switch self {
            case .finding: []
            case .statement(let s): s.grounds.map(\.target)
            case .analysis(let a): a.cites
            }
        }
    }

    public var items: [Item] {
        findings.map(Item.finding) + statements.map(Item.statement) + analyses.map(Item.analysis)
    }

    public subscript(
        id: ResearchID
    ) -> Item? {
        index[id]
    }

    private var index: [ResearchID: Item] {
        Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// The items that cite `id`, in declaration order: its "cited by" and
    /// "used in".
    public func citations(
        of id: ResearchID
    ) -> [Item] {
        items.filter { $0.cites.contains(id) }
    }

    /// The items for a feed, newest first; `machine` picks the agents'
    /// work (true) or the people's (false), nil both.
    public func feed(
        machine: Bool? = nil
    ) -> [Item] {
        items
            .filter { item in machine.map { $0 == item.provenance.author.isMachine } ?? true }
            .enumerated()
            .sorted { ($0.element.provenance.date, -$0.offset) > ($1.element.provenance.date, -$1.offset) }
            .map(\.element)
    }

    // MARK: - the rules

    public struct Diagnostic: Sendable, Hashable, CustomStringConvertible {
        public enum Severity: String, Sendable, Hashable {
            case error
            case warning
        }

        public let severity: Severity
        public let id: ResearchID
        public let message: String

        public var description: String {
            "\(severity.rawValue): \(id): \(message)"
        }
    }

    /// Every broken rule. `sources`, when given, is the set of reference
    /// ids a finding may name.
    ///
    /// - ids are unique across the layers;
    /// - every ground and citation resolves, nothing cites itself, and the
    ///   statements' grounds have no cycle;
    /// - every statement has a ground;
    /// - an agent's finding quotes its source and has passed the checks
    ///   before anything rests on it (resting on an agent's inference,
    ///   which has no quote to check, is a warning);
    /// - an analysis is a person's, and cites an agent's statement only
    ///   once a person has reviewed it;
    /// - an `inferred` finding quotes nothing (and is the one kind of
    ///   finding an agent may make without a quote);
    /// - a statement of high confidence has a supporting ground that is
    ///   strong evidence, or another statement of high confidence;
    /// - a superseded item names its resolving replacement, a correction
    ///   says what it replaced, and a questioning, dispute, retraction or
    ///   removal says why;
    /// - resting on a withdrawn, disputed or questioned item is a warning.
    public func diagnostics(
        sources: Set<String>? = nil
    ) -> [Diagnostic] {
        var found: [Diagnostic] = []
        func error(_ id: ResearchID, _ message: String) { found.append(.init(severity: .error, id: id, message: message)) }
        func warning(_ id: ResearchID, _ message: String) { found.append(.init(severity: .warning, id: id, message: message)) }

        var seen: Set<ResearchID> = []
        for item in items where !seen.insert(item.id).inserted {
            error(item.id, "declared more than once")
        }
        let index = self.index

        for finding in findings {
            if let sources, !sources.contains(finding.source) {
                error(finding.id, "names an unknown source \(finding.source)")
            }
            if finding.provenance.author.isMachine, finding.quote == nil, finding.basis != .inferred {
                error(finding.id, "an agent's finding must quote its source")
            }
            if finding.basis == .inferred, finding.quote != nil {
                error(finding.id, "an inferred finding has no quote: what the source says in so many words is not inferred")
            }
        }

        for item in items {
            if case .statement(let s) = item, s.grounds.isEmpty {
                error(s.id, "a statement needs at least one ground")
            }
            if case .statement(let s) = item, s.confidence == .high {
                let carried = s.grounds.contains { ground in
                    guard ground.relation == .supports, let cited = index[ground.target] else { return false }
                    switch cited {
                    case .finding(let f): return f.basis.isStrong
                    case .statement(let other): return other.confidence == .high
                    case .analysis: return false
                    }
                }
                if !carried {
                    error(s.id, "high confidence needs a supporting ground that is strong evidence")
                }
            }
            if case .analysis(let a) = item, a.provenance.author.isMachine {
                error(a.id, "an analysis is a person's work, not an agent's")
            }
            for target in item.cites {
                guard target != item.id else {
                    error(item.id, "cites itself")
                    continue
                }
                guard let cited = index[target] else {
                    error(item.id, "cites \(target), which is not declared")
                    continue
                }
                if case .analysis = cited {
                    error(item.id, "cites the analysis \(target); analyses are cited by pages, not by items")
                }
                let standing = cited.standing
                if cited.provenance.author.isMachine {
                    if case .finding(let found) = cited, standing == .drafted {
                        if found.basis == .inferred {
                            // nothing of the source's to check it against
                            warning(item.id, "rests on \(target), an agent's inference that nothing has checked")
                        } else {
                            error(item.id, "rests on \(target), an agent's finding that has not passed the checks")
                        }
                    }
                    if case .analysis = item, case .statement = cited, standing != .reviewed {
                        error(item.id, "cites \(target), an agent's statement no person has reviewed")
                    }
                }
                if standing.isWithdrawn {
                    warning(item.id, "rests on \(target), which is \(standing.rawValue)")
                } else if standing == .disputed || standing == .questioned {
                    warning(item.id, "rests on \(target), which is \(standing.rawValue)")
                }
            }
        }

        for item in items {
            let events: [ReviewEvent]
            switch item {
            case .finding(let f): events = f.review
            case .statement(let s): events = s.review
            case .analysis: events = []
            }
            for event in events {
                if event.verdict == .corrected, event.correction == nil {
                    error(item.id, "corrected without saying what it replaced")
                }
                if event.verdict != .corrected, event.correction != nil {
                    error(item.id, "a \(event.verdict.rawValue) event carries a correction")
                }
                if event.verdict.needsNote, (event.note ?? "").isEmpty {
                    error(item.id, "\(event.verdict.rawValue) without a note saying why")
                }
            }
            for event in events where event.verdict == .superseded {
                guard let replacement = event.replacement else {
                    error(item.id, "superseded without naming its replacement")
                    continue
                }
                if index[replacement] == nil {
                    error(item.id, "superseded by \(replacement), which is not declared")
                }
            }
        }

        for cycle in cycles() {
            error(cycle, "its grounds lead back to itself")
        }
        return found
    }

    /// Statements on a cycle of grounds (each reported once).
    private func cycles() -> [ResearchID] {
        let grounds = Dictionary(statements.map { ($0.id, $0.grounds.map(\.target)) }, uniquingKeysWith: { first, _ in first })
        var state: [ResearchID: Bool] = [:]
        var onCycle: Set<ResearchID> = []
        func visit(_ id: ResearchID, _ path: [ResearchID]) {
            if state[id] == false {
                if let start = path.firstIndex(of: id) {
                    onCycle.formUnion(path[start...])
                }
                return
            }
            if state[id] == true { return }
            state[id] = false
            for next in grounds[id] ?? [] where grounds[next] != nil {
                visit(next, path + [id])
            }
            state[id] = true
        }
        for statement in statements {
            visit(statement.id, [])
        }
        return statements.map(\.id).filter { onCycle.contains($0) }
    }
}
