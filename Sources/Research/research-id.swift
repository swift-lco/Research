import Primitives

/// The stable name of a finding, statement or analysis: lowercase
/// letters, digits and `.`, `-`, `_`, starting with a letter or digit
/// ("ph1-2025.minimums", "misread.extra-command"). Pages anchor and link
/// by it, so it never changes once published; a replacement gets a new id
/// and the old one is marked superseded.
public struct ResearchID: CodableInvariant, Sendable, Hashable, Comparable, CustomStringConvertible, ExpressibleByStringLiteral {
    public let raw: String

    public init(
        _ raw: String
    ) throws(InvarianceFailure) {
        try Invariance([
            .predicate(
                where: { value in
                    guard let first = value.unicodeScalars.first, value.count <= 120 else { return false }
                    return Self.leading.contains(first) && value.unicodeScalars.allSatisfy { Self.allowed.contains($0) }
                },
                on_failure: { _ in InvarianceViolation(ResearchIDFormatViolation()) }
            ),
        ]).require(raw)
        self.raw = raw
    }

    /// For ids written in code; a malformed literal is a programming error.
    public init(
        stringLiteral value: String
    ) {
        do {
            try self.init(value)
        } catch {
            preconditionFailure("invalid research id literal: \(value)")
        }
    }

    public var description: String {
        raw
    }

    public static func < (
        lhs: ResearchID,
        rhs: ResearchID
    ) -> Bool {
        lhs.raw < rhs.raw
    }

    private static let leading: Set<Unicode.Scalar> = Set("abcdefghijklmnopqrstuvwxyz0123456789".unicodeScalars)
    private static let allowed: Set<Unicode.Scalar> = leading.union(".-_".unicodeScalars)
}

private struct ResearchIDFormatViolation: InvarianceReason {
    let code: InvarianceCode = .custom("research.id.invalid_format")
    let message = "A research id is 1 to 120 lowercase letters, digits, '.', '-' or '_', starting with a letter or digit."
}
