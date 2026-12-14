import Foundation

/// Turns spoken lists into written ones.
///
/// "my goals are one ship the app two fix the bugs three rest" →
/// "My goals are:\n1. Ship the app\n2. Fix the bugs\n3. Rest"
///
/// Markers: "one/two/three", "first/second/third" (and "firstly"), "number one/number two",
/// Hindi "pehla/doosra/teesra", and "bullet point" for "- " items. Needs at least two items.
/// Plain counting words need more evidence than ordinals, so prose like "one dog and two cats"
/// stays prose.
enum SpokenLists {
    enum Family: Equatable { case cardinal, ordinal, numbered, bullet }

    static let cardinals: [String: Int] = [
        "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
        "1": 1, "2": 2, "3": 3, "4": 4, "5": 5, "6": 6, "7": 7, "8": 8, "9": 9, "10": 10,
    ]
    static let ordinals: [String: Int] = [
        "first": 1, "firstly": 1, "second": 2, "secondly": 2, "third": 3, "thirdly": 3, "fourth": 4, "fourthly": 4,
        "fifth": 5, "fifthly": 5, "sixth": 6, "seventh": 7, "eighth": 8, "ninth": 9, "tenth": 10,
        "pehla": 1, "pehli": 1, "pahla": 1, "pahli": 1,
        "doosra": 2, "doosri": 2, "dusra": 2, "dusri": 2, "doosre": 2, "dusre": 2,
        "teesra": 3, "teesri": 3, "tisra": 3, "tisri": 3, "teesre": 3,
        "chautha": 4, "chauthi": 4, "chotha": 4, "chothi": 4,
        "paanchva": 5, "paanchvi": 5, "panchva": 5, "panchvi": 5, "paanchwa": 5,
    ]
    /// Words that introduce a list.
    static let introCues: Set<String> = [
        "following", "list", "things", "items", "points", "steps", "reasons", "goals", "tasks", "priorities", "agenda",
        "options", "ideas", "questions", "issues", "todo", "to-do", "todos", "problems", "changes", "bugs", "features",
        "requirements", "notes", "topics", "cheezein", "cheezen", "kaam", "baatein", "points:", "are", "is", "include", "includes",
    ]
    static let connectors: Set<String> = ["and", "then", "also", "plus", "aur", "phir", "or", "next"]
    /// Discourse words that may come right before a list; dropped when they're all the intro has.
    static let leadIns: Set<String> = ["so", "okay", "ok", "well", "now", "alright", "right", "toh", "and", "then", "um", "uh"]
    static let ordinalBlockersAfter: Set<String> = [
        "time", "times", "place", "half", "of", "class", "hand", "aid", "name", "floor", "thing", "person", "prize", "year",
        "day", "week", "month", "round", "come", "served", "and", "or", "to", "rate", "date", "impression", "impressions",
        "language", "world", "gear", "grade", "draft", "line", "base", "lady", "born", "cousin", "hand", "look", "glance",
        "opinion", "attempt", "try", "part", "parts", "draft", "drafts", "half", "choice", "priority", "half", "quarter", "class", "baar", "din", "wala", "wali",
    ]
    static let cardinalBlockersAfter: Set<String> = CleanupWords.numberSuffixes.union([
        "or", "and", "of", "more", "less", "to", "by", "time", "times", "another", "thing", "day", "two", "three", "four",
        "five", "six", "seven", "eight", "nine", "ten", "o'clock", "point", "hundred", "thousand", "million", "lakh",
        "crore", "percent", "half", "quarter", "dozen", "plus", "minus", "x", "%", "baje", "and", "-",
    ])
    static let blockersBefore: Set<String> = CleanupWords.determiners.union([
        "at", "by", "to", "from", "of", "in", "for", "about", "around", "with", "than", "under", "over", "only", "just",
        "chapter", "page", "step", "version", "room", "number", "level", "phase", "every", "the", "my", "per", "came",
        "come", "finished", "finish", "ranked", "rank", "got",
    ])

    struct Marker {
        var family: Family
        var value: Int
        /// Tokens the marker takes ("number one" and "bullet point" take two).
        var first: Int
        var length: Int
        var strict: Bool
        var punctuated: Bool
    }

