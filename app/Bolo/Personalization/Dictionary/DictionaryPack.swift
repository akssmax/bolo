import CryptoKit
import Foundation

/// A read-only starter set of dictionary words that ships with Bolo, e.g. "AI and dev".
///
/// Each pack is one JSON file in `Personalization/Dictionary/Packs/` (bundled as a resource).
/// To add a pack, drop in another file with `"format": "bolo-dictionary-pack"`; no code changes.
/// Packs are switched on in Settings › Dictionary and never copied into the user's own
/// dictionary, so switching one off removes its words cleanly. The user's words win over a pack's.
struct DictionaryPack: Decodable, Identifiable, Sendable {
    struct Item: Decodable, Sendable, Hashable {
        var group: String?
        var phrase: String
        var soundsLike: [String]?
        var phraseOnly: Bool?
    }

    static let format = "bolo-dictionary-pack"

    var format: String
    var version: Int
    var id: String
    var name: String
    var summary: String
    var entries: [Item]

    /// The pack's words as dictionary entries (source `.pack`), with ids that stay the same
    /// between launches so the applier's cache and use counts line up.
    var dictionaryEntries: [DictionaryEntry] {
        entries.map { item in
            DictionaryEntry(id: Self.stableID(pack: id, phrase: item.phrase), phrase: item.phrase,
                            soundsLike: item.soundsLike ?? [], source: .pack,
                            createdAt: Date(timeIntervalSinceReferenceDate: 0),
                            phraseOnly: item.phraseOnly ?? false)
        }
    }

    /// Words by group, in file order ("Phrases", "Products", "Terms"), for "See words".
    var groups: [(name: String, items: [Item])] {
        var order: [String] = []
        var byGroup: [String: [Item]] = [:]
        for item in entries {
            let g = item.group ?? "Words"
            if byGroup[g] == nil { order.append(g) }
            byGroup[g, default: []].append(item)
        }
        return order.map { ($0, byGroup[$0]!) }
    }

    static func stableID(pack: String, phrase: String) -> UUID {
        let digest = Array(SHA256.hash(data: Data("\(pack)\u{0}\(phrase)".utf8)))
        var b = Array(digest.prefix(16))
        b[6] = (b[6] & 0x0F) | 0x50   // version 5-style (name-based)
        b[8] = (b[8] & 0x3F) | 0x80
        return UUID(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7],
                           b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]))
    }

    /// Parses one pack file. Nil if it isn't a Bolo pack.
    static func load(from data: Data) -> DictionaryPack? {
        guard let pack = try? JSONDecoder().decode(DictionaryPack.self, from: data),
              pack.format == format, !pack.id.isEmpty else { return nil }
        return pack
    }

    /// Every pack in the app bundle, sorted by name.
    static let bundled: [DictionaryPack] = {
        let urls = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        var seen = Set<String>()
        return urls.compactMap { url in (try? Data(contentsOf: url)).flatMap(load(from:)) }
            .filter { seen.insert($0.id).inserted }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }()

    static func bundled(id: String) -> DictionaryPack? { bundled.first { $0.id == id } }
}
