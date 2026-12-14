import Foundation

/// Deterministic style rules, run on text after `TextCleaner` (and after the optional AI pass).
/// Pure functions; URLs, paths, file names, code and identifiers are never changed, and Hinglish
/// words are never respelled.
enum StyleRules {
    struct Options {
        /// Very casual starts sentences in lower case in personal messaging.
        var lowercaseVeryCasual = true
        /// Indian number grouping (12,34,567; lakh/crore). Numbers belong to `TextCleaner`, so Bolo
        /// passes its formatter in here; `nil` leaves numbers alone.
        var indianNumbers: ((String) -> String)? = nil

        init(lowercaseVeryCasual: Bool = true, indianNumbers: ((String) -> String)? = nil) {
            self.lowercaseVeryCasual = lowercaseVeryCasual
            self.indianNumbers = indianNumbers
        }
    }

    static func apply(_ text: String, _ resolved: ResolvedStyle, indianNumbers: ((String) -> String)? = nil) -> String {
        apply(text, style: resolved.style, category: resolved.category, variant: resolved.variant,
              options: Options(lowercaseVeryCasual: resolved.lowercaseVeryCasual, indianNumbers: indianNumbers))
    }

    static func apply(_ text: String, style: Style, category: AppCategory, variant: EnglishVariant,
                      options: Options = Options()) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Raw (AI apps): punctuation only, which TextCleaner already did.
        guard style != .raw, !trimmed.isEmpty else { return trimmed }

        let shield = ProtectedText(trimmed)
        var s = shield.text

        if style.appliesSpelling {
            s = SpellingVariants.convert(s, to: variant)
            if variant == .india, let indianNumbers = options.indianNumbers { s = indianNumbers(s) }
        }