    static func format(_ s: String) -> String {
        var out = s
        for _ in 0..<3 {
            guard let next = formatFirstList(out), next != out else { break }
            out = next
        }
        return out
    }

    private static func formatFirstList(_ s: String) -> String? {
        let tokens = CleanupTokens.tokenize(s)
        guard tokens.count >= 4 else { return nil }
        let keys = tokens.map { $0.key.trimmingCharacters(in: CharacterSet(charactersIn: "\u{E000}")) }

        var candidates: [Marker] = []
        var i = 0
        while i < tokens.count {
            if let m = marker(at: i, tokens: tokens, keys: keys) { candidates.append(m); i += m.length } else { i += 1 }
        }
        guard candidates.count >= 2 else { return nil }

        for (ci, start) in candidates.enumerated() where start.value == 1 && (start.strict || start.family == .bullet || start.family == .numbered) {
            var chain = [start]
            for m in candidates[(ci + 1)...] where m.family == start.family {
                let last = chain[chain.count - 1]
                let expected = start.family == .bullet ? 1 : last.value + 1
                guard m.value == expected else { if m.value == 1 { break } else { continue } }
                // At least one real word between markers.
                let between = (last.first + last.length)..<m.first
                guard between.contains(where: { !CleanupWords.isNumberish(keys[$0]) && !keys[$0].isEmpty }) else { break }
                // An item ends at a sentence break only if the next marker follows straight away.
                if let stop = between.dropLast().first(where: { tokens[$0].trail.contains(where: { ".!?".contains($0) }) || tokens[$0].breakAfter && s[tokens[$0].range.upperBound...].prefix(2).contains("\n") }), stop < m.first - 1 { break }
                chain.append(m)
            }
            if let built = build(s, tokens: tokens, keys: keys, chain: chain) { return built }
        }
        return nil
    }

