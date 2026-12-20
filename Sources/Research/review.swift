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
        /// A person corrected it; `note` says what changed.
        case corrected
        /// A person disagrees; `note` says why. It stays visible, marked.
        case disputed
        /// Withdrawn: wrong, and kept only so its address still answers.
        case retracted
        /// Replaced by `replacement`.
        case superseded
    }

    public let date: String
    /// The person, or the check ("verify-quotes").
    public let by: String
    public let verdict: Verdict
    public let note: String?
    public let replacement: ResearchID?

    public init(
        _ verdict: Verdict,
        by: String,
        date: String,
        note: String? = nil,
        replacement: ResearchID? = nil
    ) {
        self.verdict = verdict
        self.by = by
        self.date = date
        self.note = note
        self.replacement = replacement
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
    /// A person disagrees with it.
    case disputed
    case retracted
    case superseded

    /// Withdrawn or replaced: nothing new should rest on it.
    public var isWithdrawn: Bool {
        self == .retracted || self == .superseded
    }

    /// The latest withdrawal wins; otherwise the latest person's verdict;
    /// otherwise checked when a check passed.
    public init(
        _ events: [ReviewEvent]
    ) {
        let ordered = events.enumerated().sorted { ($0.element.date, $0.offset) < ($1.element.date, $1.offset) }.map(\.element)
        if let last = ordered.last(where: { $0.verdict == .retracted || $0.verdict == .superseded }) {
            self = last.verdict == .retracted ? .retracted : .superseded
            return
        }
        if let last = ordered.last(where: { [.agreed, .corrected, .disputed].contains($0.verdict) }) {
            self = last.verdict == .disputed ? .disputed : .reviewed
            return
        }
        self = ordered.contains { $0.verdict == .checked } ? .checked : .drafted
    }
}
