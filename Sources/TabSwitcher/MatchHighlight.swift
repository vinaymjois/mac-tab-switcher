import SwiftUI

enum MatchHighlight {
    /// Splits `text` around the first match of `query`, ignoring case and diacritics. Returns nil if there is no match.
    static func split(_ text: String, matching query: String) -> (before: String, match: String, after: String)? {
        guard !query.isEmpty,
              let range = text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) else { return nil }
        return (String(text[..<range.lowerBound]), String(text[range]), String(text[range.upperBound...]))
    }

    /// Text with the matched part in bold and the accent color. Plain text when there is no match.
    static func text(_ text: String, matching query: String) -> Text {
        guard let parts = split(text, matching: query) else { return Text(text) }
        return Text(parts.before)
            + Text(parts.match).bold().foregroundColor(.accentColor)
            + Text(parts.after)
    }
}
