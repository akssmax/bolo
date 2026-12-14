import Foundation

/// Inverse text normalisation: spoken forms to written forms.
/// "four thirty pm" → "4:30 pm", "twenty five percent" → "25%", "two thousand rupees" → "₹2,000",
/// "fifteen lakh" → "15 lakh", "nine eight seven six five four three two one zero" → "98765 43210".
///
/// The rule set follows the shape of NVIDIA NeMo text-processing's English ITN grammars
/// (cardinal, ordinal, decimal, money, measure, time, date, telephone; Apache-2.0,
/// https://github.com/NVIDIA/NeMo-text-processing). No code was copied; the rules here are a
/// small hand-written Swift subset tuned for dictation, plus Indian lakh/crore and ₹.
///
/// Style choices:
/// - One to nine stay as words in prose ("two kids") unless they carry a unit, time, currency or
///   percent ("2 pm", "5%", "₹5"). Ten and up become digits. Ordinals from 10th up become digits.
/// - Lakh, crore, million and billion stay as words after the digits ("15 lakh", "2.5 million").
/// - Hinglish: Hindi number words ("do baje", "teen sau") are never touched; English number words
///   follow the English rules, so "four baje" → "4 baje". That keeps one rule for both languages:
///   only English number words become digits.
/// - Digits the recogniser already wrote are left alone unless a currency or percent word follows.
enum InverseNormalizer {
    static func normalize(_ s: String, variant: EnglishVariant = .us) -> String {
        let tokens = CleanupTokens.tokenize(s)
        guard !tokens.isEmpty else { return s }
        let keys = tokens.map { stripped($0.key) }
        let breaks = tokens.map(\.breakAfter)
        var edits: [(Range<String.Index>, String)] = []
        var i = 0
        var lastDigitsEnd = -10 // token index where the last number written as digits ended

        func span(_ a: Int, _ b: Int) -> Range<String.Index> { tokens[a].coreRange.lowerBound..<tokens[b - 1].coreRange.upperBound }
        func next(_ j: Int) -> String? { j < keys.count ? keys[j] : nil }
        func joined(_ a: Int, _ b: Int) -> Bool { b < keys.count && !breaks[b - 1] }

        while i < tokens.count {
            if let (len, text) = phone(keys, breaks, at: i, variant: variant) {
                edits.append((span(i, i + len), text)); i += len; lastDigitsEnd = i; continue
            }
            if let (len, text) = date(tokens, keys, breaks, at: i, variant: variant) {
                var start = i
                // "on the fifth of March" → "on 5 March" (UK, India)
                if variant != .us, text.first?.isNumber == true, i > 0, keys[i - 1] == "the", !breaks[i - 1] { start = i - 1 }
                edits.append((span(start, i + len), text)); i += len; lastDigitsEnd = i; continue
            }
            if let (len, text) = year(keys, breaks, at: i) {
                edits.append((span(i, i + len), text)); i += len; lastDigitsEnd = i; continue
            }
            guard let p = NumberWords.parse(keys, from: i, breaks: breaks) else { i += 1; continue }
            let end = i + p.length
            let after = joined(i, end) ? next(end) : nil

            // Time: "four pm", "four thirty pm", "at four thirty", "four o'clock", "four baje".
            if p.fraction == nil, !p.isOrdinal, (1...12).contains(p.integer), !p.hadScale,
               let (len, text) = time(tokens, keys, breaks, hour: p.integer, at: end, prev: i > 0 && !breaks[i - 1] ? keys[i - 1] : nil) {
                edits.append((span(i, end + len), text)); i = end + len; lastDigitsEnd = i; continue
            }
            // Percent.
            if let a = after, a == "percent" || a == "%" || (a == "per" && joined(end, end + 1) && next(end + 1) == "cent") {
                let len = a == "per" ? 2 : 1
                edits.append((span(i, end + len), number(p, variant) + "%")); i = end + len; lastDigitsEnd = i; continue
            }
            // Money.
            if let (len, text) = money(p, keys, breaks, at: end, variant: variant) {
                edits.append((span(i, end + len), text)); i = end + len; lastDigitsEnd = i; continue
            }
            if p.wasDigits { i = end; continue }

            let prev = i > 0 && !breaks[i - 1] ? keys[i - 1] : nil
            var text: String?
            if p.isOrdinal {
                if p.integer >= 10 { text = "\(p.integer)\(NumberWords.ordinalSuffix(p.integer))" }
            } else if p.keptScale != nil || p.fraction != nil || p.integer >= 10 {
                // A year said as "two thousand twenty six" gets no comma.
                let yearish = (1000...2099).contains(p.integer) && p.keptScale == nil && p.fraction == nil
                    && (prev.map(yearContext.contains) ?? false || i == 0 && after == nil)
                text = yearish ? String(p.integer) : number(p, variant)
            } else if wantsDigits(prev: prev, after: after) || (i - lastDigitsEnd <= 2 && i - lastDigitsEnd >= 1 && rangeJoiners.contains(keys[i - 1]))
                        || rangeFollows(keys, breaks, at: end) {
                text = number(p, variant)
            }
            if let text {
                edits.append((span(i, end), text)); lastDigitsEnd = end
            }
            i = end
        }
        return CleanupTokens.apply(edits, to: s)
    }

