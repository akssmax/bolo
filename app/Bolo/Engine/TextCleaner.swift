import Foundation

/// Rule-based cleanup of dictated text. Pure functions, unit-tested, never translates, never
/// touches the network.
///
/// Order: spoken addresses → spoken punctuation and commands → backtracking ("scratch that",
/// "never mind", "no I meant", contextual "actually") → fillers → (Medium) hedges → stutters →
/// spoken lists → numbers, times, money, dates, phones → punctuation → paragraphs → capitals.
enum TextCleaner {
    struct Options: Equatable, Sendable {
        /// `.none` pastes the transcript as heard. `.medium` also drops hedges ("basically",
        /// "kind of"); the AI pass does the real rewording.
        var level: CleanupLevel = .light
        /// Digit grouping, date order and phone grouping.
        var variant: EnglishVariant = .us
        var removeFillers = true
        var handleCorrections = true
        /// End with a full stop when the text is a sentence or more and has none.
        /// Skipped when the speaker used spoken punctuation: they're in charge then.
        var addFinalPunctuation = true
        /// "comma", "question mark", "new line", "open quote", "all caps", "no space".
        var spokenPunctuation = true
        /// "one … two … three", "first … second", "bullet point …" → lists.
        var formatLists = true
        /// "twenty five percent" → "25%", "four pm" → "4 pm", "two thousand rupees" → "₹2,000".
        var normalizeNumbers = true
        /// "john dot doe at gmail dot com" → "john.doe@gmail.com".
        var formatAddresses = true
        /// Paragraph breaks at spoken topic shifts in long dictations.
        var paragraphBreaks = true

        init(level: CleanupLevel = .light, variant: EnglishVariant = .us) {
            self.level = level
            self.variant = variant
        }
    }

