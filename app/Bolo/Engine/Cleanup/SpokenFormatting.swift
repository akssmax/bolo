import Foundation

/// Spoken punctuation and formatting commands ("comma", "question mark", "new paragraph",
/// "open quote", "all caps", "no space") and spoken addresses ("john dot doe at gmail dot com",
/// "bolo dot app slash download", "report dot pdf").
enum SpokenFormatting {
    /// Glues two pieces together with no space. Removed (with the spaces around it) at the end of cleanup.
    static let join = "\u{E000}"
    /// A space that later passes must keep (before ":)"). Turned into " " at the end of cleanup.
    static let hardSpace = "\u{E001}"

    // MARK: - Addresses

    static let tlds = "com|org|net|in|co|io|app|dev|ai|me|us|uk|edu|gov|info|xyz|tech|so|gg|ly|tv|fm|sh|site|online|store|biz|ca|au|de|fr|jp|sg|ae|nz|ie|eu|cloud|page|link|blog|shop|club|live|news"
    static let extensions = "pdf|docx|doc|txt|md|swift|py|js|ts|tsx|jsx|json|png|jpg|jpeg|gif|heic|csv|xlsx|xls|pptx|ppt|zip|html|htm|css|yaml|yml|key|pages|numbers|mov|mp4|mp3|m4a|wav|rb|go|rs|java|kt|cpp|sql|log|plist|xcconfig|toml|env|svg|webp"
    private static let label = #"[a-z0-9]+"#
    private static let sep = #"\s+(?:dot|underscore|dash|hyphen)\s+"#

    private static let hostPattern = #"(?:\b(?:https?|http\s+s)\s+colon\s+(?:forward\s+)?slash\s+(?:forward\s+)?slash\s+)?(?:\bw\s*w\s*w\s+dot\s+)?\b\#(label)(?:\s+(?:dot|dash|hyphen)\s+\#(label))*\s+dot\s+(?:\#(tlds))\b"#
    private static let pathPattern = #"(?:\s+(?:forward\s+)?slash\s+\#(label)(?:\#(sep)\#(label))*)*"#

    static let emailRegex = try! NSRegularExpression(
        pattern: #"\b\#(label)(?:\#(sep)\#(label))*\s+(?:at the rate(?: of)?|at)\s+\#(label)(?:\s+(?:dot|dash|hyphen)\s+\#(label))*\s+dot\s+(?:\#(tlds))\b"#,
        options: [.caseInsensitive])
    static let urlRegex = try! NSRegularExpression(pattern: hostPattern + pathPattern, options: [.caseInsensitive])
    static let fileRegex = try! NSRegularExpression(
        pattern: #"\b[A-Za-z0-9]+(?:\s+(?:underscore|dash|hyphen)\s+[A-Za-z0-9]+)*\s+dot\s+(?:\#(extensions))\b"#,
        options: [.caseInsensitive])

