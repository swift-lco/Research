/// The source's own words, verbatim (typos included).
public struct Quote: Sendable, Hashable, Codable {
    public let text: String
    /// BCP 47 ("nl", "en").
    public let language: String?

    public init(
        _ text: String,
        language: String? = nil
    ) {
        self.text = text
        self.language = language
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
    public let provenance: Provenance
    public let review: [ReviewEvent]

    public init(
        id: ResearchID,
        source: String,
        title: String,
        claim: String,
        quote: Quote? = nil,
        locator: String? = nil,
        provenance: Provenance,
        review: [ReviewEvent] = []
    ) {
        self.id = id
        self.source = source
        self.title = title
        self.claim = claim
        self.quote = quote
        self.locator = locator
        self.provenance = provenance
        self.review = review
    }

    public var standing: Standing {
        Standing(review)
    }

    private enum CodingKeys: String, CodingKey {
        case id, source, title, claim, quote, locator, provenance, review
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
            provenance: try c.decode(Provenance.self, forKey: .provenance),
            review: try c.decodeIfPresent([ReviewEvent].self, forKey: .review) ?? []
        )
    }
}
