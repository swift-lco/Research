/// What a correction changed: the wording it replaced, and why. The item
/// itself holds the corrected text; this keeps the old one on the record,
/// so a page can say "corrected on this day, previously said ...".
public struct Correction: Sendable, Hashable, Codable {
    public enum Reason: String, Sendable, Hashable, Codable, CaseIterable {
        /// Our error in reading or copying the source (a journal's erratum).
        case transcription
        /// The source itself changed: an erratum, a new edition, a
        /// corrected copy.
        case source
        /// What the item says changed: new evidence, a better reading.
        case substance
    }

    public let reason: Reason
    /// The part that changed: "claim", "quote", "locator", "title", "body".
    public let field: String
    /// What that part said before.
    public let previous: String

    public init(
        _ reason: Reason,
        field: String,
        previous: String
    ) {
        self.reason = reason
        self.field = field
        self.previous = previous
    }
}

/// One step in an item's review: a mechanical check, or a person's
/// verdict. Events are only added, never rewritten; the item's standing
/// follows from them.
public struct ReviewEvent: Sendable, Hashable, Codable {
    public enum Verdict: String, Sendable, Hashable, Codable, CaseIterable {
        /// The mechanical checks passed (the quote is in the source text,
        /// every ground resolves).
        case checked
        /// A person read it and agrees.
        case agreed
        /// A person corrected it; `correction` holds what it said before.
        case corrected
        /// Doubt raised and not settled (a journal's expression of
        /// concern); `note` says what is in doubt. An agent may raise it;
        /// a person's later verdict settles it.
        case questioned
        /// A person disagrees; `note` says why. It stays visible, marked.
        case disputed
        /// Withdrawn: wrong, and kept readable so its address still
        /// answers; `note` says why.
        case retracted
        /// Replaced by `replacement`.
        case superseded
        /// Taken down (privacy, rights, a legal demand): the address still
        /// answers, the text is no longer shown; `note` gives the ground.
        case removed

        /// A verdict that must say why.
        public var needsNote: Bool {
            switch self {
            case .questioned, .disputed, .retracted, .removed: true
            case .checked, .agreed, .corrected, .superseded: false
            }
        }
    }

    public let date: String
    /// The person, or the check ("verify-quotes").
    public let by: String
    public let verdict: Verdict
    public let note: String?
    public let replacement: ResearchID?
    public let correction: Correction?

    public init(
        _ verdict: Verdict,
        by: String,
        date: String,
        note: String? = nil,
        replacement: ResearchID? = nil,
        correction: Correction? = nil
    ) {
        self.verdict = verdict
        self.by = by
        self.date = date
        self.note = note
        self.replacement = replacement
        self.correction = correction
    }

    /// A correction, with what the corrected part said before.
    public static func corrected(
        _ reason: Correction.Reason,
        field: String,
        previous: String,
        by: String,
        date: String,
        note: String? = nil
    ) -> ReviewEvent {
        ReviewEvent(.corrected, by: by, date: date, note: note, correction: Correction(reason, field: field, previous: previous))
    }
}

/// Where an item stands, from its review events.
public enum Standing: String, Sendable, Hashable, Codable, CaseIterable {
    /// Made, nothing checked yet.
    case drafted
    /// The mechanical checks passed; no person has judged it.
    case checked
    /// A person agreed with it, or corrected it.
    case reviewed
    /// Doubt has been raised about it and is not settled.
    case questioned
    /// A person disagrees with it.
    case disputed
    case retracted
    case superseded
    /// Taken down: shown as a notice, without its text.
    case removed

    /// Withdrawn, replaced or taken down: nothing new should rest on it.
    public var isWithdrawn: Bool {
        self == .retracted || self == .superseded || self == .removed
    }

    /// The latest withdrawal wins; otherwise the latest verdict on its
    /// substance (agreed, corrected, questioned, disputed); otherwise
    /// checked when a check passed.
    public init(
        _ events: [ReviewEvent]
    ) {
        let ordered = events.enumerated().sorted { ($0.element.date, $0.offset) < ($1.element.date, $1.offset) }.map(\.element)
        if let last = ordered.last(where: { [.retracted, .superseded, .removed].contains($0.verdict) }) {
            switch last.verdict {
            case .retracted: self = .retracted
            case .removed: self = .removed
            default: self = .superseded
            }
            return
        }
        if let last = ordered.last(where: { [.agreed, .corrected, .questioned, .disputed].contains($0.verdict) }) {
            switch last.verdict {
            case .disputed: self = .disputed
            case .questioned: self = .questioned
            default: self = .reviewed
            }
            return
        }
        self = ordered.contains { $0.verdict == .checked } ? .checked : .drafted
    }
}
