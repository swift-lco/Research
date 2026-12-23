/// The reasoning layer: what we (or an agent) make of findings. Every
/// statement rests on grounds, findings or other statements, and says
/// how each one bears on it.
public struct Statement: Sendable, Hashable, Codable, Identifiable {
    public enum Kind: String, Sendable, Hashable, Codable, CaseIterable {
        /// What the findings mean, read together.
        case interpretation
        /// A guess the findings allow but do not settle.
        case conjecture
        /// A claim that could be tested, with what would test it.
        case hypothesis
        /// A common belief set against what the sources say
        /// (`assumption` holds the belief).
        case correction
        /// A judgement of a source or a body of work: its method, its limits.
        case review
        /// A weakness found in a claim, a source or another statement.
        case critique
    }

    /// How a ground bears on the statement.
    public enum Relation: String, Sendable, Hashable, Codable, CaseIterable {
        case supports
        case contradicts
        case qualifies
        /// Background the reader needs, neither for nor against.
        case context
    }

    public struct Ground: Sendable, Hashable, Codable {
        public let target: ResearchID
        public let relation: Relation

        public init(
            _ target: ResearchID,
            _ relation: Relation = .supports
        ) {
            self.target = target
            self.relation = relation
        }
    }

    /// How sure its author is, judged, not measured. `high` needs a
    /// supporting ground that is strong evidence (see `Basis.isStrong`).
    public enum Confidence: String, Sendable, Hashable, Codable, CaseIterable {
        case low
        case medium
        case high
    }

    public let id: ResearchID
    public let kind: Kind
    public let title: String
    /// The statement itself (trusted inline HTML where a site renders it).
    public let body: String
    /// For a correction: what is commonly assumed.
    public let assumption: String?
    public let grounds: [Ground]
    public let confidence: Confidence
    /// Where it holds ("PH1 2025", "working-line Malinois").
    public let scope: String?
    public let provenance: Provenance
    public let review: [ReviewEvent]

    public init(
        id: ResearchID,
        kind: Kind,
        title: String,
        body: String,
        assumption: String? = nil,
        grounds: [Ground],
        confidence: Confidence,
        scope: String? = nil,
        provenance: Provenance,
        review: [ReviewEvent] = []
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.body = body
        self.assumption = assumption
        self.grounds = grounds
        self.confidence = confidence
        self.scope = scope
        self.provenance = provenance
        self.review = review
    }

    public var standing: Standing {
        Standing(review)
    }

    private enum CodingKeys: String, CodingKey {
        case id, kind, title, body, assumption, grounds, confidence, scope, provenance, review
    }

    public init(
        from decoder: Decoder
    ) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decode(ResearchID.self, forKey: .id),
            kind: try c.decode(Kind.self, forKey: .kind),
            title: try c.decode(String.self, forKey: .title),
            body: try c.decode(String.self, forKey: .body),
            assumption: try c.decodeIfPresent(String.self, forKey: .assumption),
            grounds: try c.decode([Ground].self, forKey: .grounds),
            confidence: try c.decode(Confidence.self, forKey: .confidence),
            scope: try c.decodeIfPresent(String.self, forKey: .scope),
            provenance: try c.decode(Provenance.self, forKey: .provenance),
            review: try c.decodeIfPresent([ReviewEvent].self, forKey: .review) ?? []
        )
    }
}

/// A human-written work (an article, a chapter) that builds on findings
/// and statements. It is where opinion is voiced and signed; the items
/// it cites show it as "used in".
public struct Analysis: Sendable, Hashable, Codable, Identifiable {
    public let id: ResearchID
    public let title: String
    /// Where it is published.
    public let href: String
    public let provenance: Provenance
    public let cites: [ResearchID]

    public init(
        id: ResearchID,
        title: String,
        href: String,
        provenance: Provenance,
        cites: [ResearchID]
    ) {
        self.id = id
        self.title = title
        self.href = href
        self.provenance = provenance
        self.cites = cites
    }
}