    // MARK: - Pieces

    static let yearContext: Set<String> = ["in", "since", "from", "by", "of", "until", "till", "year", "before", "after", "circa", "around", "during", "early", "late", "mid", "class"]
    static let rangeJoiners: Set<String> = ["to", "and", "or", "-", "through", "se"]
    /// Small numbers after these become digits: "page 5", "version 2", "iOS 18", "step 3".
    static let digitPrefixes: Set<String> = [
        "page", "pages", "version", "chapter", "section", "number", "no", "room", "gate", "platform", "level",
        "season", "episode", "ios", "macos", "iphone", "ipad", "windows", "python", "swift", "android",
        "figure", "table", "line", "row", "column", "item", "part", "phase", "sprint", "floor", "flat",
        "apartment", "unit", "block", "sector", "terminal", "seat", "bus", "route", "track", "grade", "class",
        "standard", "hdmi", "usb", "v", "pro", "max", "plus", "series", "gen", "generation", "rank", "score",
    ]
    /// Small numbers before these become digits: "5 km", "2 GB", "3x".
    static let digitUnits: Set<String> = [
        "km", "kms", "kg", "kgs", "g", "gb", "mb", "tb", "kb", "cm", "mm", "ml", "l", "mg", "x", "k", "ghz",
        "mhz", "hz", "mp", "fps", "kmph", "mph", "kwh", "w", "v", "inch", "inches", "°", "degrees",
    ]

    static func wantsDigits(prev: String?, after: String?) -> Bool {
        if let prev, digitPrefixes.contains(prev) { return true }
        if let after, digitUnits.contains(after) { return true }
        return false
    }

    /// "five to ten" → both digits, like "5 to 10".
    static func rangeFollows(_ keys: [String], _ breaks: [Bool], at j: Int) -> Bool {
        guard j < keys.count - 1, !breaks[j - 1], rangeJoiners.contains(keys[j]), !breaks[j],
              let q = NumberWords.parse(keys, from: j + 1, breaks: breaks) else { return false }
        return q.integer >= 10 || q.fraction != nil || q.keptScale != nil
    }

    static func number(_ p: NumberWords.Parsed, _ variant: EnglishVariant, groupFourDigits: Bool = false) -> String {
        if let scale = p.keptScale {
            let word = scale.hasPrefix("lac") ? "lakh" : (scale.hasSuffix("s") ? String(scale.dropLast()) : scale)
            return "\(p.plain) \(word)"
        }
        let whole = p.integer >= 1000 && (groupFourDigits || !(p.integer < 10000 && !p.hadScale && p.fraction == nil))
            ? NumberWords.grouped(p.integer, indian: variant.usesIndianGrouping) : String(p.integer)
        return p.fraction.map { "\(whole).\($0)" } ?? whole
    }

    private static func stripped(_ key: String) -> String {
        // "4pm," arrives here as "4pm"; keep inner dots ("p.m", "3.5").
        key.trimmingCharacters(in: CharacterSet(charactersIn: "\u{E000}"))
    }

    // MARK: Time

    static let meridiem: [String: String] = ["am": "am", "pm": "pm", "a.m": "a.m.", "p.m": "p.m.", "a.m.": "a.m.", "p.m.": "p.m."]
    static let timePrepositions: Set<String> = ["at", "by", "till", "until", "from", "around", "before", "after", "since", "between", "and", "to", "@"]