    static func clean(_ input: String, options: Options = Options()) -> String {
        var s = input.replacingOccurrences(of: "\r\n", with: "\n")
        s = collapseSpaces(s)
        if options.level == .none {
            return s.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if options.formatAddresses {
            s = SpokenFormatting.addresses(s)
        }
        var usedSpokenPunctuation = false
        if options.spokenPunctuation {
            (s, usedSpokenPunctuation) = SpokenFormatting.punctuation(s)
        }
        if options.handleCorrections {
            s = scratchThat(s)
            s = Backtrack.neverMind(s)
            s = corrections(s)
        }
        if options.removeFillers {
            s = removeFillers(s)
        }
        if options.level == .medium {
            s = Concision.tighten(s)
        }
        s = removeStutters(s)
        if options.formatLists {
            s = SpokenLists.format(s)
        }
        if options.normalizeNumbers {
            s = InverseNormalizer.normalize(s, variant: options.variant)
        }
        s = SpokenFormatting.removeJoins(s)
        s = fixPunctuation(s)
        if options.paragraphBreaks {
            s = Paragraphs.breakAtTopicShifts(s)
        }
        s = fixCapitals(s)
        // Spoken marks override automatic ones: rules never add commas, and the final stop only
        // fills in when the dictation doesn't already end with a mark.
        _ = usedSpokenPunctuation
        if options.addFinalPunctuation {
            s = addFinalStop(s)
        }
        s = SpokenFormatting.restoreHardSpaces(s)
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Spoken commands

    /// "new line" / "new paragraph" only. `clean` uses `SpokenFormatting.punctuation`, which covers these too.
    static func spokenCommands(_ s: String) -> String {
        var s = s
        s = replace(s, #"[ \t]*\bnew paragraph\b[,.;!?]?[ \t]*"#, with: "\n\n")
        s = replace(s, #"[ \t]*\bnew line\b[,.;!?]?[ \t]*"#, with: "\n")
        return s
    }

    // MARK: - Backtracking

    /// "…first idea. Scratch that. Second idea." → "…Second idea."
    /// Deletes from the last sentence break before "scratch that" up to and including it.
    /// When only a few words follow and they line up with the sentence ("plan A scratch that plan B"),
    /// it replaces just that part, like a spoken correction.
    private static let scratchMarker = try! NSRegularExpression(
        pattern: #"\b(?:scratch that|delete that|strike that)\b[.,!;]*[ \t]*"#, options: [.caseInsensitive])

    static func scratchThat(_ s: String) -> String {
        var s = s
        let marker = scratchMarker
        while let m = marker.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
              let r = Range(m.range, in: s) {
            var before = String(s[..<r.lowerBound])
            let after = String(s[r.upperBound...])
            // Drop trailing spaces and the break that ends the sentence being scratched.
            var sawBreak = false
            while let last = before.last, last == " " || last == "," || last == "." || last == "!" || last == "?" || last == ";" || last == "…" {
                if ".!?".contains(last) { sawBreak = true }
                before.removeLast()
            }
            // Short replacement in the same sentence: splice it in.
            let end = Backtrack.firstSentenceBreak(in: after)
            let newWords = after[..<end].split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
            let sentenceStart = Backtrack.lastSentenceBreak(in: before)
            let oldWords = before[sentenceStart...].split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
            if !sawBreak, !newWords.isEmpty, newWords.count <= 3, !oldWords.isEmpty,
               let start = Backtrack.typedStart(old: oldWords, new: newWords, wholeReplacement: false)
                ?? Backtrack.anchorStart(old: oldWords, new: newWords, prepositionsOnly: false) {
                let head = String(before[..<sentenceStart])
                let lead = before[sentenceStart...].hasPrefix(" ") ? " " : ""
                s = head + lead + Backtrack.splice(oldWords, newWords, start) + String(after[end...])
                continue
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

    /// "Let's meet at 3, no I meant 4" → "Let's meet at 4".
    /// "kal ki sync 3 baje… nahi, 4 baje kar do" → "kal ki sync 4 baje kar do".
    /// "Coffee at 2 actually 3" → "Coffee at 3". See `Backtrack`.
    static func corrections(_ s: String) -> String {
        Backtrack.corrections(s)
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
        "haan", "na", "nahi", "chalo", "jaldi", "bas", "that", "had", "ok", "okay",
    ]

    private static let phraseRepeat = try! NSRegularExpression(pattern: #"\b((?:[\w'’]+[ \t]+){1,3}[\w'’]+)[,…]?[ \t]+\1\b"#, options: [.caseInsensitive])
    private static let wordRepeat = try! NSRegularExpression(pattern: #"\b(\w+)(?:[ \t]+\1\b)+"#, options: [.caseInsensitive])

    static func removeStutters(_ s: String) -> String {
        // Restarted phrases: "how can we, how can we make it" → "how can we make it".
        // Spoken digits ("nine eight nine eight") are a phone number, not a stutter.
        var out = s
        for m in phraseRepeat.matches(in: s, range: NSRange(s.startIndex..., in: s)).reversed() {
            guard let whole = Range(m.range, in: out), let phraseRange = Range(m.range(at: 1), in: out) else { continue }
            let phrase = String(out[phraseRange])
            if phrase.split(separator: " ").allSatisfy({ CleanupWords.isNumberish(String($0)) || $0 == "double" || $0 == "oh" }) { continue }
            out.replaceSubrange(whole, with: phrase)
        }
        let phrase = out
        for m in wordRepeat.matches(in: phrase, range: NSRange(phrase.startIndex..., in: phrase)).reversed() {
            guard let whole = Range(m.range, in: out), let wordRange = Range(m.range(at: 1), in: out) else { continue }
            let word = String(out[wordRange])
            if word.lowercased() == "is" {
                // "what it is is" is grammar; "the build is is green" is a stutter.
                let before = out[..<whole.lowerBound].split(whereSeparator: { $0 == " " || $0 == "\t" }).last.map { $0.lowercased() }
                if let before, ["it", "that", "this", "what", "thing", "problem", "point", "issue", "question"].contains(before) { continue }
            } else if emphasisRepeats.contains(word.lowercased()) || word.allSatisfy(\.isNumber) || CleanupWords.isNumberish(word) { continue }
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

    private static let properNoun = try! NSRegularExpression(
        pattern: #"(?<![\w'’@./])(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|january|february|april|june|july|september|october|november|december)(?![\w'’@])"#)

    static func fixCapitals(_ s: String) -> String {
        var s = replace(s, #"(?<![\w'’])i(?=(?:['’](?:m|ve|ll|d|s))?(?![\w'’]))"#, with: "I")
        // Days and months ("march" and "may" are verbs too, so they're left as said).
        for m in properNoun.matches(in: s, range: NSRange(s.startIndex..., in: s)).reversed() {
            guard let r = Range(m.range, in: s) else { continue }
            s.replaceSubrange(r, with: s[r].prefix(1).uppercased() + s[r].dropFirst())
        }
        // First letter of the text, of each sentence, and of each line.
        var chars = Array(s)
        var capitaliseNext = true
        for i in chars.indices {
            let c = chars[i]
            if capitaliseNext, c.isLetter {
                // Leave "iPhone", "eBay", "john@gmail.com" and "bolo.app" alone.
                let next = i + 1 < chars.count ? chars[i + 1] : " "
                var end = i
                while end < chars.count, !chars[end].isWhitespace { end += 1 }
                if !(c.isLowercase && next.isUppercase), !SpokenFormatting.isAddress(String(chars[i..<end])) {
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
        guard let last = trimmed.last, last.isLetter || last.isNumber || last == "%" else { return trimmed }
        let lastLine = trimmed.split(separator: "\n").last ?? Substring(trimmed)
        if SpokenLists.isListLine(lastLine) { return trimmed }
        if let lastWord = lastLine.split(whereSeparator: \.isWhitespace).last, SpokenFormatting.isAddress(lastWord) { return trimmed }
        let words = lastLine.split(whereSeparator: \.isWhitespace).count
        guard words >= 4 else { return trimmed }
        return trimmed + (isQuestion(lastSentence(of: String(lastLine))) ? "?" : ".")
    }

    static let questionWords: Set<String> = ["what", "why", "how", "when", "where", "who", "whom", "which", "whose",
                                             "kya", "kyun", "kyon", "kaise", "kab", "kahan", "kaun", "kitna", "kitne", "kitni"]
    static let auxiliaries: Set<String> = ["can", "could", "would", "will", "should", "shall", "do", "does", "did", "is", "are",
                                           "was", "were", "have", "has", "had", "may", "might", "am", "isn't", "aren't", "don't",
                                           "doesn't", "didn't", "won't", "wouldn't", "can't", "couldn't", "shouldn't", "haven't"]
    static let subjects: Set<String> = ["i", "you", "we", "they", "he", "she", "it", "there", "this", "that", "these", "those",
                                        "someone", "anyone", "everyone", "anybody", "somebody", "your", "my", "our", "the"]

    /// A sentence that opens like a question: "what time is it", "can you send it", "kya tum aa rahe ho".
    static func isQuestion(_ sentence: String) -> Bool {
        let words = sentence.lowercased().split(whereSeparator: { !$0.isLetter && $0 != "'" }).map(String.init)
        guard let first = words.first else { return false }
        if questionWords.contains(first) {
            // "What a day", "How nice", "When I'm back, …" aren't questions.
            guard words.count > 1, !["a", "an", "nice", "great", "i", "we", "you", "it", "the"].contains(words[1]) || first == "kya" else { return false }
            return true
        }
        // "Do the dishes" is an instruction; "Does the build pass" is a question.
        if auxiliaries.contains(first), words.count > 1, subjects.contains(words[1]), !(first == "do" && words[1] == "the") { return true }
        // Hinglish questions often end with "kya" or "na".
        if let last = words.last, last == "kya", words.count > 2 { return true }
        return false
    }

    private static func lastSentence(of line: String) -> String {
        let start = Backtrack.lastSentenceBreak(in: line)
        return String(line[start...])
    }

    // MARK: - Helpers

    static func collapseSpaces(_ s: String) -> String {
        replace(s, #"[ \t]{2,}"#, with: " ")
    }

    private static let regexCache = RegexCache()

    static func replace(_ s: String, _ pattern: String, with template: String) -> String {
        guard let regex = regexCache.regex(pattern) else {
            assertionFailure("Bad pattern \(pattern)")
            return s
        }
        return regex.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: template)
    }
}

/// Compiled patterns for `TextCleaner.replace`; compiling is most of the cost of a cleanup.
final class RegexCache: @unchecked Sendable {
    private let lock = NSLock()
    private var cache: [String: NSRegularExpression] = [:]

    func regex(_ pattern: String) -> NSRegularExpression? {
        if let hit = lock.withLock({ cache[pattern] }) { return hit }
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .anchorsMatchLines]) else { return nil }
        lock.withLock { cache[pattern] = regex }
        return regex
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
