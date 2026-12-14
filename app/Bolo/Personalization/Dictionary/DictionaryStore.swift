import Foundation
import Observation

/// The personal dictionary: names and words Bolo should always get right.
///
/// Saved as JSON at ~/Library/Application Support/Bolo/Dictionary.json, written atomically on
/// every change. Nothing is sent anywhere.
@MainActor
@Observable
final class DictionaryStore {
    static let shared = DictionaryStore(fileURL: DictionaryStore.defaultURL)

    /// ~/Library/Application Support/Bolo/Dictionary.json
    nonisolated static var defaultURL: URL {
        URL.applicationSupportDirectory
            .appending(path: "Bolo", directoryHint: .isDirectory)
            .appending(path: "Dictionary.json")
    }

    /// Learned entries kept at most; the least used, oldest ones go first.
    nonisolated static let maxLearned = 300
    /// Longest phrase accepted, in characters.
    nonisolated static let maxPhraseLength = 60

    enum Filter: String, CaseIterable, Identifiable, Sendable {
        case all, added, learned
        var id: String { rawValue }
        var label: String {
            switch self {
            case .all: "All"
            case .added: "Added by you"
            case .learned: "Learned"
            }
        }
    }

    /// What's on disk.
    struct FileFormat: Codable {
        var version = 1
        var learnFromCorrections = true
        /// Starter packs switched on, by id (`DictionaryPack.id`).
        var enabledPacks: [String] = []
        var entries: [DictionaryEntry] = []

        init(learnFromCorrections: Bool, enabledPacks: [String] = [], entries: [DictionaryEntry]) {
            self.learnFromCorrections = learnFromCorrections
            self.enabledPacks = enabledPacks
            self.entries = entries
        }