    /// Reads what follows an hour: minutes and/or am/pm, o'clock, baje. Returns tokens used and the text.
    static func time(_ tokens: [CleanupToken], _ keys: [String], _ breaks: [Bool], hour: Int, at j: Int, prev: String?) -> (Int, String)? {
        var k = j
        var minutes: Int?
        func open(_ x: Int) -> Bool { x < keys.count && (x == 0 || !breaks[x - 1]) }
        // Minutes: "thirty", "forty five", "oh five", "15".
        if open(k) {
            if keys[k] == "oh" || keys[k] == "o", open(k + 1), let d = NumberWords.digit(keys[k + 1]), d > 0 {
                minutes = d; k += 2
            } else if let m = NumberWords.parse(keys, from: k, breaks: breaks), !m.isOrdinal, m.fraction == nil,
                      !m.hadScale, (10...59).contains(m.integer), !m.wasDigits || keys[k].count == 2 {
                minutes = m.integer; k += m.length
            }
        }
        var suffix: String?
        if open(k) {
            let key = keys[k]
            if let m = meridiem[key] {
                // "p.m." keeps its dots; its last dot stays outside the replaced span.
                suffix = m.contains(".") ? tokens[k].core.lowercased() : m
                k += 1
            } else if (key == "a" || key == "p"), open(k + 1), keys[k + 1] == "m" {
                suffix = key + "m"; k += 2
            } else if key == "o'clock" || key == "oclock" {
                suffix = "o'clock"; k += 1
            } else if key == "baje" || key == "bajey" || key == "bje" {
                suffix = tokens[k].core.lowercased(); k += 1
            } else if key == "noon" || key == "midnight", hour == 12 {
                suffix = key; k += 1
            }
        }
        let hh = String(hour)
        let mm = minutes.map { String(format: "%02d", $0) }
        switch (mm, suffix) {
        case let (m?, s?) where s != "o'clock": return (k - j, "\(hh):\(m) \(s)")
        case let (nil, s?): return (k - j, "\(hh) \(s)")
        case let (m?, nil):
            // "at four thirty" → "at 4:30"; "four thirty" alone is too ambiguous.
            guard let prev, timePrepositions.contains(prev) else { return nil }
            return (k - j, "\(hh):\(m)")
        default: return nil
        }
    }

    // MARK: Money

    static func money(_ p: NumberWords.Parsed, _ keys: [String], _ breaks: [Bool], at j: Int, variant: EnglishVariant) -> (Int, String)? {
        guard !p.isOrdinal, j < keys.count, !breaks[j - 1] else { return nil }
        let word = keys[j]
        let symbol: String
        var subunit = "cents"
        switch word {
        case "rupees", "rupee", "rs", "rs.", "inr", "rupaye", "rupay", "rupiya": symbol = "₹"; subunit = "paise"
        case "dollars", "dollar", "usd": symbol = "$"
        case "euros", "euro": symbol = "€"
        case "pounds", "pound", "quid":
            // "five pounds of flour" is a weight; in the US, pounds are weight by default.
            if word != "quid" && (variant == .us || (j + 1 < keys.count && keys[j + 1] == "of")) { return nil }
            symbol = "£"; subunit = "pence"
        case "cents", "paise", "pence", "p":
            guard p.keptScale == nil, p.fraction == nil, word != "p" else { return nil }
            guard p.integer >= 10 || p.wasDigits else { return nil }
            return (1, "\(p.integer) \(word)")
        default: return nil
        }
        var len = 1
        var text = symbol + number(p, variant, groupFourDigits: true)
        // "five dollars fifty", "five dollars and fifty cents"
        if p.fraction == nil, p.keptScale == nil {
            var k = j + 1
            if k < keys.count, !breaks[k - 1], keys[k] == "and" { k += 1 }
            if k < keys.count, !breaks[k - 1], let c = NumberWords.parse(keys, from: k, breaks: breaks),
               !c.isOrdinal, c.fraction == nil, (1...99).contains(c.integer), !c.hadScale {
                let after = k + c.length
                let hasSub = after < keys.count && !breaks[after - 1] && [subunit, "cents", "paise", "pence", "p"].contains(keys[after])
                if hasSub || keys[k - 1] != "and" {
                    text += String(format: ".%02d", c.integer)
                    len = after - j + (hasSub ? 1 : 0)
                }
            }
        }
        return (len, text)
    }

    // MARK: Year

    /// "twenty twenty six" → "2026", "nineteen ninety nine" → "1999", "nineteen oh five" → "1905".
    static func year(_ keys: [String], _ breaks: [Bool], at i: Int) -> (Int, String)? {
        guard i + 1 < keys.count, !breaks[i], let head = NumberWords.teens[keys[i]] ?? NumberWords.tens[keys[i]],
              (15...20).contains(head) else { return nil }
        var k = i + 1
        var tail: Int
        if keys[k] == "oh" || keys[k] == "o" {
            guard k + 1 < keys.count, !breaks[k], let d = NumberWords.digit(keys[k + 1]), d > 0 else { return nil }
            tail = d; k += 2
        } else if let t = NumberWords.teens[keys[k]] {
            tail = t; k += 1
        } else if let parts = Optional(keys[k].split(separator: "-").map(String.init)), let t = NumberWords.tens[parts[0]] {
            tail = t
            if parts.count == 2, let u = NumberWords.units[parts[1]], u > 0 { tail += u }
            else if parts.count == 1, !breaks[k], k + 1 < keys.count, let u = NumberWords.units[keys[k + 1]], u > 0 { tail += u; k += 1 }
            k += 1
        } else {
            return nil
        }
        // "nineteen twenty people" is two numbers only with a comma; a following scale word means it isn't a year.
        if k < keys.count, !breaks[k - 1], NumberWords.scales[keys[k]] != nil || keys[k] == "hundred" || keys[k] == "percent" { return nil }
        return (k - i, String(head * 100 + tail))
    }

