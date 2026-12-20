/// The mechanical check of the evidence layer: is a finding's quote in
/// the text of its source? Matching ignores case, whitespace and line
/// breaks, soft hyphens, bullets, and the style of quotes and dashes, and
/// nothing else, so a paraphrase does not pass.
public enum QuoteCheck {
    public enum Result: String, Sendable, Hashable {
        case verified
        /// The quote is not in the source text.
        case missing
        /// We hold no text for the source; the quote cannot be checked.
        case noText
        /// The finding has no quote.
        case noQuote
    }

    /// Each finding's result; `text` gives a source's extracted text by
    /// its reference id, nil when we hold none.
    public static func check(
        _ findings: [Finding],
        text: (String) -> String?
    ) -> [ResearchID: Result] {
        var normalisedText: [String: String] = [:]
        var results: [ResearchID: Result] = [:]
        for finding in findings {
            guard let quote = finding.quote else {
                results[finding.id] = .noQuote
                continue
            }
            let source: String
            if let cached = normalisedText[finding.source] {
                source = cached
            } else if let raw = text(finding.source) {
                source = normalise(raw)
                normalisedText[finding.source] = source
            } else {
                results[finding.id] = .noText
                continue
            }
            results[finding.id] = source.contains(normalise(quote.text)) ? .verified : .missing
        }
        return results
    }

    /// The `checked` event to record for a verified finding.
    public static func event(
        date: String,
        by check: String = "quote-check"
    ) -> ReviewEvent {
        ReviewEvent(.checked, by: check, date: date, note: "Quote found in the source text.")
    }

    public static func normalise(
        _ text: String
    ) -> String {
        var out = ""
        out.reserveCapacity(text.utf8.count)
        var pendingSpace = false
        for scalar in text.unicodeScalars {
            let mapped: Unicode.Scalar?
            switch scalar {
            case "\u{00AD}":
                mapped = nil
            case "\u{201C}", "\u{201D}", "\u{201E}", "\u{201F}", "\u{2033}", "\u{00AB}", "\u{00BB}":
                mapped = "\""
            case "\u{2018}", "\u{2019}", "\u{201A}", "\u{201B}", "\u{2032}", "`", "\u{00B4}":
                mapped = "'"
            case "\u{2013}", "\u{2014}":
                mapped = "-"
            case "\u{2022}", "\u{25CF}", "\u{25AA}":
                mapped = " "
            default:
                mapped = scalar
            }
            guard let mapped else { continue }
            if mapped.properties.isWhitespace {
                pendingSpace = !out.isEmpty
                continue
            }
            if pendingSpace {
                out.append(" ")
                pendingSpace = false
            }
            out.unicodeScalars.append(contentsOf: String(mapped).lowercased().unicodeScalars)
        }
        return out
    }
}
