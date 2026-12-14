import Foundation

/// Parses spoken English number words ("twenty-five", "one hundred and five", "fifteen lakh",
/// "two point five million", "5 thousand", "twenty first") into values.
///
/// Written by hand rather than with `NumberFormatter(.spellOut)`: that parser is strict about
/// hyphens and "and", knows nothing of lakh and crore, can't stop at the end of a number inside a
/// sentence, and is far slower per call than a dictionary walk.
enum NumberWords {
    static let units: [String: Int] = [
        "zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9,
    ]
    static let teens: [String: Int] = [
        "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16,
        "seventeen": 17, "eighteen": 18, "nineteen": 19,
    ]
    static let tens: [String: Int] = [
        "twenty": 20, "thirty": 30, "forty": 40, "fourty": 40, "fifty": 50, "sixty": 60, "seventy": 70,
        "eighty": 80, "ninety": 90,
    ]
    static let scales: [String: Int] = [
        "thousand": 1_000, "lakh": 100_000, "lakhs": 100_000, "lac": 100_000, "lacs": 100_000,
        "million": 1_000_000, "crore": 10_000_000, "crores": 10_000_000, "billion": 1_000_000_000,
    ]
    /// Scale words that read better kept as words after the digits: "15 lakh", "2.5 million".
    static let keptScales: Set<String> = ["lakh", "lakhs", "lac", "lacs", "crore", "crores", "million", "billion"]

    static let ordinals: [String: Int] = [
        "first": 1, "second": 2, "third": 3, "fourth": 4, "fifth": 5, "sixth": 6, "seventh": 7, "eighth": 8,
        "ninth": 9, "tenth": 10, "eleventh": 11, "twelfth": 12, "thirteenth": 13, "fourteenth": 14,
        "fifteenth": 15, "sixteenth": 16, "seventeenth": 17, "eighteenth": 18, "nineteenth": 19,
        "twentieth": 20, "thirtieth": 30, "fortieth": 40, "fiftieth": 50, "sixtieth": 60, "seventieth": 70,
        "eightieth": 80, "ninetieth": 90, "hundredth": 100, "thousandth": 1000,
    ]

    /// One spoken digit, for phone numbers, decimals and times ("oh five").
    static func digit(_ w: String) -> Int? {
        if let u = units[w] { return u }
        if w == "oh" || w == "o" { return 0 }
        if w.count == 1, let d = Int(w) { return d }
        return nil
    }

    static func isNumberWord(_ w: String) -> Bool {
        let parts = w.split(separator: "-").map(String.init)
        guard !parts.isEmpty else { return false }
        return parts.allSatisfy { units[$0] != nil || teens[$0] != nil || tens[$0] != nil || $0 == "hundred" || scales[$0] != nil || ordinals[$0] != nil }
    }

    struct Parsed: Equatable {
        /// The whole number; for a kept scale ("15 lakh") the number before the scale word.
        var integer: Int
        /// Digits after the decimal point, as spoken.
        var fraction: String?
        /// Tokens used.
        var length: Int
        var isOrdinal = false
        /// "lakh", "crore", "million", "billion" when the phrase ends with one and reads better kept.
        var keptScale: String?
        /// The phrase was a single digit token like "40" — nothing was spelled out.
        var wasDigits = false
        /// Used a scale word ("thousand") or "hundred".
        var hadScale = false

        var plain: String {
            fraction.map { "\(integer).\($0)" } ?? String(integer)
        }
    }

    private enum Kind { case none, digits, unit, teen, tens, hundred, scale }