    private static func build(_ s: String, tokens: [CleanupToken], keys: [String], chain: [Marker]) -> String? {
        let family = chain[0].family
        let first = chain[0].first
        // Intro cue: "my goals are", "the steps:", "following".
        let introRange = max(0, first - 6)..<first
        let hasCue = (first > 0 && tokens[first - 1].trail.contains(":"))
            || introRange.contains(where: { introCues.contains(keys[$0]) })
        switch family {
        case .cardinal:
            guard chain.count >= 3 || (chain.count >= 2 && hasCue) else { return nil }
        case .ordinal, .numbered, .bullet:
            guard chain.count >= 2 else { return nil }
        }

        // Item text.
        var items: [String] = []
        var endOfList = s.endIndex
        for (n, m) in chain.enumerated() {
            let contentStart = m.first + m.length
            guard contentStart < tokens.count else { return nil }
            let lo = tokens[contentStart].range.lowerBound
            var hi: String.Index
            if n + 1 < chain.count {
                hi = tokens[chain[n + 1].first].range.lowerBound
            } else {
                // The last item runs to the end of its sentence.
                var k = contentStart
                while k < tokens.count - 1, !tokens[k].trail.contains(where: { ".!?".contains($0) }),
                      !s[tokens[k].range.upperBound..<tokens[k + 1].range.lowerBound].contains("\n") { k += 1 }
                hi = tokens[k].range.upperBound
                endOfList = hi
            }
            var item = String(s[lo..<hi]).trimmingCharacters(in: .whitespacesAndNewlines)
            item = trimItem(item)
            guard !item.isEmpty else { return nil }
            // Plain counting words: items must be phrases, unless the marker was set off ("One, …").
            if family == .cardinal, n + 1 < chain.count, !m.punctuated, !hasCue,
               item.split(separator: " ").count < 2 { return nil }
            items.append(item)
        }

        // Intro.
        var intro = String(s[..<tokens[first].range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        // "Okay so first …" — an intro of only lead-in words goes.
        if intro.split(separator: " ").allSatisfy({ leadIns.contains(CleanupWords.key($0)) }) { intro = "" }
        if !intro.isEmpty {
            while let last = intro.last, ",;".contains(last) { intro.removeLast() }
            if let last = intro.last, !".:!?\n".contains(last) { intro += ":" }
        }
        let lines = items.enumerated().map { n, item in
            (family == .bullet ? "- " : "\(n + 1). ") + capitalised(item)
        }
        var out = intro.isEmpty ? "" : intro + "\n"
        out += lines.joined(separator: "\n")
        let rest = String(s[endOfList...]).trimmingCharacters(in: .whitespacesAndNewlines)
        let restText = rest.drop(while: { ".!?,;".contains($0) }).trimmingCharacters(in: .whitespaces)
        if !restText.isEmpty { out += "\n\n" + restText }
        return out
    }

    private static func marker(at i: Int, tokens: [CleanupToken], keys: [String]) -> Marker? {
        let key = keys[i]
        let prevKey = i > 0 ? keys[i - 1] : nil
        let strict = i == 0 || tokens[i - 1].breakAfter || connectors.contains(prevKey ?? "") || introCues.contains(prevKey ?? "")
            || leadIns.contains(prevKey ?? "")
        let punctuated = tokens[i].breakAfter
        let nextKey = i + 1 < keys.count ? keys[i + 1] : nil

        // "bullet point", "next bullet", "new bullet"
        if key == "bullet" || ((key == "next" || key == "new") && nextKey == "bullet") {
            var len = key == "bullet" ? 1 : 2
            if i + len < keys.count, keys[i + len] == "point" || keys[i + len] == "points" { len += 1 }
            if len == 1, i + 1 < keys.count, !tokens[i].breakAfter, cardinalBlockersAfter.contains(keys[i + 1]) || keys[i + 1] == "proof" || keys[i + 1] == "train" { return nil }
            if let prevKey, CleanupWords.determiners.contains(prevKey) { return nil }
            return Marker(family: .bullet, value: 1, first: i, length: len, strict: true, punctuated: true)
        }
        // "number one"
        if key == "number", let nextKey, let v = cardinals[nextKey], !tokens[i].breakAfter {
            if let prevKey, CleanupWords.determiners.contains(prevKey) { return nil }
            if i + 2 < keys.count, !tokens[i + 1].breakAfter, cardinalBlockersAfter.contains(keys[i + 2]) { return nil }
            return Marker(family: .numbered, value: v, first: i, length: 2, strict: true, punctuated: tokens[i + 1].breakAfter)
        }
        if let v = ordinals[key] {
            if let prevKey, blockersBefore.contains(prevKey), !tokens[i - 1].breakAfter { return nil }
            if let nextKey, !punctuated, ordinalBlockersAfter.contains(nextKey) { return nil }
            if nextKey == nil { return nil }
            // "first" is also "at first", "first of all" — handled by the blockers above.
            return Marker(family: .ordinal, value: v, first: i, length: 1, strict: strict || key.hasSuffix("ly"), punctuated: punctuated)
        }
        if let v = cardinals[key] {
            if let prevKey, blockersBefore.contains(prevKey), !tokens[i - 1].breakAfter { return nil }
            if let nextKey, !punctuated, cardinalBlockersAfter.contains(nextKey) || CleanupWords.isNumberish(nextKey) { return nil }
            if nextKey == nil { return nil }
            // "1." written by the recogniser counts as punctuated.
            return Marker(family: .cardinal, value: v, first: i, length: 1, strict: strict, punctuated: punctuated)
        }
        return nil
    }

    private static func trimItem(_ item: String) -> String {
        var words = item.split(separator: " ").map(String.init)
        while let last = words.last {
            let k = CleanupWords.key(last)
            if connectors.contains(k) || k.isEmpty { words.removeLast() } else { break }
        }
        var out = words.joined(separator: " ")
        while let last = out.last, ".,;:".contains(last) { out.removeLast() }
        while let first = out.first, ",;:.-".contains(first) { out.removeFirst(); out = out.trimmingCharacters(in: .whitespaces) }
        return out
    }

    private static func capitalised(_ item: String) -> String {
        guard let first = item.first, first.isLowercase else { return item }
        let word = item.prefix(while: { !$0.isWhitespace })
        if SpokenFormatting.isAddress(word) { return item }
        if word.count > 1, word.dropFirst().first?.isUppercase == true { return item } // "iPhone"
        return first.uppercased() + item.dropFirst()
    }

    /// True when a line is a list item Bolo wrote.
    static func isListLine(_ line: some StringProtocol) -> Bool {
        if line.hasPrefix("- ") { return true }
        let digits = line.prefix(while: \.isNumber)
        return !digits.isEmpty && line.dropFirst(digits.count).hasPrefix(". ")
    }
}
