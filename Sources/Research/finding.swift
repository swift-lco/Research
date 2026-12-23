/// The source's own words, verbatim (typos included).
public struct Quote: Sendable, Hashable, Codable {
    public let text: String
    /// BCP 47 ("nl", "en").
    public let language: String?
    /// Held and checked, but not shown: the source's terms, or the share
    /// of it the words would reproduce, do not allow printing them. The
    /// finding still rests on the words; a page shows the claim and where
    /// the source says it.
    public let withheld: Bool

    public init(
        _ text: String,
        language: String? = nil,
        withheld: Bool = false
    ) {
        self.text = text
        self.language = language
        self.withheld = withheld
    }

    /// The words a page may print: nil when withheld.
    public var shown: String? {
        withheld ? nil : text
    }

    private enum CodingKeys: String, CodingKey {
        case text, language, withheld
    }

    public init(
        from decoder: Decoder
    ) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            try c.decode(String.self, forKey: .text),
            language: try c.decodeIfPresent(String.self, forKey: .language),
            withheld: try c.decodeIfPresent(Bool.self, forKey: .withheld) ?? false
        )
    }
}

/// What kind of evidence a finding is: how the source stands to what
/// the finding says. It decides how much may rest on the finding.
public enum Basis: String, Sendable, Hashable, Codable, CaseIterable {
    /// The source speaks for itself, in its binding text: a rulebook on
    /// its own rules, a law, a body's own decision.
    case authoritative
    /// A rendering of such a text in another language.
    case translation
    /// A document of the time reporting the event (a newspaper of that
    /// week, a period report).
    case contemporary
    /// A study or scholarly work reporting its own results.
    case scholarly
    /// A decision or text known only through minutes or a circular that
    /// reports it; the text itself is not held.
    case minutes
    /// An organisation's own later account of its past.
    case institutional
    /// Someone else's account: a club page, a handout, an article.
    case secondary
    /// Not stated by the source: arithmetic, or carried over from
    /// another edition. The claim says how.
    case inferred

    /// Enough for a statement of high confidence to rest on.
    public var isStrong: Bool {
        switch self {
        case .authoritative, .translation, .contemporary, .scholarly, .minutes: true
        case .institutional, .secondary, .inferred: false
        }
    }
}

/// The evidence layer: one thing a source says, and nothing beyond it.
/// `claim` restates it in our words; `quote` and `locator` let anyone
/// check it against the source. Interpretation belongs in a `Statement`
/// that cites this.
public struct Finding: Sendable, Hashable, Codable, Identifiable {
    public let id: ResearchID
    /// The source's reference id ("knpv.kr_ph1_2025", "cynology.craske2014").
    public let source: String
    public let title: String
    public let claim: String
    public let quote: Quote?
    /// Where in the source: "p. 21", "art. 4.2", "Results".
    public let locator: String?
    public let basis: Basis
    public let provenance: Provenance
    public let review: [ReviewEvent]

    public init(
        id: ResearchID,
        source: String,
        title: String,
        claim: String,
        quote: Quote? = nil,
        locator: String? = nil,
        basis: Basis,
        provenance: Provenance,
        review: [ReviewEvent] = []
    ) {
        self.id = id
        self.source = source
        self.title = title
        self.claim = claim
        self.quote = quote
        self.locator = locator
        self.basis = basis
        self.provenance = provenance
        self.review = review
    }

    public var standing: Standing {
        Standing(review)
    }

    private enum CodingKeys: String, CodingKey {
        case id, source, title, claim, quote, locator, basis, provenance, review
    }

    public init(
        from decoder: Decoder
    ) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decode(ResearchID.self, forKey: .id),
            source: try c.decode(String.self, forKey: .source),
            title: try c.decode(String.self, forKey: .title),
            claim: try c.decode(String.self, forKey: .claim),
            quote: try c.decodeIfPresent(Quote.self, forKey: .quote),
            locator: try c.decodeIfPresent(String.self, forKey: .locator),
            basis: try c.decode(Basis.self, forKey: .basis),
            provenance: try c.decode(Provenance.self, forKey: .provenance),
            review: try c.decodeIfPresent([ReviewEvent].self, forKey: .review) ?? []
        )
    }
}
