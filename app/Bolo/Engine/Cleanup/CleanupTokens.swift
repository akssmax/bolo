import Foundation

/// A whitespace-separated word with its surrounding punctuation split off.
struct CleanupToken {
    /// The whole token, punctuation included.
    var range: Range<String.Index>
    /// The word without leading or trailing punctuation.
    var coreRange: Range<String.Index>
    var core: String
    /// Lower-cased core, curly apostrophes straightened.
    var key: String
    var lead: String
    var trail: String
    /// Punctuation or a line break after this token ends any phrase running through it.
    var breakAfter: Bool
}

enum CleanupTokens {
    static let leadChars: Set<Character> = ["\"", "'", "(", "[", "{", "“", "‘", "\u{E000}", "\u{E001}"]
    static let trailChars: Set<Character> = [",", ".", ";", ":", "!", "?", "…", ")", "]", "}", "\"", "'", "”", "’", "\u{E000}"]
    static let breakingTrail: Set<Character> = [",", ".", ";", ":", "!", "?", "…", ")", "]", "}", "\"", "”"]

    static func tokenize(_ s: String) -> [CleanupToken] {
        var tokens: [CleanupToken] = []
        var i = s.startIndex
        while i < s.endIndex {
            while i < s.endIndex, s[i].isWhitespace { i = s.index(after: i) }
            guard i < s.endIndex else { break }
            let start = i
            while i < s.endIndex, !s[i].isWhitespace { i = s.index(after: i) }
            let range = start..<i
            var lo = start, hi = i
            while lo < hi, leadChars.contains(s[lo]) { lo = s.index(after: lo) }
            while hi > lo {
                let prev = s.index(before: hi)
                // Keep the apostrophe in "o'clock" and "rock 'n'", but not a closing quote.
                guard trailChars.contains(s[prev]) else { break }
                hi = prev
            }
            let core = String(s[lo..<hi])
            let trail = String(s[hi..<i])
            var token = CleanupToken(range: range, coreRange: lo..<hi, core: core,
                                     key: core.lowercased().replacingOccurrences(of: "’", with: "'"),
                                     lead: String(s[start..<lo]), trail: trail,
                                     breakAfter: trail.contains(where: breakingTrail.contains))
            if let last = tokens.last, !token.lead.isEmpty, !last.breakAfter {
                tokens[tokens.count - 1].breakAfter = true
            }
            // A line break between tokens ends a phrase too.
            if let last = tokens.last, s[last.range.upperBound..<start].contains(where: \.isNewline) {
                tokens[tokens.count - 1].breakAfter = true
            }
            if core.isEmpty { token.breakAfter = true }
            tokens.append(token)
        }
        return tokens
    }

    /// Applies non-overlapping replacements, given in any order.
    static func apply(_ edits: [(Range<String.Index>, String)], to s: String) -> String {
        var out = ""
        var cursor = s.startIndex
        for (range, text) in edits.sorted(by: { $0.0.lowerBound < $1.0.lowerBound }) where range.lowerBound >= cursor {
            out += s[cursor..<range.lowerBound]
            out += text
            cursor = range.upperBound
        }
        out += s[cursor...]
        return out
    }
}
