import Foundation

/// A snippet that fired for an utterance.
struct SnippetMatch: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        /// The whole utterance was the cue ("booking link", "my booking link.").
        case whole
        /// An explicit phrase inside a sentence: "… insert my booking link", "start with my standup template".
        case inline
    }

    var snippet: Snippet
    var kind: Kind
    /// What was said before the trigger phrase, untouched (empty for `.whole`).
    var before: String
    /// What was said after the cue, untouched (empty for `.whole`).
    var after: String
    /// The snippet's text with `{date}`, `{time}` and `{day}` filled in. Type it exactly as is.
    var expansion: String
    /// 0 for an exact match; higher means a mishearing was forgiven.
    var distance: Int

    /// The final text to type. Only the words around the snippet go through `clean` (e.g.
    /// `TextCleaner.clean`); the snippet itself is never cleaned or rewritten.
    func text(cleaningSurroundingsWith clean: (String) -> String = { $0 }) -> String {
        let separator = expansion.contains("\n") ? "\n" : " "
        var out = ""
        let head = before.trimmingCharacters(in: .whitespacesAndNewlines)
        if !head.isEmpty {
            let cleaned = clean(head).trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty { out = cleaned + separator }
        }
        out += expansion

        // The tail: keep a sentence end that follows the cue, drop a stray comma, clean the rest.
        var tail = Substring(after)
        while let c = tail.first, c == "," || c == ";" || c == ":" || c.isWhitespace { tail = tail.dropFirst() }
        var lead = ""
        while let c = tail.first, c == "." || c == "!" || c == "?" { lead.append(c); tail = tail.dropFirst() }
        let rest = tail.trimmingCharacters(in: .whitespacesAndNewlines)
        out += lead
        if !rest.isEmpty {
            var cleaned = clean(rest).trimmingCharacters(in: .whitespacesAndNewlines)
            // The tail continues the sentence; undo a capital the cleaner gave its first word.
            if lead.isEmpty, let first = cleaned.first, let original = rest.first, first.isUppercase, original.isLowercase,
               cleaned.dropFirst().first?.isUppercase != true {
                cleaned = original.description + cleaned.dropFirst()
            }
            if !cleaned.isEmpty { out += separator + cleaned }
        }
        return out
    }
}

/// Decides whether a dictation should become a snippet. Deliberately conservative: a snippet fires only
/// when the whole utterance is (close to) its cue, or the cue follows an explicit phrase such as
/// "insert" or "paste" and ends the sentence. A cue mentioned in passing never fires.
enum SnippetMatcher {
    /// Phrases that ask for a snippet inside a sentence. Strong ones forgive small mishearings.
    static let strongTriggers: [[String]] = [["insert"], ["paste"], ["snippet"], ["type", "out"], ["drop", "in"]]
    /// Weak ones ("start with my standup template") need the cue said exactly.
    static let weakTriggers: [[String]] = [["start", "with"], ["end", "with"], ["finish", "with"]]
    /// Words that don't change which snippet is meant.
    static let determiners: Set<String> = ["the", "my", "our", "a", "an", "your", "that"]
    static let fillers: Set<String> = ["um", "umm", "uh", "uhh", "uhm", "er", "erm", "hmm", "ah", "eh", "mm"]
    /// Said around a cue on its own: "okay, booking link please".
    static let leadIns: Set<String> = ["so", "okay", "ok", "and", "now", "please", "hey", "uh"]
    static let tailOuts: Set<String> = ["please", "thanks", "here", "now"]
    /// Words that may follow an inline cue without making it part of a longer phrase.
    static let continuations: Set<String> = ["and", "then", "please", "here", "below", "thanks", "so"]
    static let numberWords: [String: String] = [
        "zero": "0", "one": "1", "two": "2", "three": "3", "four": "4", "five": "5",
        "six": "6", "seven": "7", "eight": "8", "nine": "9", "ten": "10",
    ]