        switch style {
        case .formal:
            s = expandInformal(s)
            s = addFinalStop(s, minWords: 2)
        case .casual:
            if category.isMessaging { s = dropFinalStop(s) }
        case .veryCasual:
            if category == .personalMessaging, options.lowercaseVeryCasual { s = lowercaseSentenceStarts(s) }
            s = dropFinalStop(s)
        case .excited:
            s = exclaim(s)
            if category.isMessaging { s = dropFinalStop(s) }
        case .code:
            s = lowercaseSentenceStarts(s, keepI: true)
            s = dropFinalStop(s)
        case .raw:
            break
        }
        return shield.restore(s)
    }

    // MARK: - Final full stop

    /// Drops one final "." (keeps "...", "?", "!" and a full stop after a placeholder's own text).
    static func dropFinalStop(_ s: String) -> String {
        var s = s
        while let last = s.last, last.isWhitespace { s.removeLast() }
        guard s.hasSuffix("."), !s.hasSuffix(".."), !s.hasSuffix("…") else { return s }
        // Abbreviations that end in a dot keep it: "etc.", "a.m."
        let lastWord = s.dropLast().split(whereSeparator: { $0.isWhitespace }).last.map(String.init)?.lowercased() ?? ""
        if ["etc", "a.m", "p.m", "e.g", "i.e", "vs", "inc", "ltd"].contains(lastWord) { return s }
        s.removeLast()
        return s
    }

    static func addFinalStop(_ s: String, minWords: Int) -> String {
        guard let last = s.last, last.isLetter || last.isNumber || last == ProtectedText.close || last == ")" else { return s }
        let lastLine = s.split(separator: "\n").last ?? Substring(s)
        // Lists and headings ("Agenda:", bullet lines) aren't sentences.
        if lastLine.hasPrefix("- ") || lastLine.hasPrefix("• ") { return s }
        return lastLine.split(whereSeparator: \.isWhitespace).count >= minWords ? s + "." : s
    }

    // MARK: - Formal

    static let informal: [(String, String)] = [
        ("gonna", "going to"), ("wanna", "want to"), ("gotta", "have to"), ("kinda", "kind of"),
        ("sorta", "sort of"), ("lemme", "let me"), ("gimme", "give me"), ("dunno", "don't know"),
        ("ya know", "you know"), ("y'all", "you all"),
    ]

    static func expandInformal(_ s: String) -> String {
        var s = s
        for (from, to) in informal {
            s = replaceWord(s, from, with: to)
        }
        return s
    }

    // MARK: - Case

    /// Lower-cases the first word of each sentence when it's a plain capitalised word ("Hey" → "hey").
    /// Leaves "I", acronyms, mixed case ("iPhone") and words that are capitalised mid-sentence too
    /// (likely names: "Priya").
    static func lowercaseSentenceStarts(_ s: String, keepI: Bool = true) -> String {
        var chars = Array(s)
        let names = capitalisedMidSentence(chars)
        for start in sentenceStarts(chars) {
            var end = start
            while end < chars.count, chars[end].isLetter || chars[end] == "'" || chars[end] == "’" { end += 1 }
            let word = String(chars[start..<end])
            guard let first = word.first, first.isUppercase else { continue }
            let letters = word.filter(\.isLetter)
            let rest = letters.dropFirst()
            guard !rest.isEmpty || first != "I" else { continue }             // "I"
            if keepI, word == "I" || word.hasPrefix("I'") || word.hasPrefix("I’") { continue }
            guard rest == rest.lowercased() else { continue }                 // "NASA", "iOS"-like
            if names.contains(letters) { continue }
            chars[start] = Character(first.lowercased())
        }
        return String(chars)
    }

    /// Indices of the first letter of each sentence.
    static func sentenceStarts(_ chars: [Character]) -> [Int] {
        var starts: [Int] = []
        var expecting = true
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c == ProtectedText.open {
                // A placeholder starts the sentence: don't touch the word after it.
                expecting = false
                while i < chars.count, chars[i] != ProtectedText.close { i += 1 }
            } else if expecting, c.isLetter {
                starts.append(i)
                expecting = false
            } else if c == "\n" {
                expecting = true
            } else if c == "." || c == "!" || c == "?" {
                let next = i + 1 < chars.count ? chars[i + 1] : " "
                if next == " " || next == "\n" { expecting = true }
            } else if c.isNumber {
                expecting = false
            }
            i += 1
        }
        return starts
    }

    private static func capitalisedMidSentence(_ chars: [Character]) -> Set<String> {
        let starts = Set(sentenceStarts(chars))
        var names = Set<String>()
        var i = 0
        while i < chars.count {
            if chars[i].isLetter, i == 0 || !chars[i - 1].isLetter {
                var end = i
                while end < chars.count, chars[end].isLetter { end += 1 }
                if !starts.contains(i), chars[i].isUppercase { names.insert(String(chars[i..<end])) }
                i = end
            } else {
                i += 1
            }
        }
        return names
    }

    // MARK: - Excited

    /// Sentences that are exclamations by their wording, not by tone.
    static let exclamationOpeners = [
        "wow", "woohoo", "woo hoo", "yay", "hooray", "hurray", "hurrah", "omg", "oh my god", "bravo",
        "congrats", "congratulations", "well done", "great job", "great work", "great news", "nice work",
        "nice one", "good job", "awesome", "amazing", "fantastic", "brilliant", "what a", "how amazing",
        "happy birthday", "happy anniversary", "happy new year", "happy diwali", "happy holi", "happy eid",
        "welcome to", "welcome aboard", "thank you so much", "thanks so much", "thanks a ton", "thanks a lot",
        "best of luck", "good luck", "let's go", "can't wait", "cannot wait", "love it", "love this",
        "i love it", "i love this", "that's amazing", "that's awesome", "that's great", "this is amazing",
        "this is awesome", "so excited", "so proud", "so happy", "badhai ho", "mubarak ho", "shabash", "wah",
    ]
    static let exclamationPhrases = ["so excited", "can't wait", "so proud of", "congrats", "congratulations"]
    /// At most this many "!" added per dictation.
    static let maxExclamations = 2

    static func exclaim(_ s: String) -> String {
        var added = 0
        var out = ""
        for sentence in splitSentences(s) {
            guard added < maxExclamations else { out += sentence; continue }
            let body = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = body.lowercased().replacingOccurrences(of: "’", with: "'")
            let exclamatory = exclamationOpeners.contains { opener in
                lower.hasPrefix(opener) && (lower.count == opener.count || !lower[lower.index(lower.startIndex, offsetBy: opener.count)].isLetter)
            } || exclamationPhrases.contains { lower.contains($0) }
            guard exclamatory, !body.hasSuffix("!"), !body.hasSuffix("?"), !body.hasSuffix("…"), !body.hasSuffix("..") else {
                out += sentence
                continue
            }
            let trailing = String(sentence.reversed().prefix(while: \.isWhitespace).reversed())
            var core = String(sentence.dropLast(trailing.count))
            if core.hasSuffix(".") { core.removeLast() }
            guard let last = core.last, last.isLetter || last.isNumber || last == ProtectedText.close || last == ")" else {
                out += sentence
                continue
            }
            out += core + "!" + trailing
            added += 1
        }
        return out
    }

    /// Splits after ". ", "! ", "? " and line breaks. Each part keeps its trailing whitespace, so
    /// joining the parts gives back the text.
    static func splitSentences(_ s: String) -> [String] {
        let chars = Array(s)
        var parts: [String] = []
        var current = ""
        var i = 0
        while i < chars.count {
            let c = chars[i]
            current.append(c)
            i += 1
            let ends = c == "\n" || ((c == "." || c == "!" || c == "?") && (i == chars.count || chars[i].isWhitespace))
            guard ends else { continue }
            while i < chars.count, chars[i].isWhitespace {
                current.append(chars[i])
                i += 1
            }
            parts.append(current)
            current = ""
        }
        if !current.isEmpty { parts.append(current) }
        return parts
    }

    // MARK: - Helpers

    /// Replaces a whole word or phrase, case-insensitively, keeping a leading capital.
    static func replaceWord(_ s: String, _ word: String, with replacement: String) -> String {
        let pattern = "(?<![\\w'’])" + NSRegularExpression.escapedPattern(for: word) + "(?![\\w'’])"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return s }
        var out = s
        for m in regex.matches(in: s, range: NSRange(s.startIndex..., in: s)).reversed() {
            guard let r = Range(m.range, in: out) else { continue }
            let found = out[r]
            var rep = replacement
            if found.first?.isUppercase == true { rep = rep.prefix(1).uppercased() + rep.dropFirst() }
            out.replaceSubrange(r, with: rep)
        }
        return out
    }
}