    // MARK: Date

    static func month(_ token: CleanupToken, _ key: String) -> String? {
        guard CleanupWords.months[key] != nil else { return nil }
        // "may" the verb: only the capitalised month counts.
        if key == "may", token.core != "May" { return nil }
        return key.prefix(1).uppercased() + key.dropFirst()
    }

    static func date(_ tokens: [CleanupToken], _ keys: [String], _ breaks: [Bool], at i: Int, variant: EnglishVariant) -> (Int, String)? {
        // "March fifth (twenty twenty six)"
        if let m = month(tokens[i], keys[i]), !breaks[i], i + 1 < keys.count,
           let d = NumberWords.parse(keys, from: i + 1, breaks: breaks), (1...31).contains(d.integer), d.fraction == nil,
           !d.hadScale, !d.wasDigits {
            var k = i + 1 + d.length
            var text = "\(m) \(d.integer)"
            if let (len, y) = yearAfter(keys, breaks, at: k) { text += ", \(y)"; k += len }
            return (k - i, text)
        }
        // "fifth of March", "twenty first of June"
        if let d = NumberWords.parse(keys, from: i, breaks: breaks), d.isOrdinal, (1...31).contains(d.integer) {
            let of = i + d.length
            guard of + 1 < keys.count, !breaks[of - 1], keys[of] == "of", !breaks[of], let m = month(tokens[of + 1], keys[of + 1]) else { return nil }
            var k = of + 2
            let n = d.integer
            var text: String
            switch variant {
            case .us: text = "\(n)\(NumberWords.ordinalSuffix(n)) of \(m)"
            case .uk: text = "\(n) \(m)"
            case .india: text = "\(n)\(NumberWords.ordinalSuffix(n)) \(m)"
            }
            if let (len, y) = yearAfter(keys, breaks, at: k) { text += variant == .us ? ", \(y)" : " \(y)"; k += len }
            return (k - i, text)
        }
        return nil
    }

    private static func yearAfter(_ keys: [String], _ breaks: [Bool], at k: Int) -> (Int, String)? {
        guard k < keys.count, k > 0, !breaks[k - 1] else { return nil }
        if let y = year(keys, breaks, at: k) { return y }
        if keys[k].count == 4, let n = Int(keys[k]), (1000...2999).contains(n) { return (1, keys[k]) }
        if let p = NumberWords.parse(keys, from: k, breaks: breaks), (1000...2999).contains(p.integer), p.fraction == nil, !p.isOrdinal {
            return (p.length, String(p.integer))
        }
        return nil
    }

    // MARK: Phone

    /// Seven or more digits spoken one by one: "nine eight double seven …", "plus nine one …".
    static func phone(_ keys: [String], _ breaks: [Bool], at i: Int, variant: EnglishVariant) -> (Int, String)? {
        var k = i
        var plus = false
        if keys[k] == "plus" { plus = true; k += 1 }
        guard k < keys.count, keys[k] != "oh", keys[k] != "o", NumberWords.digit(keys[k]) != nil || keys[k] == "double" || keys[k] == "triple" else { return nil }
        if plus, i < keys.count, breaks[i] { return nil }
        var digits = ""
        var groups: [String] = [] // digit tokens of 2–5 digits, as recognisers often write
        while k < keys.count {
            let key = keys[k]
            if key == "double" || key == "triple", k + 1 < keys.count, !breaks[k], let d = NumberWords.digit(keys[k + 1]) {
                digits += String(repeating: String(d), count: key == "double" ? 2 : 3); k += 2
            } else if let d = NumberWords.digit(key), key != "o" || !digits.isEmpty {
                digits += String(d); k += 1
            } else if key.count >= 2, key.count <= 5, key.allSatisfy(\.isNumber), !digits.isEmpty || plus {
                digits += key; groups.append(key); k += 1
            } else {
                break
            }
            if breaks[k - 1] { break }
        }
        guard digits.count >= 7 + (plus ? 2 : 0) || (plus && digits.count >= 9), groups.count < k - i - (plus ? 1 : 0) else { return nil }
        var body = digits
        var prefix = ""
        if plus {
            // Country codes: 1, 44, 91 and other two-digit codes.
            let cc = digits.hasPrefix("1") ? 1 : 2
            prefix = "+" + digits.prefix(cc) + " "
            body = String(digits.dropFirst(cc))
        }
        if body.count == 10 {
            switch variant {
            case .india: body = body.prefix(5) + " " + body.suffix(5)
            case .us: body = "\(body.prefix(3))-\(body.dropFirst(3).prefix(3))-\(body.suffix(4))"
            case .uk: body = body.prefix(4) + " " + body.suffix(6)
            }
        }
        return (k - i, prefix + body)
    }
}