    /// Parses the longest number starting at `start`. `keys` are lower-cased tokens without punctuation;
    /// `breaks[i]` is true when punctuation after token i ends the phrase.
    static func parse(_ keys: [String], from start: Int, breaks: [Bool]) -> Parsed? {
        var total = 0, current = 0
        var kind = Kind.none
        var lastScale = Int.max
        var used = 0
        var ordinal = false
        var hadScale = false
        var keptScale: String?
        var digitsText: String?
        var multiplier = 0
        var decimalDigits: Bool { digitsText?.contains(".") ?? false }
        var i = start

        tokenLoop: while i < keys.count {
            let token = keys[i]
            let parts = token.split(separator: "-").map(String.init)
            guard !parts.isEmpty else { break }
            // Work on copies so a half-parsed hyphenated token can be dropped whole.
            var t = total, c = current, k = kind, ls = lastScale, ord = false, hs = hadScale, ks: String? = nil
            for (pi, p) in parts.enumerated() {
                if ord { break tokenLoop } // nothing follows an ordinal
                if let n = Int(p), k == .none, !p.isEmpty, p.allSatisfy(\.isNumber) {
                    c = n; k = .digits; digitsText = p
                } else if k == .none, p.contains("."), let _ = Double(p), p.first!.isNumber {
                    // "2.5" before "lakh"/"million".
                    digitsText = p; k = .digits; c = 0
                } else if let u = units[p] {
                    guard k == .none || (k == .tens && c % 10 == 0) || k == .hundred || k == .scale else { break tokenLoop }
                    c += u; k = .unit
                } else if let v = teens[p] {
                    guard k == .none || k == .hundred || k == .scale else { break tokenLoop }
                    c += v; k = .teen
                } else if let v = tens[p] {
                    guard k == .none || k == .hundred || k == .scale else { break tokenLoop }
                    c += v; k = .tens
                } else if p == "hundred" {
                    guard [.unit, .teen, .tens].contains(k) || (k == .digits && digitsText.map { !$0.contains(".") } == true), c > 0, c < 100 else { break tokenLoop }
                    c *= 100; k = .hundred; hs = true
                } else if let s = scales[p] {
                    guard [.unit, .teen, .tens, .hundred, .digits].contains(k), s < ls else { break tokenLoop }
                    if k == .digits, let d = digitsText, d.contains(".") {
                        // "2.5 lakh" stays as is; "2.5 thousand" becomes 2500.
                        if keptScales.contains(p) { ks = p }
                        else if let v = Double(d), (v * Double(s)).rounded() == v * Double(s) { t += Int(v * Double(s)); c = 0; digitsText = nil }
                        else { break tokenLoop }
                    } else {
                        guard c > 0, keptScale == nil else { break tokenLoop }
                        if keptScales.contains(p), t == 0 { ks = p; multiplier = c } else { ks = nil }
                        t += c * s
                        c = 0
                    }
                    ls = s; k = .scale; hs = true
                } else if let v = ordinals[p] {
                    if v < 10 { guard k == .none || (k == .tens && c % 10 == 0) || k == .hundred || k == .scale else { break tokenLoop } }
                    else if v < 20 { guard k == .none || k == .hundred || k == .scale else { break tokenLoop } }
                    else if v < 100 { guard k == .none || k == .hundred || k == .scale else { break tokenLoop } }
                    else if v == 100 { guard [.unit, .teen, .tens].contains(k), c > 0, c < 100 else { break tokenLoop }; c *= 100; ord = true; k = .hundred; continue }
                    else { guard [.unit, .teen, .tens, .hundred].contains(k), c > 0 else { break tokenLoop }; t += c * 1000; c = 0; ord = true; k = .scale; continue }
                    c += v; ord = true; k = .unit
                } else if p == "and", pi == 0, parts.count == 1, k == .hundred || k == .scale,
                          i + 1 < keys.count, let next = keys[i + 1].split(separator: "-").first.map(String.init),
                          units[next] != nil || teens[next] != nil || tens[next] != nil || (ordinals[next] ?? 100) < 100 {
                    // "one hundred and five"
                } else {
                    break tokenLoop
                }
            }
            if keptScale != nil, decimalDigits { break } // "2.5 lakh 20" — stop after the kept scale
            total = t; current = c; kind = k; lastScale = ls; ordinal = ord; hadScale = hs
            if let ks { keptScale = ks } else if k != .scale || digitsText == nil { keptScale = nil }
            used += 1
            i += 1
            if ordinal || breaks[i - 1] { break }
        }
        // A trailing "and" isn't part of the number.
        while used > 0, keys[start + used - 1] == "and" { used -= 1 }
        guard used > 0, kind != .none else { return nil }

        if kind == .digits {
            guard let d = digitsText, !d.contains(".") || keptScale != nil else { return nil }
        }
        if keptScale != nil, kind != .scale { keptScale = nil }
        var result = Parsed(integer: keptScale != nil && !decimalDigits ? multiplier : total + current, fraction: nil, length: used, isOrdinal: ordinal,
                            keptScale: keptScale, wasDigits: kind == .digits && used == 1, hadScale: hadScale)
        if let d = digitsText, d.contains("."), let dot = d.firstIndex(of: ".") {
            result.integer = Int(d[..<dot]) ?? 0
            result.fraction = String(d[d.index(after: dot)...])
        }

        // "three point one four", "two point five lakh"
        let end = start + used
        if !ordinal, keptScale == nil, !breaks[end - 1], end + 1 < keys.count, keys[end] == "point" {
            var j = end + 1
            var digits = ""
            while j < keys.count, let d = digit(keys[j]) ?? (keys[j].allSatisfy(\.isNumber) ? Int(keys[j]) : nil) {
                digits += String(d)
                j += 1
                if breaks[j - 1] { break }
            }
            if !digits.isEmpty {
                result.fraction = digits
                result.length = j - start
                if j < keys.count, !breaks[j - 1], keptScales.contains(keys[j]) {
                    result.keptScale = keys[j]
                    result.length += 1
                } else if j < keys.count, !breaks[j - 1], let s = scales[keys[j]], let v = Double(result.plain),
                          (v * Double(s)).rounded() == v * Double(s) {
                    result.integer = Int(v * Double(s)); result.fraction = nil; result.length += 1; result.hadScale = true
                }
            }
        }
        return result
    }

    // MARK: - Formatting

    /// 1500000 → "1,500,000" (Western) or "15,00,000" (Indian).
    static func grouped(_ n: Int, indian: Bool) -> String {
        let digits = String(abs(n))
        guard digits.count > 3 else { return (n < 0 ? "-" : "") + digits }
        var groups: [String] = []
        var rest = Substring(digits)
        groups.append(String(rest.suffix(3)))
        rest = rest.dropLast(3)
        let size = indian ? 2 : 3
        while !rest.isEmpty {
            groups.insert(String(rest.suffix(size)), at: 0)
            rest = rest.dropLast(size)
        }
        return (n < 0 ? "-" : "") + groups.joined(separator: ",")
    }

    static func ordinalSuffix(_ n: Int) -> String {
        let tens = n % 100
        if (11...13).contains(tens) { return "th" }
        switch n % 10 {
        case 1: return "st"
        case 2: return "nd"
        case 3: return "rd"
        default: return "th"
        }
    }
}
