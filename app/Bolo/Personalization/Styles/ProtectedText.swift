import Foundation

/// Hides URLs, emails, paths, file names, code and identifiers behind placeholders while style rules run,
/// then puts them back exactly as they were.
///
/// Placeholders are Private Use Area characters, so the rules see them as neither letters nor
/// punctuation.
struct ProtectedText {
    private(set) var text: String
    private var spans: [String] = []

    static let open: Character = "\u{E000}"
    static let close: Character = "\u{E001}"

    /// Patterns for things that must not change, most specific first.
    static let patterns: [String] = [
        #"`[^`\n]*`"#,                                                     // `inline code`
        #"\b(?:https?|ftp|file)://[^\s<>"]+"#,                             // URLs
        #"\bwww\.[^\s<>"]+"#,                                              // www.example.com/...
        #"[\w.+-]+@[\w-]+(?:\.[\w-]+)+"#,                                  // emails
        #"(?<![\w/])(?:~|\.{1,2})?/[\w.@%+~-]+(?:/[\w.@%+~-]*)*"#,          // /usr/bin, ~/x, ./run.sh
        #"\b[\w-]+(?:\.[\w-]+)+(?:/[^\s]*)?"#,                              // bolo.app, main.swift, a.b.c
        #"(?<![\w-])--?[A-Za-z][\w-]*"#,                                   // --flags, -v
        #"[@#][\w-]+"#,                                                    // @mentions, #channels
        #"\b\w*_\w*\b"#,                                                   // snake_case, _private
        #"\b[a-z]+[A-Z][A-Za-z0-9]*\b"#,                                   // camelCase
        #"\b[A-Z][a-z0-9]+(?:[A-Z][a-z0-9]*)+\b"#,                         // PascalCase (two humps)
        #"\b(?=[A-Za-z]*\d)(?=\d*[A-Za-z])[A-Za-z0-9]{2,}\b"#,             // v2, x86, utf8
    ]

    private static let regexes = patterns.map { try! NSRegularExpression(pattern: $0) }

    init(_ text: String) {
        self.text = text
        for regex in Self.regexes { shield(regex) }
    }

    private mutating func shield(_ regex: NSRegularExpression) {
        let source = text
        var out = ""
        var cursor = source.startIndex
        for m in regex.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
            guard var r = Range(m.range, in: source), r.lowerBound >= cursor else { continue }
            // Don't swallow the sentence's own punctuation: "see bolo.app." keeps the final full stop.
            var end = r.upperBound
            while end > r.lowerBound, let c = source[source.index(before: end)...].first, ".,;:!?)]'\"".contains(c),
                  !source[r.lowerBound..<end].hasPrefix("`") {
                end = source.index(before: end)
            }
            r = r.lowerBound..<end
            let span = String(source[r])
            // Skip anything that already contains a placeholder, or became empty.
            guard !span.isEmpty, !span.contains(Self.open), !span.contains(Self.close),
                  span.contains(where: { $0.isLetter || $0.isNumber }) else { continue }
            out += source[cursor..<r.lowerBound]
            out += placeholder(for: span)
            cursor = r.upperBound
        }
        out += source[cursor...]
        text = out
    }

    private mutating func placeholder(for span: String) -> String {
        spans.append(span)
        return "\(Self.open)\(spans.count - 1)\(Self.close)"
    }

    /// Puts the protected spans back into `transformed`.
    func restore(_ transformed: String) -> String {
        guard !spans.isEmpty else { return transformed }
        var out = ""
        var i = transformed.startIndex
        while i < transformed.endIndex {
            let c = transformed[i]
            if c == Self.open, let close = transformed[i...].firstIndex(of: Self.close),
               let n = Int(transformed[transformed.index(after: i)..<close]), spans.indices.contains(n) {
                out += spans[n]
                i = transformed.index(after: close)
            } else {
                out.append(c)
                i = transformed.index(after: i)
            }
        }
        return out
    }

    static func isPlaceholderEdge(_ c: Character) -> Bool { c == open || c == close }
}