        // Lenient: a hand-edited file with only "entries" still loads.
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
            learnFromCorrections = try c.decodeIfPresent(Bool.self, forKey: .learnFromCorrections) ?? true
            enabledPacks = try c.decodeIfPresent([String].self, forKey: .enabledPacks) ?? []
            entries = try c.decodeIfPresent([DictionaryEntry].self, forKey: .entries) ?? []
        }
    }

    let fileURL: URL
    private(set) var entries: [DictionaryEntry] = []
    /// The "Learn from my corrections" switch.
    var learnFromCorrections = true {
        didSet { if oldValue != learnFromCorrections, !loading { persist() } }
    }
    /// Starter packs that can be switched on (the app's bundled ones; tests pass their own).
    @ObservationIgnored let availablePacks: [DictionaryPack]
    /// Ids of the packs switched on. Off by default.
    private(set) var enabledPacks: Set<String> = []
    /// Called after a pack is switched on or off, so the speech engines get the new words.
    @ObservationIgnored var onPacksChanged: (() -> Void)?
    @ObservationIgnored private var loading = false
    /// The last load or save error, for Settings to show.
    private(set) var lastError: String?

    init(fileURL: URL, packs: [DictionaryPack] = DictionaryPack.bundled) {
        self.fileURL = fileURL
        self.availablePacks = packs
        load()
    }

    // MARK: - Loading and saving

    func load() {
        loading = true
        defer { loading = false }
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            entries = []
            enabledPacks = []
            return
        }
        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let file = try decoder.decode(FileFormat.self, from: data)
            entries = file.entries.filter { !$0.phrase.isEmpty }
            learnFromCorrections = file.learnFromCorrections
            enabledPacks = Set(file.enabledPacks)
            lastError = nil
        } catch {
            // Keep the unreadable file for the user rather than overwriting it on the next save.
            let backup = fileURL.deletingPathExtension().appendingPathExtension("unreadable.json")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.copyItem(at: fileURL, to: backup)
            entries = []
            lastError = "Couldn't read your dictionary; a copy was kept as \(backup.lastPathComponent)."
        }
    }

    func save() throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(FileFormat(learnFromCorrections: learnFromCorrections,
                                                    enabledPacks: enabledPacks.sorted(), entries: entries))
        try data.write(to: fileURL, options: [.atomic])
    }

    private func persist() {
        do {
            try save()
            lastError = nil
        } catch {
            lastError = "Couldn't save your dictionary: \(error.localizedDescription)"
        }
    }

    // MARK: - Editing

    enum EditError: LocalizedError, Equatable {
        case empty, tooLong, duplicate(String)
        var errorDescription: String? {
            switch self {
            case .empty: "Type a word or name."
            case .tooLong: "That's too long for one entry."
            case .duplicate(let p): "“\(p)” is already in your dictionary."
            }
        }
    }

    /// Adds a word. If the phrase is already there (any casing), its "sounds like" list is
    /// merged instead and the existing entry is returned. An added entry with the same phrase as
    /// a learned one takes it over as "Added by you".
    @discardableResult
    func add(phrase: String, soundsLike: [String] = [], source: DictionaryEntry.Source = .added) throws -> DictionaryEntry {
        let candidate = DictionaryEntry(phrase: phrase, soundsLike: soundsLike, source: source)
        guard !candidate.key.isEmpty else { throw EditError.empty }
        guard candidate.phrase.count <= Self.maxPhraseLength else { throw EditError.tooLong }

        if let i = entries.firstIndex(where: { $0.key == candidate.key }) {
            var existing = entries[i]
            existing.soundsLike = DictionaryEntry.tidyList(existing.soundsLike + candidate.soundsLike, excluding: existing.phrase)
            if source == .added {
                existing.source = .added
                existing.phrase = candidate.phrase   // the user's casing wins
            }
            entries[i] = existing
            // A "sounds like" that belonged to another entry now points here only.
            removeSoundsLike(candidate.soundsLike, exceptEntry: existing.id)
            persist()
            return existing
        }
        removeSoundsLike(candidate.soundsLike, exceptEntry: candidate.id)
        entries.insert(candidate, at: 0)
        if source == .learned { capLearned() }
        persist()
        return candidate
    }

    /// Replaces an entry (matched by id) after editing in Settings.
    func update(_ entry: DictionaryEntry) throws {
        guard let i = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        let tidy = DictionaryEntry(id: entry.id, phrase: entry.phrase, soundsLike: entry.soundsLike,
                                   source: entry.source, createdAt: entry.createdAt, useCount: entry.useCount)
        guard !tidy.key.isEmpty else { throw EditError.empty }
        guard tidy.phrase.count <= Self.maxPhraseLength else { throw EditError.tooLong }
        if entries.contains(where: { $0.id != entry.id && $0.key == tidy.key }) { throw EditError.duplicate(tidy.phrase) }
        entries[i] = tidy
        persist()
    }

    /// Deletes entries and returns them with their positions, for undo.
    @discardableResult
    func delete(ids: Set<UUID>) -> [(index: Int, entry: DictionaryEntry)] {
        let removed = entries.enumerated().filter { ids.contains($0.element.id) }.map { (index: $0.offset, entry: $0.element) }
        guard !removed.isEmpty else { return [] }
        entries.removeAll { ids.contains($0.id) }
        persist()
        return removed
    }

    /// Puts deleted entries back where they were (undo).
    func restore(_ removed: [(index: Int, entry: DictionaryEntry)]) {
        for item in removed.sorted(by: { $0.index < $1.index }) where !entries.contains(where: { $0.id == item.entry.id || $0.key == item.entry.key }) {
            entries.insert(item.entry, at: min(item.index, entries.count))
        }
        persist()
    }

    func removeAll(source: DictionaryEntry.Source? = nil) {
        entries.removeAll { source == nil || $0.source == source }
        persist()
    }

    // MARK: - Reading

    /// Entries matching `query` (phrase or "sounds like", case-insensitive) and `filter`.
    func search(_ query: String, filter: Filter = .all) -> [DictionaryEntry] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return entries.filter { entry in
            switch filter {
            case .all: break
            case .added: guard entry.source == .added else { return false }
            case .learned: guard entry.source == .learned else { return false }
            }
            guard !q.isEmpty else { return true }
            return entry.phrase.lowercased().contains(q) || entry.soundsLike.contains { $0.lowercased().contains(q) }
        }
    }

    func entry(id: UUID) -> DictionaryEntry? { entries.first { $0.id == id } }

    // MARK: - Starter packs

    func isPackEnabled(_ id: String) -> Bool { enabledPacks.contains(id) }

    func setPack(_ id: String, enabled: Bool) {
        guard enabled != enabledPacks.contains(id) else { return }
        if enabled { enabledPacks.insert(id) } else { enabledPacks.remove(id) }
        persist()
        onPacksChanged?()
    }

    /// Words from the packs that are switched on, minus any the user has in their own dictionary.
    var packEntries: [DictionaryEntry] {
        let own = Set(entries.map(\.key))
        var seen = own
        return availablePacks.filter { enabledPacks.contains($0.id) }
            .flatMap(\.dictionaryEntries)
            .filter { seen.insert($0.key).inserted }
    }

    /// The user's words, then the switched-on packs' words. User entries win: they come first,
    /// and `DictionaryApplier` ranks `.pack` entries last.
    var activeEntries: [DictionaryEntry] { entries + packEntries }

    // MARK: - Using

    /// Applies the dictionary to dictated text and counts which entries were used. Fuzzy fixes
    /// skip real words, checked with macOS's spell checker (`SystemLexicon`).
    ///
    /// - Parameter hinglish: Starter-pack words then change text only on exact matches (their
    ///   spelling or "sounds like"), never fuzzily: Roman-script Hindi is full of words no word
    ///   list knows, and a near-miss to a product name would be wrong more often than right.
    func apply(to text: String, hinglish: Bool = false) -> String {
        // DictionaryApplier caches the compiled dictionary until the entries change.
        let lexicon = SystemLexicon.shared
        var options = DictionaryApplier.Options.default
        options.fuzzyPackEntries = !hinglish
        let (fixed, replacements) = DictionaryApplier.applyDetailed(text, entries: activeEntries, options: options,
                                                                    isKnownWord: { lexicon.isKnownWord($0) })
        if !replacements.isEmpty { recordUse(Set(replacements.map(\.entryID))) }
        return fixed
    }

    func recordUse(_ ids: Set<UUID>) {
        var changed = false
        for i in entries.indices where ids.contains(entries[i].id) {
            entries[i].useCount += 1
            changed = true
        }
        if changed { persist() }
    }

    /// Words to hand to a speech engine before it listens: phrases only (that's what the engines
    /// bias towards), most useful first, capped to what the engine handles well.
    ///
    /// - Apple SpeechAnalyzer: given as `AnalysisContext.contextualStrings`; only
    ///   `DictationTranscriber` uses them (see `SpeechAnalyzerVocabulary`). Up to 100.
    /// - Parakeet (FluidAudio): CTC vocabulary terms of 3+ letters (FluidAudio drops shorter
    ///   ones); at most 100, because above that FluidAudio raises its similarity floor.
    func vocabularyHints(for engine: SpeechEngine) -> [String] {
        Self.vocabularyHints(for: engine, entries: entries, packEntries: packEntries)
    }

    /// The user's own words come first; starter-pack words fill what's left of the 100, in file order.
    nonisolated static func vocabularyHints(for engine: SpeechEngine, entries: [DictionaryEntry],
                                            packEntries: [DictionaryEntry] = []) -> [String] {
        let ranked = entries.sorted { a, b in
            if a.source != b.source { return a.source == .added }
            if a.useCount != b.useCount { return a.useCount > b.useCount }
            return a.createdAt > b.createdAt
        } + packEntries
        var seen = Set<String>()
        var out: [String] = []
        for e in ranked {
            let letters = e.phrase.filter(\.isLetter).count
            switch engine {
            case .apple: guard letters >= 2 else { continue }
            case .parakeet: guard letters >= 3 else { continue }
            }
            guard seen.insert(e.key).inserted else { continue }
            out.append(e.phrase)
            if out.count == 100 { break }
        }
        return out
    }

    // MARK: - Plain-text import and export

    /// One entry per line: `Kubernetes = cooper netties, kubernets`, or just `Zerodha`.
    /// Lines starting with `#` are comments.
    func exportPlainText() -> String {
        var lines = ["# Bolo dictionary. One word per line: Word = sounds like, another sounds like"]
        for e in entries.sorted(by: { $0.phrase.localizedCaseInsensitiveCompare($1.phrase) == .orderedAscending }) {
            let phrase = e.phrase.replacingOccurrences(of: "=", with: " ")
            lines.append(e.soundsLike.isEmpty ? phrase : "\(phrase) = \(e.soundsLike.map { $0.replacingOccurrences(of: ",", with: " ") }.joined(separator: ", "))")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Adds every line of a plain-text list (see `exportPlainText`) as "Added by you".
    /// Returns how many lines were added or merged.
    @discardableResult
    func importPlainText(_ text: String) -> Int {
        var count = 0
        for parsed in Self.parsePlainText(text) {
            if (try? add(phrase: parsed.phrase, soundsLike: parsed.soundsLike, source: .added)) != nil { count += 1 }
        }
        return count
    }

    nonisolated static func parsePlainText(_ text: String) -> [(phrase: String, soundsLike: [String])] {
        text.split(whereSeparator: \.isNewline).compactMap { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#") else { return nil }
            let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard let phrase = parts.first, !phrase.isEmpty else { return nil }
            let sounds = parts.count > 1 ? parts[1].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } : []
            return (phrase, sounds.filter { !$0.isEmpty })
        }
    }

    // MARK: - Helpers

    private func removeSoundsLike(_ list: [String], exceptEntry id: UUID) {
        let keys = Set(list.map(DictionaryEntry.matchKey))
        guard !keys.isEmpty else { return }
        for i in entries.indices where entries[i].id != id {
            entries[i].soundsLike.removeAll { keys.contains(DictionaryEntry.matchKey($0)) }
        }
    }

    private func capLearned() {
        // `entries` is newest first, so a higher index means older.
        let learned = entries.enumerated().filter { $0.element.source == .learned }
        guard learned.count > Self.maxLearned else { return }
        let drop = learned
            .sorted { a, b in
                if a.element.useCount != b.element.useCount { return a.element.useCount < b.element.useCount }
                if a.element.createdAt != b.element.createdAt { return a.element.createdAt < b.element.createdAt }
                return a.offset > b.offset
            }
            .prefix(learned.count - Self.maxLearned)
            .map(\.element.id)
        let ids = Set(drop)
        entries.removeAll { ids.contains($0.id) }
    }
}