    /// Joins spoken email addresses, web addresses and file names.
    static func addresses(_ s: String) -> String {
        var s = s
        s = rewrite(s, emailRegex) { m in
            // "the docs are at docs dot bolo dot app" is a web address after "are", not are@docs….
            let local = m.lowercased().components(separatedBy: " at ").first ?? ""
            if !local.contains(" "), notEmailNames.contains(local) { return nil }
            return spokenAddress(m).lowercased()
        }
        s = rewrite(s, urlRegex) { m in
            let joined = spokenAddress(m)
            // Lower-case the host, keep the path's case.
            if let slash = joined.range(of: "/", range: (joined.range(of: "://")?.upperBound ?? joined.startIndex)..<joined.endIndex) {
                return joined[..<slash.lowerBound].lowercased() + joined[slash.lowerBound...]
            }
            return joined.lowercased()
        }
        s = rewrite(s, fileRegex) { m in
            let joined = spokenAddress(m)
            guard let dot = joined.lastIndex(of: ".") else { return joined }
            return joined[..<dot] + joined[dot...].lowercased()
        }
        // Recognisers sometimes write "bolo.app / download" or "john @ gmail.com".
        s = TextCleaner.replace(s, #"\b([a-z0-9-]+\.(?:\#(tlds)))[ \t]+/[ \t]+(?=\w)"#, with: "$1/")
        s = TextCleaner.replace(s, #"\b([a-z0-9._-]+)[ \t]+@[ \t]*([a-z0-9-]+\.[a-z])"#, with: "$1@$2")
        return s
    }

    private static func spokenAddress(_ m: String) -> String {
        var t = " " + m + " "
        let swaps: [(String, String)] = [
            (#"\s+colon\s+(?:forward\s+)?slash\s+(?:forward\s+)?slash\s+"#, "://"),
            (#"\bhttp\s+s(?=://)"#, "https"),
            (#"\bw\s*w\s*w\b"#, "www"),
            (#"\s+at the rate(?: of)?\s+"#, "@"),
            (#"\s+at\s+"#, "@"),
            (#"\s+dot\s+"#, "."),
            (#"\s+underscore\s+"#, "_"),
            (#"\s+(?:dash|hyphen)\s+"#, "-"),
            (#"\s+(?:forward\s+)?slash\s+"#, "/"),
        ]
        for (pattern, with) in swaps { t = TextCleaner.replace(t, pattern, with: with) }
        return t.trimmingCharacters(in: .whitespaces)
    }

    /// Words before "at" that are never the name part of an email address.
    static let notEmailNames: Set<String> = [
        "are", "is", "was", "were", "be", "been", "me", "us", "you", "them", "him", "her", "it", "here", "there", "look",
        "looking", "find", "reach", "available", "out", "back", "up", "now", "which", "that", "this", "and", "or", "but",
        "home", "work", "live", "lives", "living", "hosted", "located", "stay", "meet", "arrive", "arrived", "stuck", "even",
        "only", "also", "docs", "site", "app", "page", "online", "posted", "published", "uploaded", "deployed",
    ]

    private static func rewrite(_ s: String, _ regex: NSRegularExpression, _ transform: (String) -> String?) -> String {
        let matches = regex.matches(in: s, range: NSRange(s.startIndex..., in: s))
        guard !matches.isEmpty else { return s }
        var edits: [(Range<String.Index>, String)] = []
        for m in matches {
            guard let r = Range(m.range, in: s), let replacement = transform(String(s[r])) else { continue }
            edits.append((r, replacement))
        }
        return CleanupTokens.apply(edits, to: s)
    }

    /// True for "john@gmail.com", "bolo.app/download", "https://…", "notes.md".
    static func isAddress(_ word: some StringProtocol) -> Bool {
        if word.contains("@") || word.contains("://") { return true }
        let w = word.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?)\"'"))
        guard let dot = w.lastIndex(of: "."), dot != w.startIndex else { return false }
        let ext = w[w.index(after: dot)...].prefix(while: { $0 != "/" })
        return ext.count >= 2 && ext.allSatisfy(\.isLetter) && (tldSet.contains(String(ext)) || extensionSet.contains(String(ext)))
    }
    private static let tldSet = Set(tlds.split(separator: "|").map(String.init))
    private static let extensionSet = Set(extensions.split(separator: "|").map(String.init))

    // MARK: - Spoken punctuation

    enum Mark {
        /// Sentence punctuation; replaces any punctuation the recogniser already put there.
        case terminal(String)
        /// Sticks to the word before: close quote, close bracket.
        case close(String)
        /// Sticks to the word after: open quote, open bracket.
        case open(String)
        /// Sticks to both: hyphen, em dash.
        case glue(String)
        /// Spaces on both sides: dash, smileys.
        case spaced(String)
        case lineBreak(String)
        case allCaps
        case noSpace
    }

    struct Command {
        var phrases: [String]
        var mark: Mark
        /// The previous word that makes this a literal use: "the period", "a comma".
        var literalAfter: Set<String> = []
        /// The next word that makes this a literal use: "period of", "colon cancer".
        var literalBefore: Set<String> = []
    }

    static let det = CleanupWords.determiners
    static let commands: [Command] = [
        Command(phrases: ["full stop", "full-stop", "period"], mark: .terminal("."),
                literalAfter: det.union(["trial", "grace", "notice", "waiting", "cooling", "cooling-off", "time", "billing",
                                         "reporting", "probation", "probationary", "holiday", "study", "transition", "lock-in",
                                         "introductory", "free", "sample", "long", "short", "given", "specific", "rest", "menstrual",
                                         "week", "month", "year", "day", "hour", "school", "class", "lunch", "first", "second", "third",
                                         "last", "next", "final", "extended", "initial", "payback", "honeymoon", "settling", "notice",
                                         "came", "come", "to", "stop", "my"]),
                literalBefore: ["of", "for", "in", "during", "between", "when", "where", "ends", "ended", "starts", "started",
                                "begins", "began", "is", "was", "will", "piece", "pieces", "drama", "dramas", "pain", "cramps",
                                "tracker", "which", "that", "has", "had", "lasts", "lasted"]),
        Command(phrases: ["comma"], mark: .terminal(","),
                literalAfter: det.union(["oxford", "serial", "inverted", "decimal", "upside-down", "the"]),
                literalBefore: ["splice", "splices", "separated", "delimited", "between", "after", "before", "is", "was", "key", "here"]),
        Command(phrases: ["question mark"], mark: .terminal("?"),
                literalAfter: det.union(["big", "huge", "giant", "real", "serious", "massive"]),
                literalBefore: ["over", "on", "about", "hangs", "hanging", "remains", "is", "was", "emoji", "key"]),
        Command(phrases: ["exclamation mark", "exclamation point"], mark: .terminal("!"),
                literalAfter: det, literalBefore: ["is", "was", "key", "emoji"]),
        Command(phrases: ["semicolon", "semi colon", "semi-colon"], mark: .terminal(";"),
                literalAfter: det, literalBefore: ["is", "was", "key"]),
        Command(phrases: ["colon"], mark: .terminal(":"),
                literalAfter: det.union(["sigmoid", "ascending", "descending", "transverse", "spastic", "irritable", "double", "semi"]),
                literalBefore: ["cancer", "cleanse", "cleansing", "polyps", "health", "is", "was", "surgery", "screening",
                                "separated", "key", "slash"]),
        Command(phrases: ["em dash", "m dash", "long dash"], mark: .glue("—"), literalAfter: det),
        Command(phrases: ["dash"], mark: .spaced("–"),
                literalAfter: det.union(["to", "mad", "quick", "hundred", "100", "metre", "meter", "yard", "made", "make", "last-minute"]),
                literalBefore: ["cam", "cams", "board", "of", "to", "off", "out", "through", "home", "across", "away", "in", "back"]),
        Command(phrases: ["hyphen"], mark: .glue("-"), literalAfter: det, literalBefore: ["is", "was"]),
        Command(phrases: ["open quote", "begin quote", "start quote", "open quotes"], mark: .open("\""), literalAfter: det),
        Command(phrases: ["close quote", "end quote", "close quotes", "end quotes", "unquote"], mark: .close("\""), literalAfter: det),
        Command(phrases: ["open bracket", "open brackets", "open parenthesis", "open paren", "left bracket", "open round bracket"],
                mark: .open("("), literalAfter: det),
        Command(phrases: ["close bracket", "close brackets", "close parenthesis", "close paren", "right bracket", "close round bracket"],
                mark: .close(")"), literalAfter: det),
        Command(phrases: ["open square bracket"], mark: .open("["), literalAfter: det),
        Command(phrases: ["close square bracket"], mark: .close("]"), literalAfter: det),
        Command(phrases: ["new paragraph", "next paragraph"], mark: .lineBreak("\n\n"), literalAfter: det.union(["whole"])),
        Command(phrases: ["new line", "next line", "newline"], mark: .lineBreak("\n"),
                literalAfter: det.union(["whole", "our", "brand"]),
                literalBefore: ["of", "item", "items", "product", "products", "manager", "managers", "at", "for", "is", "was", "in", "on", "up"]),
        Command(phrases: ["all caps"], mark: .allCaps,
                literalAfter: ["in", "all", "using", "use", "uses", "type", "typed", "typing", "write", "written", "wrote", "the", "with", "an"],
                literalBefore: ["is", "was", "and", "or", "for", "please", "because", "so", "text", "letters"]),
        Command(phrases: ["no space"], mark: .noSpace,
                literalAfter: det.union(["is", "there's", "there", "have", "had", "has", "with", "got", "enough", "of", "left", "and", "find", "found", "need", "needs", "no", "was", "zero"]),
                literalBefore: ["left", "in", "on", "for", "to", "at", "available", "between", "here", "there", "anymore", "inside", "and", "or", "please", "whatsoever", "at", "so"]),
        Command(phrases: ["smiley face", "smiley"], mark: .spaced(":)"), literalAfter: det.union(["little", "draw", "drew", "yellow"])),
        Command(phrases: ["sad face"], mark: .spaced(":("), literalAfter: det.union(["little", "draw", "drew", "a"])),
        Command(phrases: ["winky face"], mark: .spaced(";)"), literalAfter: det),
        Command(phrases: ["dot dot dot", "ellipsis"], mark: .terminal("…"), literalAfter: det),
    ]

    private static let lookup: [String: Command] = {
        var map: [String: Command] = [:]
        for c in commands { for p in c.phrases { map[p] = c } }
        return map
    }()

    static let commandRegex: NSRegularExpression = {
        let phrases = lookup.keys.sorted { $0.count > $1.count }
            .map { NSRegularExpression.escapedPattern(for: $0).replacingOccurrences(of: " ", with: #"[ \t]+"#) }
        return try! NSRegularExpression(pattern: #"(?<![\w'’-])(?:\#(phrases.joined(separator: "|")))(?![\w'’-])[,.;:!?]*"#,
                                        options: [.caseInsensitive])
    }()

    /// Replaces spoken punctuation with marks. Returns whether any command was used, so the caller
    /// can leave automatic punctuation alone.
    static func punctuation(_ s: String) -> (text: String, usedCommands: Bool) {
        let matches = commandRegex.matches(in: s, range: NSRange(s.startIndex..., in: s))
        guard !matches.isEmpty else { return (s, false) }
        var edits: [(Range<String.Index>, String)] = []
        var used = false
        var consumedUntil = s.startIndex

        for m in matches {
            guard let r = Range(m.range, in: s), r.lowerBound >= consumedUntil else { continue }
            let phrase = s[r].lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ",.;:!?"))
                .split(whereSeparator: { $0 == " " || $0 == "\t" }).joined(separator: " ")
            guard let command = lookup[phrase] else { continue }
            let prev = previousWord(in: s, before: r.lowerBound)
            let next = nextWord(in: s, after: r.upperBound)
            let prevKey = prev.map { CleanupWords.key(s[$0]) }
            let nextKey = next.map { CleanupWords.key(s[$0]) }
            if let prevKey, command.literalAfter.contains(prevKey) { continue }
            if let nextKey, command.literalBefore.contains(nextKey) { continue }

            switch command.mark {
            case .terminal(let mark):
                // A mark needs a word to follow ("Period." alone at the start is a word).
                guard let prev else { continue }
                // Replace whatever punctuation the recogniser put between the word and the command.
                edits.append((prev.upperBound..<r.upperBound, mark + " "))
            case .close(let mark):
                guard let prev else { continue }
                edits.append((prev.upperBound..<r.upperBound, mark + " "))
            case .open(let mark):
                guard next != nil else { continue }
                edits.append((r, mark + join))
            case .glue(let mark):
                guard prev != nil, next != nil else { continue }
                edits.append((r, join + mark + join))
            case .spaced(let mark):
                edits.append((r, hardSpace + mark + " "))
            case .lineBreak(let mark):
                // Swallow the spaces around the break.
                var lo = r.lowerBound
                while lo > s.startIndex, s[s.index(before: lo)] == " " || s[s.index(before: lo)] == "\t" { lo = s.index(before: lo) }
                var hi = r.upperBound
                while hi < s.endIndex, s[hi] == " " || s[hi] == "\t" { hi = s.index(after: hi) }
                edits.append((lo..<hi, mark))
                consumedUntil = hi
                used = true
                continue
            case .allCaps:
                guard let next else { continue }
                edits.append((r.lowerBound..<next.upperBound, s[next].uppercased()))
                consumedUntil = next.upperBound
                used = true
                continue
            case .noSpace:
                guard prev != nil, next != nil else { continue }
                edits.append((r, join))
            }
            consumedUntil = r.upperBound
            used = true
        }
        return (CleanupTokens.apply(edits, to: s), used)
    }

    /// Removes the glue marker and the spaces around it.
    static func removeJoins(_ s: String) -> String {
        guard s.contains(join) else { return s }
        return TextCleaner.replace(s, #"[ \t]*\#(join)+[ \t]*"#, with: "")
    }

    /// Turns kept spaces into plain ones; runs last.
    static func restoreHardSpaces(_ s: String) -> String {
        guard s.contains(hardSpace) else { return s }
        return TextCleaner.replace(s, #"[ \t]*\#(hardSpace)[ \t]*"#, with: " ")
    }

    private static func previousWord(in s: String, before i: String.Index) -> Range<String.Index>? {
        var end = i
        while end > s.startIndex {
            let c = s[s.index(before: end)]
            if c == "\n" { return nil }
            if c.isLetter || c.isNumber { break }
            end = s.index(before: end)
        }
        guard end > s.startIndex else { return nil }
        var start = end
        while start > s.startIndex {
            let c = s[s.index(before: start)]
            guard c.isLetter || c.isNumber || c == "'" || c == "’" || c == "-" || c == "%" else { break }
            start = s.index(before: start)
        }
        return start..<end
    }

    private static func nextWord(in s: String, after i: String.Index) -> Range<String.Index>? {
        var start = i
        while start < s.endIndex, !(s[start].isLetter || s[start].isNumber) {
            if s[start] == "\n" { return nil }
            start = s.index(after: start)
        }
        guard start < s.endIndex else { return nil }
        var end = start
        while end < s.endIndex, s[end].isLetter || s[end].isNumber || s[end] == "'" || s[end] == "’" || s[end] == "-" {
            end = s.index(after: end)
        }
        return start..<end
    }
}
