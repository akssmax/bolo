import Foundation

/// How much Bolo changes what you said. Mirrors Wispr Flow's levels.
enum CleanupLevel: String, CaseIterable, Identifiable, Codable, Sendable {
    /// Paste the transcript as heard.
    case none
    /// Remove fillers, false starts and slips; fix punctuation, capitals and grammar. The default.
    case light
    /// Light, plus tighter wording: drops hedges and repetition, may shorten sentences.
    case medium

    var id: String { rawValue }

    var label: String {
        switch self {
        case .none: "None"
        case .light: "Light"
        case .medium: "Medium"
        }
    }
}

/// Which English the text is written in. Drives digit grouping (1,500,000 vs 15,00,000),
/// date order, phone grouping and the spelling the AI pass keeps.
enum EnglishVariant: String, CaseIterable, Codable, Sendable {
    case us
    case uk
    case india

    /// From a locale or accent identifier such as "en-IN", "en_GB" or "en-US".
    init(identifier: String) {
        let id = identifier.replacingOccurrences(of: "_", with: "-").uppercased()
        if id.hasSuffix("-IN") { self = .india }
        else if id.hasSuffix("-GB") || id.hasSuffix("-IE") || id.hasSuffix("-AU") || id.hasSuffix("-NZ") { self = .uk }
        else { self = .us }
    }

    /// Name used in prompts.
    var promptName: String {
        switch self {
        case .us: "American English"
        case .uk: "British English"
        case .india: "Indian English"
        }
    }

    var usesIndianGrouping: Bool { self == .india }
}

/// Which language the dictation is in, as far as cleanup cares.
enum CleanupLanguage: String, Codable, Sendable {
    case english
    /// Hindi written in Roman script, mixed with English.
    case hinglish
}

/// Shared word lists and small token helpers for the cleanup passes.
enum CleanupWords {
    static let determiners: Set<String> = [
        "a", "an", "the", "this", "that", "these", "those", "my", "your", "his", "her", "its", "our", "their",
        "each", "every", "any", "some", "no", "same", "whole", "entire", "another",
    ]

    static let pronouns: Set<String> = [
        "i", "i'm", "i'll", "i've", "i'd", "you", "he", "she", "it", "we", "they", "me", "him", "us", "them",
        "it's", "we're", "they're", "you're", "that's", "there's", "let's",
    ]

    static let weekdays: Set<String> = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]

    static let months: [String: Int] = [
        "january": 1, "february": 2, "march": 3, "april": 4, "may": 5, "june": 6, "july": 7, "august": 8,
        "september": 9, "october": 10, "november": 11, "december": 12,
    ]

    /// Words that name a day or part of one, in English and Hinglish.
    static let dayWords: Set<String> = weekdays.union([
        "today", "tomorrow", "tonight", "yesterday", "weekend", "morning", "afternoon", "evening", "noon", "midnight",
        "kal", "aaj", "parso", "subah", "shaam", "raat", "dopahar",
    ]).union(months.keys)

    /// Words that may follow a number as its unit in a corrected span ("3 pm", "4 baje", "50 rupees").
    static let numberSuffixes: Set<String> = [
        "am", "pm", "a.m.", "p.m.", "a.m", "p.m", "o'clock", "baje", "bajey", "percent", "%", "rupees", "rupee", "rs",
        "dollars", "dollar", "bucks", "pounds", "euros", "lakh", "lakhs", "crore", "crores", "thousand",
        "hundred", "million", "billion", "k", "minutes", "minute", "mins", "hours", "hour", "hrs", "days", "day",
        "weeks", "week", "months", "month", "years", "year", "people", "pax", "tickets", "seats", "units",
        "kg", "km", "gb", "mb", "times", "th", "st", "nd", "rd", "ghante", "minute", "din", "log",
    ]

    /// Hindi number words in Roman script. Kept as words (see InverseNormalizer), but they count as numbers
    /// when deciding whether "3 baje nahi 4 baje" is a correction.
    static let hindiNumbers: Set<String> = [
        "ek", "do", "teen", "chaar", "char", "paanch", "panch", "chhe", "che", "saat", "aath", "nau", "das",
        "gyarah", "barah", "baarah", "dedh", "dhai", "sava", "saade",
    ]

    /// The bare word: lower-cased, with punctuation trimmed from both ends.
    static func key(_ token: some StringProtocol) -> String {
        token.lowercased().trimmingCharacters(in: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "'’%$₹£€")).inverted)
            .replacingOccurrences(of: "’", with: "'")
    }

    static func isNumberish(_ word: String) -> Bool {
        let k = key(word)
        guard !k.isEmpty else { return false }
        if k.first!.isNumber || "$₹£€".contains(k.first!) { return k.contains(where: \.isNumber) }
        return NumberWords.isNumberWord(k)
    }
}
