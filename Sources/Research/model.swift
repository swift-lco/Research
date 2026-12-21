import Foundation
import Primitives

/// The model that helped make an item, recorded precisely enough to
/// repeat the work: who offers it, which model and generation, any
/// variant, and the exact identifier it was called by.
///
/// ```swift
/// Model(.init(provider: "Anthropic", name: "Opus", generation: "5.5", identifier: "claude-opus-5-5"))
/// ```
public struct Model: CodableInvariant, Sendable, Hashable, CustomStringConvertible {
    public struct Raw: Sendable, Hashable, Codable {
        /// Who offers the model ("Anthropic", "DeepSeek").
        public var provider: String
        /// The model's name within the provider ("Opus", "Fable").
        public var name: String
        /// Its generation or version ("5.5").
        public var generation: String
        /// A variant or snapshot of that generation ("Flash 1017"), when
        /// the provider ships more than one.
        public var variant: String?
        /// The exact identifier the model was called by
        /// ("claude-opus-5-5"), for repeating the work.
        public var identifier: String?

        public init(
            provider: String,
            name: String,
            generation: String,
            variant: String? = nil,
            identifier: String? = nil
        ) {
            self.provider = provider
            self.name = name
            self.generation = generation
            self.variant = variant
            self.identifier = identifier
        }
    }

    public let raw: Raw

    public init(
        _ raw: Raw
    ) throws(InvarianceFailure) {
        var trimmed = raw
        trimmed.provider = Self.trim(raw.provider)
        trimmed.name = Self.trim(raw.name)
        trimmed.generation = Self.trim(raw.generation)
        trimmed.variant = raw.variant.map(Self.trim).flatMap { $0.isEmpty ? nil : $0 }
        trimmed.identifier = raw.identifier.map(Self.trim).flatMap { $0.isEmpty ? nil : $0 }
        try Invariance([
            .predicate(
                where: { value in
                    !value.provider.isEmpty && !value.name.isEmpty && !value.generation.isEmpty
                },
                on_failure: { _ in InvarianceViolation(ModelIncompleteViolation()) }
            ),
        ]).require(trimmed)
        self.raw = trimmed
    }

    public var provider: String { raw.provider }
    public var name: String { raw.name }
    public var generation: String { raw.generation }
    public var variant: String? { raw.variant }
    public var identifier: String? { raw.identifier }

    /// "Opus 5.5", or "Flash 3 (1017)" with a variant.
    public var label: String {
        "\(name) \(generation)" + (variant.map { " (\($0))" } ?? "")
    }

    public var description: String {
        "\(provider) \(label)"
    }

    private static func trim(
        _ value: String
    ) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private struct ModelIncompleteViolation: InvarianceReason {
    let code: InvarianceCode = .custom("research.model.incomplete")
    let message = "A model names its provider, its name and its generation."
}
