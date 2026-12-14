import Foundation

/// Rule-based cleanup of dictated text. Pure functions, unit-tested, never translates.
///
/// Order: spoken commands → backtracking ("scratch that", "no, I meant") → fillers →
/// stutters → punctuation → capitals.
enum TextCleaner {
    struct Options: Equatable {
        var removeFillers = true
        var handleCorrections = true
        /// End with a full stop when the text is a sentence or more and has none.
        var addFinalPunctuation = true
    }

    static func clean(_ input: String, options: Options = Options()) -> String {
        var s = input.replacingOccurrences(of: "\r\n", with: "\n")
        s = collapseSpaces(s)
        s = spokenCommands(s)
        if options.handleCorrections {
            s = scratchThat(s)
            s = corrections(s)
        }
        if options.removeFillers {
            s = removeFillers(s)
        }
        s = removeStutters(s)
        s = fixPunctuation(s)
        s = fixCapitals(s)
        if options.addFinalPunctuation {
            s = addFinalStop(s)
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Spoken commands

    static func spokenCommands(_ s: String) -> String {
        var s = s
        s = replace(s, #"[ \t]*\bnew paragraph\b[,.;!?]?[ \t]*"#, with: "\n\n")
        s = replace(s, #"[ \t]*\bnew line\b[,.;!?]?[ \t]*"#, with: "\n")
        return s
    }

    // MARK: - Backtracking

    /// "…first idea. Scratch that. Second idea." → "…Second idea."
    /// Deletes from the last sentence break before "scratch that" up to and including it.
    static func scratchThat(_ s: String) -> String {
        var s = s
        let marker = try! NSRegularExpression(pattern: #"\b(?:scratch that|delete that|strike that)\b[.,!;]*[ \t]*"#,
                                              options: [.caseInsensitive])
        while let m = marker.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
              let r = Range(m.range, in: s) {
            var before = String(s[..<r.lowerBound])
            let after = String(s[r.upperBound...])
            // Drop trailing spaces and the break that ends the sentence being scratched.
            while let last = before.last, last == " " || last == "," || last == "." || last == "!" || last == "?" || last == ";" || last == "…" {
                before.removeLast()
            }
            if let cut = before.lastIndex(where: { ".!?\n".contains($0) }) {
                before = String(before[...cut])
            } else {
                before = ""
            }
            s = before.isEmpty || before.hasSuffix("\n") ? before + after : before + " " + after
        }
        return s
    }

    /// Markers that mean "replace what I just said with what follows".
    static let correctionPattern = #"[ \t]*[,.…]*[ \t]*\b(?:no,?[ \t]+(?:sorry,?[ \t]+)?i meant(?: to say)?|sorry,?[ \t]+i meant(?: to say)?|oops,?[ \t]+i meant|no,?[ \t]+no|nahi,?[ \t]+nahi|nahi(?=,))\b[,.…]*[ \t]*"#

    /// "Let's meet at 3, no I meant 4" → "Let's meet at 4".
    /// "kal ki sync 3 baje… nahi, 4 baje kar do" → "kal ki sync 4 baje kar do".
    static func corrections(_ s: String) -> String {
        let marker = try! NSRegularExpression(pattern: correctionPattern, options: [.caseInsensitive])
        var s = s
        var searchFrom = s.startIndex
        while searchFrom < s.endIndex,
              let m = marker.firstMatch(in: s, range: NSRange(searchFrom..., in: s)),
              let r = Range(m.range, in: s) {
            let before = String(s[..<r.lowerBound])
            let after = String(s[r.upperBound...])

            // The sentence being corrected: text since the last sentence break.
            let sentenceStart = before.lastIndex(where: { ".!?\n".contains($0) }).map { before.index(after: $0) } ?? before.startIndex
            let head = String(before[..<sentenceStart])
            let sentence = String(before[sentenceStart...])
            var sentenceWords = sentence.split(separator: " ").map(String.init)

            // The replacement: text after the marker up to the next sentence break.
            let replacementEnd = after.firstIndex(where: { ".!?\n".contains($0) }) ?? after.endIndex
            let replacement = String(after[..<replacementEnd]).trimmingCharacters(in: .whitespaces)
            let rest = String(after[replacementEnd...])
            let replacementWords = replacement.split(separator: " ").map(String.init)

            // Nothing to correct (e.g. "No, no, that's fine." at the start of a sentence).
            guard !sentenceWords.isEmpty, !replacementWords.isEmpty else {
                searchFrom = r.upperBound
                continue
            }

            let start = alignmentStart(old: sentenceWords, new: replacementWords)
            sentenceWords.removeSubrange(start...)
            sentenceWords.append(contentsOf: replacementWords)
            let leading = sentence.hasPrefix(" ") ? " " : ""
            let rebuilt = head + leading + sentenceWords.joined(separator: " ")
            s = rebuilt + rest
            searchFrom = s.index(s.startIndex, offsetBy: min(rebuilt.count, s.count))
        }
        return s
    }

    /// Where in `old` the corrected phrase starts. Lines up a word the two share
    /// ("at 3 pm" / "4 pm" → replace "3 pm"); otherwise replaces as many words as were said.
    static func alignmentStart(old: [String], new: [String]) -> Int {
        let oldKeys = old.map(key)
        for (j, word) in new.map(key).enumerated() where !word.isEmpty {
            if let i = oldKeys.lastIndex(of: word), i - j >= 0 {
                return i - j
            }
        }
        return max(old.count - new.count, 0)
    }

    private static func key(_ w: String) -> String {
        w.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    // MARK: - Fillers

    /// Sounds that are never words.
    static let soundFillers = #"u+m+|u+h+m*|uhm|e+r+m+|hmm+|mm+|a+h+|e+h|er"#
    /// Discourse fillers, removed only when set off by commas or at a sentence edge.
    static let phraseFillers = #"you know|i mean|like|matlab|yaani|yaar|basically"#

    static func removeFillers(_ s: String) -> String {
        var s = s
        // ", uh," / ", you know," between commas: drop both commas.
        s = replace(s, #",[ \t]*(?:\#(soundFillers)|\#(phraseFillers))[ \t]*,"#, with: "")
        // "um", "uh" … anywhere, with a comma that hangs off them.
        s = replace(s, #"(?<![\w'])(?:\#(soundFillers))(?![\w'])[,…]*"#, with: "")
        // "…, yaar." — at the end of a sentence.
        s = replace(s, #",[ \t]*(?:\#(phraseFillers))(?=[ \t]*(?:[.!?;]|$))"#, with: "")
        // "You know, …" — at the start of a sentence.
        s = replace(s, #"(?:(?<=^)|(?<=[.!?\n])|(?<=[.!?][ \t]))[ \t]*(?:\#(phraseFillers))[ \t]*,[ \t]*"#, with: "")
        // Hinglish openers at the start of a sentence: "Matlab we should go" → "we should go".
        s = replace(s, #"(?:(?<=^)|(?<=[.!?\n][ \t]))(?:matlab|yaani)[ \t]+"#, with: "")
        return s
    }

    // MARK: - Stutters

    /// Repeats that are normal emphasis, not stutters ("very very good", "haan haan").
    static let emphasisRepeats: Set<String> = [
        "very", "so", "really", "bye", "ha", "no", "yes", "more", "many", "slowly", "fast", "little",
        "haan", "na", "nahi", "chalo", "jaldi", "bas", "that", "had", "is", "ok", "okay",
    ]

    static func removeStutters(_ s: String) -> String {
        // Restarted phrases: "how can we, how can we make it" → "how can we make it".
        let phrase = replace(s, #"\b((?:[\w'’]+[ \t]+){1,3}[\w'’]+)[,…]?[ \t]+\1\b"#, with: "$1")
        let regex = try! NSRegularExpression(pattern: #"\b(\w+)(?:[ \t]+\1\b)+"#, options: [.caseInsensitive])
        var out = phrase
        for m in regex.matches(in: phrase, range: NSRange(phrase.startIndex..., in: phrase)).reversed() {
            guard let whole = Range(m.range, in: out), let wordRange = Range(m.range(at: 1), in: out) else { continue }
            let word = String(out[wordRange])
            if emphasisRepeats.contains(word.lowercased()) || word.allSatisfy(\.isNumber) { continue }
            out.replaceSubrange(whole, with: word)
        }
        return out
    }

    // MARK: - Punctuation and capitals

    static func fixPunctuation(_ s: String) -> String {
        var s = collapseSpaces(s)
        s = replace(s, #"[ \t]+([,.!?;:…])"#, with: "$1")            // "word ," → "word,"
        s = replace(s, #"([,;:])(?:[ \t]*[,;:])+"#, with: "$1")       // ",," → ","
        s = replace(s, #"[,;:][ \t]*([.!?…])"#, with: "$1")           // ", ." → "."
        s = replace(s, #"([.!?])[ \t]*[,;:]"#, with: "$1")            // ". ," → "."
        s = replace(s, #"(?<!\.)\.\.(?!\.)"#, with: ".")              // ".." → "." (keep "...")
        s = replace(s, #"(^|\n)[ \t]*[,;:.…]+[ \t]*"#, with: "$1")    // leading punctuation
        s = replace(s, #"([,;!?])(?=[A-Za-z])"#, with: "$1 ")         // "a,b" → "a, b"
        s = replace(s, #"[ \t]*\n[ \t]*"#, with: "\n")
        return collapseSpaces(s).trimmingCharacters(in: .whitespaces)
    }

    static func fixCapitals(_ s: String) -> String {
        var s = replace(s, #"(?<![\w'’])i(?=(?:['’](?:m|ve|ll|d|s))?(?![\w'’]))"#, with: "I")
        // First letter of the text, of each sentence, and of each line.
        var chars = Array(s)
        var capitaliseNext = true
        for i in chars.indices {
            let c = chars[i]
            if capitaliseNext, c.isLetter {
                // Leave "iPhone", "eBay" alone.
                let next = i + 1 < chars.count ? chars[i + 1] : " "
                if !(c.isLowercase && next.isUppercase) {
                    chars[i] = Character(c.uppercased())
                }
                capitaliseNext = false
            } else if c == "." || c == "!" || c == "?" || c == "\n" {
                // Don't treat decimals ("3.5") or domains ("bolo.app") as sentence ends.
                let next = i + 1 < chars.count ? chars[i + 1] : " "
                if c == "\n" || next == " " || next == "\n" { capitaliseNext = true }
            } else if c.isLetter || c.isNumber {
                capitaliseNext = false
            }
        }
        s = String(chars)
        return s
    }

    static func addFinalStop(_ s: String) -> String {
        let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let last = trimmed.last, last.isLetter || last.isNumber else { return trimmed }
        let lastLine = trimmed.split(separator: "\n").last ?? Substring(trimmed)
        let words = lastLine.split(whereSeparator: \.isWhitespace).count
        return words >= 4 ? trimmed + "." : trimmed
    }

    // MARK: - Helpers

    static func collapseSpaces(_ s: String) -> String {
        replace(s, #"[ \t]{2,}"#, with: " ")
    }

    static func replace(_ s: String, _ pattern: String, with template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .anchorsMatchLines]) else {
            assertionFailure("Bad pattern \(pattern)")
            return s
        }
        return regex.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: template)
    }
}

/// Guesses whether text is Hinglish (Hindi in Roman script mixed with English).
enum LanguageGuess {
    /// Common Hindi words in Roman script that are rarely English words.
    static let hindiWords: Set<String> = [
        "hai", "hain", "ka", "ki", "ke", "nahi", "nahin", "kya", "mein", "aur", "toh", "kar", "karo", "karna",
        "baje", "kal", "ho", "raha", "rahi", "rahe", "yaar", "acha", "accha", "achha", "haan", "bhi", "ko", "tha",
        "thi", "hum", "tum", "aap", "mujhe", "kaise", "kyun", "kyunki", "abhi", "bas", "chalo", "matlab",
        "yaani", "wala", "wali", "kuch", "sab", "bahut", "bohot", "theek", "thik", "ek", "teen", "par",
        "lekin", "phir", "jab", "agar", "koi", "kaun", "kab", "kahan", "yeh", "woh", "unka", "uska", "mera",
        "meri", "tera", "apna", "hoga", "hogi", "gaya", "gayi", "dena", "lena", "chahiye", "sakte", "sakta",
    ]
    /// Words in that list that are also common in English; they only count alongside others.
    static let ambiguous: Set<String> = ["the", "do", "par", "ho", "ek", "ko", "bas", "kal"]

    static func isHinglish(_ text: String) -> Bool {
        let tokens = text.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
        guard !tokens.isEmpty else { return false }
        let strong = tokens.filter { hindiWords.contains($0) && !ambiguous.contains($0) }.count
        let weak = tokens.filter { ambiguous.contains($0) && $0 != "the" && $0 != "do" }.count
        let score = strong + (strong > 0 ? weak : 0)
        return strong >= 2 || (strong >= 1 && Double(score) / Double(tokens.count) >= 0.2)
    }
}
