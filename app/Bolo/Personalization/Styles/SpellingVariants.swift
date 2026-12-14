import Foundation

/// US ⇄ UK spelling, word by word, from a vendored subset of VarCon (see `SpellingVariants+VarCon.swift`).
///
/// Only whole words change, keeping their case ("Colour", "COLOUR"). Words glued to code
/// ("color_picker", "myColor", "color.swift", "--color") and Hinglish words are left alone. Call it on
/// text whose URLs, paths and code are already shielded (`ProtectedText`), as `StyleRules` does.
enum SpellingVariants {
    /// American → British (-ise) spelling.
    static let usToUK: [String: String] = {
        var map: [String: String] = [:]
        for line in varconPairs.split(separator: "\n") {
            let parts = line.split(separator: " ")
            guard parts.count == 2 else { continue }
            map[String(parts[0])] = String(parts[1])
        }
        return map
    }()

    /// British → American. Where two American spellings share a British one, the first listed wins.
    static let ukToUS: [String: String] = {
        var map: [String: String] = [:]
        for (us, uk) in usToUK.sorted(by: { $0.key < $1.key }) where map[uk] == nil {
            map[uk] = us
        }
        return map
    }()

    /// Words that are Hinglish (Hindi in Roman script). Never changed, even if a list says so.
    static let hinglishWords: Set<String> = [
        "hai", "hain", "ka", "ki", "ke", "nahi", "nahin", "kya", "mein", "aur", "toh", "kar", "karo", "karna",
        "baje", "kal", "ho", "raha", "rahi", "rahe", "yaar", "acha", "accha", "achha", "haan", "bhi", "ko", "tha",
        "thi", "hum", "tum", "aap", "mujhe", "kaise", "kyun", "kyunki", "abhi", "bas", "chalo", "matlab",
        "yaani", "wala", "wali", "kuch", "sab", "bahut", "bohot", "theek", "thik", "ek", "teen", "par",
        "lekin", "phir", "jab", "agar", "koi", "kaun", "kab", "kahan", "yeh", "woh", "unka", "uska", "mera",
        "meri", "tera", "apna", "hoga", "hogi", "gaya", "gayi", "dena", "lena", "chahiye", "sakte", "sakta",
        "ji", "na", "bhai", "didi", "beta", "jaldi", "kaam", "ghar", "paani", "khana", "chai", "dost", "pyaar",
    ]

    /// Converts spellings to `variant`. Indian English uses British spelling.
    static func convert(_ text: String, to variant: EnglishVariant) -> String {
        let map = variant.usesBritishSpelling ? usToUK : ukToUS
        let regex = try! NSRegularExpression(pattern: #"[A-Za-z]+(?:['’]s)?"#)
        let ns = text as NSString
        var out = ""
        var last = 0
        for m in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let token = ns.substring(with: m.range)
            last = m.range.location + m.range.length
            guard isStandalone(ns, m.range) else { out += token; continue }
            out += replace(token, map)
        }
        out += ns.substring(from: last)
        return out
    }

    /// The replacement for one word, with its case and possessive kept.
    static func replace(_ token: String, _ map: [String: String]) -> String {
        var word = token
        var suffix = ""
        if word.hasSuffix("'s") || word.hasSuffix("’s") {
            suffix = String(word.suffix(2))
            word = String(word.dropLast(2))
        }
        let lower = word.lowercased()
        guard !hinglishWords.contains(lower), let target = map[lower] else { return token }
        let cased: String
        if word == lower {
            cased = target
        } else if word == word.uppercased() {
            // Short all-caps words are usually acronyms.
            guard word.count > 3 else { return token }
            cased = target.uppercased()
        } else if word.first?.isUppercase == true, word.dropFirst() == word.dropFirst().lowercased() {
            cased = target.prefix(1).uppercased() + target.dropFirst()
        } else {
            return token // mixed case: a name or an identifier
        }
        return cased + suffix
    }

    /// A word on its own, not part of an identifier, file name, flag or handle.
    private static func isStandalone(_ s: NSString, _ r: NSRange) -> Bool {
        let before: unichar? = r.location > 0 ? s.character(at: r.location - 1) : nil
        let afterIndex = r.location + r.length
        let after: unichar? = afterIndex < s.length ? s.character(at: afterIndex) : nil
        func isAny(_ c: unichar?, _ set: String) -> Bool {
            guard let c, let scalar = UnicodeScalar(c) else { return false }
            return set.unicodeScalars.contains(scalar) || CharacterSet.decimalDigits.contains(scalar)
        }
        if isAny(before, "_./\\@#$`-:=<{[") && !(before == 0x2D && r.location >= 2 && isLetter(s.character(at: r.location - 2))) {
            return false
        }
        if isAny(after, "_@`(=>}]") { return false }
        // "color.swift", "colour.json": a dot followed by a letter is a file name, not a full stop.
        if after == 0x2E, afterIndex + 1 < s.length, isLetter(s.character(at: afterIndex + 1)) { return false }
        return true
    }

    private static func isLetter(_ c: unichar) -> Bool {
        guard let scalar = UnicodeScalar(c) else { return false }
        return CharacterSet.letters.contains(scalar)
    }
}
