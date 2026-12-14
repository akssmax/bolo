import Foundation

/// Removes false starts and self-corrections, like Wispr Flow's Backtrack.
///
/// "Coffee at 2 actually 3" → "Coffee at 3", but "I actually enjoyed it" stays.
/// "Send it to John, sorry, Sarah" → "Send it to Sarah". "3 baje nahi 4 baje" → "4 baje".
/// "Two coffees, make that three" → "Three coffees". "Call Mum tonight. Never mind." → "".
///
/// A marker is only treated as a correction when the words after it line up with the words
/// before it: a number for a number, a day for a day, a name for a name, or a repeated
/// anchor word ("on Monday, I mean on Tuesday"). Explicit markers ("no I meant", "no wait")
/// fall back to replacing as many words as were said.
enum Backtrack {
    enum Strength {
        /// "no I meant", "sorry I meant", "no wait", "arre nahi": always a correction.
        case strong
        /// "I mean", "or rather", "make that", "matlab": a correction when the words line up.
        case phrase
        /// "actually", "sorry", "wait", "no", "nahi": a correction only for typed matches.
        case weak
    }

    static let markers: [(pattern: String, strength: Strength)] = [
        (#"no,?[ \t]+(?:sorry,?[ \t]+)?i[ \t]+meant(?:[ \t]+to[ \t]+say)?"#, .strong),
        (#"(?:sorry|oops|whoops),?[ \t]+i[ \t]+meant(?:[ \t]+to[ \t]+say)?"#, .strong),
        (#"actually,?[ \t]+i[ \t]+meant(?:[ \t]+to[ \t]+say)?"#, .strong),
        (#"no,?[ \t]+wait"#, .strong),
        (#"wait,?[ \t]+no"#, .strong),
        (#"no,?[ \t]+no"#, .strong),
        (#"nahi,?[ \t]+nahi"#, .strong),
        (#"(?:arre|arey|are)[ \t]+nahi"#, .strong),
        (#"nahi(?=,)"#, .strong),
        (#"or[ \t]+rather"#, .phrase),
        (#"make[ \t]+(?:that|it)"#, .phrase),
        (#"i[ \t]+mean"#, .phrase),
        (#"matlab"#, .phrase),
        (#"actually"#, .weak),
        (#"sorry"#, .weak),
        (#"wait"#, .weak),
        (#"nahi(?:n)?"#, .weak),
        (#"no"#, .weak),
    ]

    static let markerRegex: NSRegularExpression = {
        let alternation = markers.map { "(\($0.pattern))" }.joined(separator: "|")
        return try! NSRegularExpression(pattern: #"[ \t]*([,.…!?;:—–-]*)[ \t]*(?<![\w'’])(?:\#(alternation))(?![\w'’])[,.…!:]*[ \t]*"#,
                                        options: [.caseInsensitive])
    }()

    static let prepositions: Set<String> = ["at", "on", "in", "to", "by", "for", "from", "with", "till", "until", "before", "after", "around", "se", "ko", "pe", "par", "mein"]

    // MARK: - Corrections

    static func corrections(_ input: String) -> String {
        var s = input
        var searchFrom = s.startIndex
        var guardCount = 0
        while searchFrom < s.endIndex, guardCount < 50,
              let m = markerRegex.firstMatch(in: s, range: NSRange(searchFrom..., in: s)),
              let r = Range(m.range, in: s) {
            guardCount += 1
            let strength = (0..<markers.count).first { m.range(at: $0 + 2).location != NSNotFound }.map { markers[$0].strength } ?? .weak
            let leadPunct = Range(m.range(at: 1), in: s).map { String(s[$0]) } ?? ""
            let atSentenceStart = leadPunct.contains(where: { ".!?".contains($0) })

            let before = String(s[..<r.lowerBound])
            let after = String(s[r.upperBound...])
            let sentenceStart = lastSentenceBreak(in: before)
            let head = String(before[..<sentenceStart])
            let sentence = String(before[sentenceStart...])
            let replacementEnd = firstSentenceBreak(in: after)
            let replacement = String(after[..<replacementEnd]).trimmingCharacters(in: .whitespaces)
            let rest = String(after[replacementEnd...])
            let newWords = words(replacement)

            var rebuilt: String?
            if !newWords.isEmpty {
                if atSentenceStart {
                    // "Coffee at 2. Actually 3." — fix the previous sentence and drop this one.
                    let oldWords = words(sentence)
                    let questionBefore = leadPunct.contains("?")
                    if !questionBefore, strength != .weak || !["no", "nahi", "nahin"].contains(markerKey(m, in: s)),
                       newWords.count <= 3, let start = typedStart(old: oldWords, new: newWords, wholeReplacement: true) {
                        rebuilt = head + leadingSpace(sentence) + splice(oldWords, newWords, start)
                    }
                } else if !sentence.trimmingCharacters(in: .whitespaces).isEmpty {
                    let oldWords = words(sentence)
                    if let start = decide(old: oldWords, new: newWords, strength: strength) {
                        rebuilt = head + leadingSpace(sentence) + splice(oldWords, newWords, start)
                    }
                }
            }
            if let rebuilt {
                s = rebuilt + rest
                searchFrom = s.index(s.startIndex, offsetBy: min(rebuilt.count, s.count))
            } else {
                // Not a correction: keep the text and look after this marker.
                searchFrom = Range(m.range(at: 1), in: s)?.upperBound ?? r.upperBound
                if searchFrom <= r.lowerBound { searchFrom = r.upperBound }
                if let firstWord = s[searchFrom...].firstIndex(where: { $0.isLetter }) {
                    searchFrom = s[firstWord...].firstIndex(where: { !$0.isLetter }) ?? s.endIndex
                }
            }
        }
        return s
    }

    /// Where the corrected span starts in `old`, or nil when this isn't a correction.
    static func decide(old: [String], new: [String], strength: Strength) -> Int? {
        if let start = typedStart(old: old, new: new, wholeReplacement: false) { return start }
        if strength != .weak || new.count <= 5 && prepositions.contains(CleanupWords.key(new[0])),
           let start = anchorStart(old: old, new: new, prepositionsOnly: strength == .weak) {
            return start
        }
        // A restart: "send the file to John actually send it to Sarah" — the new words begin like the sentence.
        if old.count >= 2, new.count >= 2, CleanupWords.key(old[0]) == CleanupWords.key(new[0]),
           !CleanupWords.key(new[0]).isEmpty, CleanupWords.key(new[0]) != "i" || strength != .weak {
            return 0
        }
        if strength == .strong { return TextCleaner.alignmentStart(old: old, new: new) }
        return nil
    }

    /// The splice replaces old[start...] with new, except a bare unit swapped inside the sentence
    /// ("Two coffees, make that three"), which `typedStart` marks with a negative index.
    static func splice(_ old: [String], _ new: [String], _ start: Int) -> String {
        if start < 0 {
            // Inner swap: -(index + 1) of the span, span length in the low bits.
            let code = -start - 1
            let index = code / 16, length = code % 16
            var words = old
            let trailing = trailingPunctuation(words[index + length - 1])
            var replacement = new
            replacement[replacement.count - 1] = stripTrailingPunctuation(replacement[replacement.count - 1]) + trailing
            words.replaceSubrange(index..<(index + length), with: replacement)
            return words.joined(separator: " ")
        }
        var words = Array(old[..<start])
        words.append(contentsOf: new)
        return words.joined(separator: " ")
    }

    // MARK: Typed matches

    enum Kind { case number, day, name }

    /// "3 pm" / "4 pm", "Monday" / "Tuesday", "John" / "Sarah".
    static func typedStart(old: [String], new: [String], wholeReplacement: Bool) -> Int? {
        guard !old.isEmpty, !new.isEmpty else { return nil }
        let newKeys = new.map(CleanupWords.key)
        // 1. The old sentence ends with a unit and the new words start with the same kind.
        if let (kind, tailStart) = tail(of: old), let (newKind, newLength) = head(of: new, keys: newKeys), kind == newKind,
           !wholeReplacement || newLength == new.count {
            return tailStart
        }
        // 2. The new words are a unit (plus words that already follow the old unit), and a unit of that
        //    kind is near the end of the old sentence: swap just that span.
        //    "two coffees, make that three" → "three coffees"; "friday ko … matlab saturday ko" → "saturday ko".
        if let (kind, length) = head(of: new, keys: newKeys) {
            let suffix = Array(newKeys[length...])
            let oldKeys = old.map(CleanupWords.key)
            var i = old.count - 1
            while i >= max(0, old.count - 8) {
                if let (k, len) = head(of: Array(old[i...]), keys: Array(oldKeys[i...])), k == kind, !(kind == .name && i == 0),
                   i + len + suffix.count <= old.count, Array(oldKeys[(i + len)..<(i + len + suffix.count)]) == suffix,
                   suffix.count <= 2 {
                    let span = len + suffix.count
                    if i + span == old.count { return i }
                    return -((i * 16 + min(span, 15)) + 1)
                }
                i -= 1
            }
        }
        return nil
    }

    /// The unit at the end of `words`: its kind and where it starts.
    static func tail(of words: [String]) -> (Kind, Int)? {
        let keys = words.map(CleanupWords.key)
        var i = keys.count - 1
        // Numbers, with an optional unit after them: "3", "3 pm", "teen baje", "500 rupees".
        var j = i
        while j >= 0, CleanupWords.numberSuffixes.contains(keys[j]) && !CleanupWords.isNumberish(words[j]) { j -= 1 }
        if j >= 0, j >= i - 1, isNumber(keys, j) {
            var k = j
            while k > 0, isNumber(keys, k - 1) { k -= 1 }
            return (.number, k)
        }
        if CleanupWords.dayWords.contains(keys[i]) {
            if i > 0, ["next", "this", "coming", "agle", "is"].contains(keys[i - 1]) { i -= 1 }
            return (.day, i)
        }
        if isName(words[i], keys[i], position: i) {
            var k = i
            while k > 1, isName(words[k - 1], keys[k - 1], position: k - 1) { k -= 1 }
            return (.name, k)
        }
        return nil
    }

    /// The unit at the start of `words`: its kind and how many words it takes.
    static func head(of words: [String], keys: [String]) -> (Kind, Int)? {
        guard let first = keys.first else { return nil }
        if isNumber(keys, 0) {
            var n = 1
            while n < keys.count, isNumber(keys, n) || CleanupWords.numberSuffixes.contains(keys[n]) { n += 1 }
            return (.number, n)
        }
        var n = 0
        if ["next", "this", "coming", "agle"].contains(first), keys.count > 1, CleanupWords.dayWords.contains(keys[1]) { n = 1 }
        if CleanupWords.dayWords.contains(keys[n]) { return (.day, n + 1) }
        if isName(words[0], first, position: 1) {
            var k = 1
            while k < words.count, isName(words[k], keys[k], position: k) { k += 1 }
            return (.name, k)
        }
        return nil
    }

    private static func isNumber(_ keys: [String], _ i: Int) -> Bool {
        let k = keys[i]
        if CleanupWords.hindiNumbers.contains(k) {
            // "do" and "char" are Hindi numbers only before a time or count word.
            return i + 1 < keys.count && ["baje", "bajey", "bje", "ghante", "din", "log", "minute", "hazaar", "hazar", "lakh", "sau"].contains(keys[i + 1])
        }
        if k == "one" || k == "a" { return false } // "the red one" is not a count
        return CleanupWords.isNumberish(k)
    }

    private static func isName(_ word: String, _ key: String, position: Int) -> Bool {
        guard position > 0, let first = word.first(where: { $0.isLetter }), first.isUppercase,
              !CleanupWords.pronouns.contains(key), key != "i", !CleanupWords.dayWords.contains(key) else { return false }
        return true
    }

    /// "on Monday, I mean on Tuesday": the new words repeat a word near the end of the old sentence.
    static func anchorStart(old: [String], new: [String], prepositionsOnly: Bool) -> Int? {
        let oldKeys = old.map(CleanupWords.key)
        for (j, word) in new.prefix(2).map(CleanupWords.key).enumerated() where !word.isEmpty {
            if prepositionsOnly && (j > 0 || !prepositions.contains(word)) { continue }
            guard new.count <= 8 else { return nil }
            let window = max(0, old.count - 6)
            if let i = oldKeys[window...].lastIndex(of: word), i - j >= 0 { return i - j }
        }
        return nil
    }

    // MARK: - Never mind

    static let neverMindRegex = try! NSRegularExpression(
        pattern: #"(?<![\w'’])(?:never[ \t]?mind|rehne[ \t]+do|chhodo[ \t]+(?:yaar|na)?)(?![\w'’])[,.!…]*"#, options: [.caseInsensitive])
    /// "Never mind the noise" is not a cancel.
    static let neverMindObjects: Set<String> = [
        "the", "that", "about", "him", "her", "them", "it", "me", "us", "what", "how", "if", "whether", "those",
        "this", "my", "your", "his", "their", "our", "all", "anything", "everything", "who", "where", "why", "when",
    ]

    /// "Can you send me the file never mind" → "". "Buy milk. Never mind." → "".
    /// "Never mind, call me tomorrow" → "Call me tomorrow" style restart.
    static func neverMind(_ input: String) -> String {
        var s = input
        var searchFrom = s.startIndex
        while searchFrom < s.endIndex,
              let m = neverMindRegex.firstMatch(in: s, range: NSRange(searchFrom..., in: s)),
              let r = Range(m.range, in: s) {
            let after = s[r.upperBound...]
            let nextWord = after.split(whereSeparator: { $0.isWhitespace }).first.map(CleanupWords.key)
            let endsSentence = s[r].contains(where: { ".!".contains($0) }) || nextWord == nil
                || after.drop(while: { $0 == " " || $0 == "\t" }).first == "\n"
            if !endsSentence, let nextWord, neverMindObjects.contains(nextWord) {
                searchFrom = r.upperBound
                continue
            }
            var before = String(s[..<r.lowerBound])
            while let last = before.last, " ,;\t…".contains(last) { before.removeLast() }
            var sentenceStart = lastSentenceBreak(in: before)
            if before[sentenceStart...].trimmingCharacters(in: .whitespaces).isEmpty {
                // "Buy milk. Never mind." cancels the sentence before.
                var trimmed = String(before[..<sentenceStart])
                while let last = trimmed.last, " .!?\t".contains(last) { trimmed.removeLast() }
                if trimmed.last == "\n" || trimmed.isEmpty {
                    sentenceStart = before.startIndex
                    before = trimmed
                } else {
                    before = trimmed
                    sentenceStart = lastSentenceBreak(in: before)
                }
            }
            let head = String(before[..<sentenceStart])
            var tail = String(after).drop(while: { $0 == " " || $0 == "\t" })
            if let c = tail.first, ",;".contains(c) { tail = tail.dropFirst().drop(while: { $0 == " " }) }
            let joined = head.isEmpty || head.hasSuffix("\n") || tail.isEmpty || tail.first == "\n" ? head + tail : head + " " + tail
            searchFrom = joined.index(joined.startIndex, offsetBy: head.count)
            s = joined
        }
        return s
    }

    // MARK: - Helpers

    /// Index just after the last sentence break (". ", "! ", "? ", newline) in `s`.
    static func lastSentenceBreak(in s: String) -> String.Index {
        var i = s.endIndex
        while i > s.startIndex {
            let p = s.index(before: i)
            let c = s[p]
            if c == "\n" { return i }
            if ".!?".contains(c), i == s.endIndex || s[i] == " " || s[i] == "\t" || s[i] == "\n" { return i }
            i = p
        }
        return s.startIndex
    }

    /// Index of the first sentence break in `s` (or its end). Decimals and domains don't count.
    static func firstSentenceBreak(in s: String) -> String.Index {
        var i = s.startIndex
        while i < s.endIndex {
            let c = s[i]
            if c == "\n" { return i }
            if ".!?".contains(c) {
                let n = s.index(after: i)
                if n == s.endIndex || s[n] == " " || s[n] == "\t" || s[n] == "\n" { return i }
            }
            i = s.index(after: i)
        }
        return s.endIndex
    }

    private static func words(_ s: String) -> [String] {
        s.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
    }

    private static func leadingSpace(_ s: String) -> String { s.hasPrefix(" ") ? " " : "" }

    private static func markerKey(_ m: NSTextCheckingResult, in s: String) -> String {
        for i in 0..<markers.count where m.range(at: i + 2).location != NSNotFound {
            if let r = Range(m.range(at: i + 2), in: s) { return s[r].lowercased() }
        }
        return ""
    }

    private static func trailingPunctuation(_ w: String) -> String {
        String(w.reversed().prefix(while: { ",;:".contains($0) }).reversed())
    }

    private static func stripTrailingPunctuation(_ w: String) -> String {
        var w = w
        while let last = w.last, ",;:".contains(last) { w.removeLast() }
        return w
    }
}