    /// Finds the snippet meant by `utterance` (the transcriber's raw text), if any.
    static func match(_ utterance: String, in snippets: [Snippet], bundleID: String?,
                      now: Date = .now, locale: Locale = .current, timeZone: TimeZone = .current) -> SnippetMatch? {
        let candidates = snippets.filter { $0.applies(to: bundleID) && !key($0.cue).isEmpty }
        guard !candidates.isEmpty else { return nil }
        let words = tokens(utterance)
        guard !words.isEmpty else { return nil }

        func fill(_ s: Snippet) -> String { SnippetTokens.fill(s.text, now: now, locale: locale, timeZone: timeZone) }

        // 1. The whole utterance is the cue.
        if let (snippet, distance) = bestWhole(words.map(\.word), candidates) {
            return SnippetMatch(snippet: snippet, kind: .whole, before: "", after: "", expansion: fill(snippet), distance: distance)
        }

        // 2. An explicit "insert …" phrase. The last one wins if there are several.
        for i in words.indices.reversed() {
            for trigger in strongTriggers + weakTriggers where i + trigger.count <= words.count {
                guard Array(words[i..<(i + trigger.count)].map(\.word)) == trigger else { continue }
                let strong = strongTriggers.contains(trigger)
                var start = i + trigger.count
                while start < words.count, determiners.contains(words[start].word) { start += 1 }
                guard start < words.count,
                      let (snippet, end, distance) = bestInline(words, from: start, candidates, fuzzy: strong) else { continue }
                // The cue must end the phrase: end of text, punctuation, or "and", "then"…
                if end < words.count {
                    let gap = utterance[words[end - 1].range.upperBound..<words[end].range.lowerBound]
                    let punctuated = gap.contains { ".,;:!?\n".contains($0) }
                    guard punctuated || continuations.contains(words[end].word) else { continue }
                }
                let before = String(utterance[..<words[i].range.lowerBound])
                var after = String(utterance[words[end - 1].range.upperBound...])
                // Nothing but punctuation or "please" after the cue: drop it.
                if tokens(after).allSatisfy({ tailOuts.contains($0.word) }) { after = "" }
                let alone = before.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && after.isEmpty
                return SnippetMatch(snippet: snippet, kind: alone ? .whole : .inline,
                                    before: before, after: after, expansion: fill(snippet), distance: distance)
            }
        }
        return nil
    }

    // MARK: - Normalising

    struct Token: Equatable {
        var word: String
        var range: Range<String.Index>
    }

    /// Lower-case words with their place in the original text. Apostrophes are dropped
    /// ("today's" → "todays"), number words become digits.
    static func tokens(_ s: String) -> [Token] {
        var out: [Token] = []
        var start: String.Index?
        var i = s.startIndex
        func close(_ end: String.Index) {
            guard let st = start else { return }
            var w = s[st..<end].lowercased().filter { $0 != "'" && $0 != "’" }
            if let n = numberWords[w] { w = n }
            if !w.isEmpty { out.append(Token(word: w, range: st..<end)) }
            start = nil
        }
        while i < s.endIndex {
            let c = s[i]
            if c.isLetter || c.isNumber || ((c == "'" || c == "’") && start != nil) {
                if start == nil { start = i }
            } else {
                close(i)
            }
            i = s.index(after: i)
        }
        close(s.endIndex)
        return out
    }

    /// The comparison key: words without fillers or "the"/"my", run together, so
    /// "The stand-up template!" and "standup template" both become "standuptemplate".
    static func key(_ s: String) -> String {
        key(words: tokens(s).map(\.word))
    }

    static func key(words: [String]) -> String {
        let kept = words.filter { !fillers.contains($0) }
        let core = kept.filter { !determiners.contains($0) }
        return (core.isEmpty ? kept : core).joined()
    }

