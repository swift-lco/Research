/// Who made an item, and when. The reader always sees it: an agent's work
/// is labelled as such wherever it is shown.
public struct Provenance: Sendable, Hashable, Codable {
    public enum Author: Sendable, Hashable, Codable {
        /// A person wrote it.
        case human(String)
        /// A person wrote it with a model's help (research, drafting); the
        /// person answers for it.
        case assisted(human: String, model: Model)
        /// A research agent made it on its own (`run` names the run, for
        /// tracing it back).
        case agent(model: Model, run: String?)

        /// Made without a person answering for it.
        public var isMachine: Bool {
            if case .agent = self { return true }
            return false
        }

        /// Any model was involved.
        public var involvesModel: Bool {
            model != nil
        }

        /// The model involved, if any.
        public var model: Model? {
            switch self {
            case .human: nil
            case .assisted(_, let model): model
            case .agent(let model, _): model
            }
        }

        /// The person who answers for it, if any.
        public var human: String? {
            switch self {
            case .human(let name): name
            case .assisted(let name, _): name
            case .agent: nil
            }
        }
    }

    public let author: Author
    /// The day it was made, ISO 8601 ("2026-12-20").
    public let date: String
    /// How it was made, in a sentence ("read from the extracted text of
    /// the reglement"), when that helps the reader judge it.
    public let method: String?

    public init(
        _ author: Author,
        date: String,
        method: String? = nil
    ) {
        self.author = author
        self.date = date
        self.method = method
    }
}
