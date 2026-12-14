import Foundation

/// One word or name in the personal dictionary, e.g. "Kubernetes", "Zerodha", "lakh", "Akshay".
/// Stored as JSON in ~/Library/Application Support/Bolo/Dictionary.json. Never leaves the Mac.
struct DictionaryEntry: Codable, Identifiable, Hashable, Sendable {
    enum Source: String, Codable, Sendable, CaseIterable {
        /// Typed in Settings › Dictionary, imported, or taught in History.
        case added
        /// Learned from a correction the user made after Bolo pasted text.
        case learned
        /// From a bundled starter pack (`DictionaryPack`). Never saved in the user's file.
        case pack
    }

    var id: UUID
    /// The correct spelling, with the casing Bolo should type.
    var phrase: String
    /// What the speech engine tends to write instead, e.g. "cooper netties". Optional.
    var soundsLike: [String]
    var source: Source
    var createdAt: Date
    /// How many times the applier has used this entry.
    var useCount: Int
    /// Only its `soundsLike` phrases change text: the phrase on its own is an everyday word too
    /// ("Cursor", "Tailwind"), so "cursor" alone is never changed. Set by packs; not saved.
    var phraseOnly = false

    enum CodingKeys: String, CodingKey {
        case id, phrase, soundsLike, source, createdAt, useCount
    }

    init(id: UUID = UUID(), phrase: String, soundsLike: [String] = [], source: Source = .added,
         createdAt: Date = .now, useCount: Int = 0, phraseOnly: Bool = false) {
        self.id = id
        self.phrase = DictionaryEntry.tidy(phrase)
        self.soundsLike = DictionaryEntry.tidyList(soundsLike, excluding: self.phrase)
        self.source = source
        self.createdAt = DictionaryEntry.wholeSeconds(createdAt)
        self.useCount = useCount
        self.phraseOnly = phraseOnly
    }

    // Older or hand-edited files may miss fields; fill them in rather than failing the whole load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        phrase = DictionaryEntry.tidy(try c.decode(String.self, forKey: .phrase))
        soundsLike = DictionaryEntry.tidyList(try c.decodeIfPresent([String].self, forKey: .soundsLike) ?? [], excluding: phrase)
        source = try c.decodeIfPresent(Source.self, forKey: .source) ?? .added
        createdAt = DictionaryEntry.wholeSeconds(try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? .now)
        useCount = try c.decodeIfPresent(Int.self, forKey: .useCount) ?? 0
    }

    /// Lowercased, punctuation-free form used for matching ("Swift UI" → "swift ui").
    var key: String { DictionaryEntry.matchKey(phrase) }

    // MARK: - Normalising

    /// The file stores ISO 8601 dates to the second, so keep them that way in memory too.
    static func wholeSeconds(_ date: Date) -> Date {
        Date(timeIntervalSinceReferenceDate: date.timeIntervalSinceReferenceDate.rounded(.down))
    }

    /// Trims and collapses whitespace.
    static func tidy(_ s: String) -> String {
        s.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// Tidies, drops empties, duplicates and the phrase itself (case-insensitive).
    static func tidyList(_ list: [String], excluding phrase: String) -> [String] {
        var seen: Set<String> = [matchKey(phrase)]
        var out: [String] = []
        for item in list {
            let t = tidy(item)
            let k = matchKey(t)
            guard !k.isEmpty, seen.insert(k).inserted else { continue }
            out.append(t)
        }
        return out
    }

    /// "Cooper-Netties!" → "cooper netties". Letters and digits only, words separated by one space.
    static func matchKey(_ s: String) -> String {
        var out = ""
        var pendingSpace = false
        for ch in s.lowercased() {
            if ch.isLetter || ch.isNumber {
                if pendingSpace, !out.isEmpty { out.append(" ") }
                pendingSpace = false
                out.append(ch)
            } else if ch == "'" || ch == "’" {
                continue
            } else {
                pendingSpace = true
            }
        }
        return out
    }
}