    /// How many character edits a cue of this length may be off by.
    static func tolerance(for key: String) -> Int {
        switch key.count {
        case ..<5: 0
        case ..<8: 1
        case ..<15: 2
        default: 3
        }
    }

    // MARK: - Matching

    private static func bestWhole(_ words: [String], _ snippets: [Snippet]) -> (Snippet, Int)? {
        var variants = [words.filter { !fillers.contains($0) }]
        var trimmed = variants[0]
        while let f = trimmed.first, leadIns.contains(f) { trimmed.removeFirst() }
        while let l = trimmed.last, tailOuts.contains(l) { trimmed.removeLast() }
        if trimmed != variants[0], !trimmed.isEmpty { variants.append(trimmed) }
        let keys = variants.map { key(words: $0) }
        var best: (Snippet, Int)?
        for s in snippets {
            let cue = key(s.cue)
            for k in keys {
                // Cheap length check before the edit distance.
                guard abs(k.count - cue.count) <= tolerance(for: cue) else { continue }
                let d = editDistance(k, cue)
                if d <= tolerance(for: cue), isBetter(d, s, than: best) { best = (s, d) }
            }
        }
        return best
    }

    private static func bestInline(_ words: [Token], from start: Int, _ snippets: [Snippet], fuzzy: Bool) -> (Snippet, Int, Int)? {
        var best: (Snippet, Int, Int)?
        for s in snippets {
            let cueWords = tokens(s.cue).map(\.word).filter { !fillers.contains($0) && !determiners.contains($0) }
            let cue = key(s.cue)
            let maxLen = max(cueWords.count + 1, 1)
            for len in 1...maxLen where start + len <= words.count {
                let k = key(words: words[start..<(start + len)].map(\.word))
                let allowed = fuzzy ? tolerance(for: cue) : 0
                guard abs(k.count - cue.count) <= allowed else { continue }
                let d = editDistance(k, cue)
                guard d <= allowed else { continue }
                if best == nil || d < best!.2 || (d == best!.2 && start + len > best!.1) {
                    best = (s, start + len, d)
                }
            }
        }
        return best
    }

    private static func isBetter(_ d: Int, _ s: Snippet, than best: (Snippet, Int)?) -> Bool {
        guard let best else { return true }
        if d != best.1 { return d < best.1 }
        return s.useCount > best.0.useCount
    }

    /// Levenshtein distance between two short strings.
    static func editDistance(_ a: String, _ b: String) -> Int {
        let x = Array(a), y = Array(b)
        if x.isEmpty { return y.count }
        if y.isEmpty { return x.count }
        var prev = Array(0...y.count)
        var cur = prev
        for i in 1...x.count {
            cur[0] = i
            for j in 1...y.count {
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1))
            }
            swap(&prev, &cur)
        }
        return prev[y.count]
    }
}

/// `{date}`, `{time}` and `{day}` in snippet text, written the way the Mac's region writes them.
/// Unknown `{words}` are left alone.
enum SnippetTokens {
    static let names = ["date", "time", "day"]

    static func fill(_ text: String, now: Date = .now, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        guard text.contains("{") else { return text }
        let regex = try! NSRegularExpression(pattern: #"\{\s*(date|time|day)\s*\}"#, options: [.caseInsensitive])
        var out = text
        for m in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            guard let whole = Range(m.range, in: out), let nameRange = Range(m.range(at: 1), in: out) else { continue }
            let value = value(for: out[nameRange].lowercased(), now: now, locale: locale, timeZone: timeZone)
            out.replaceSubrange(whole, with: value)
        }
        return out
    }

    static func value(for name: String, now: Date, locale: Locale, timeZone: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = locale
        f.timeZone = timeZone
        switch name {
        case "date":
            f.dateStyle = .long
            f.timeStyle = .none
        case "time":
            f.dateStyle = .none
            f.timeStyle = .short
        default:
            f.setLocalizedDateFormatFromTemplate("EEEE")
        }
        return f.string(from: now)
    }
}
