import Foundation
import Observation

/// The user's snippets, saved as JSON in `~/Library/Application Support/Bolo/snippets.json`.
/// Every change is written straight away (atomically). Nothing leaves the Mac.
@MainActor
@Observable
final class SnippetStore {
    nonisolated static let maxImport = 1000

    /// Sorted as the user added them; the Settings list shows them in this order.
    private(set) var snippets: [Snippet] = []
    /// Set when the file on disk couldn't be read; the broken file is kept next to it.
    private(set) var loadError: String?

    @ObservationIgnored let fileURL: URL

    nonisolated static var defaultURL: URL {
        URL.applicationSupportDirectory
            .appending(path: "Bolo", directoryHint: .isDirectory)
            .appending(path: "snippets.json")
    }

    init(fileURL: URL = SnippetStore.defaultURL) {
        self.fileURL = fileURL
        load()
    }

    // MARK: - Reading

    func snippet(id: Snippet.ID) -> Snippet? {
        snippets.first { $0.id == id }
    }

    /// Snippets that may expand in this app.
    func snippets(for bundleID: String?) -> [Snippet] {
        snippets.filter { $0.applies(to: bundleID) }
    }

    // MARK: - Changes

    @discardableResult
    func add(cue: String, text: String, apps: [String]? = nil) throws -> Snippet {
        let snippet = Snippet(cue: cue.trimmingCharacters(in: .whitespacesAndNewlines), text: text, apps: Self.tidy(apps))
        try validate(snippet)
        snippets.append(snippet)
        save()
        return snippet
    }

    /// Replaces the snippet with the same ID.
    func update(_ snippet: Snippet) throws {
        guard let i = snippets.firstIndex(where: { $0.id == snippet.id }) else { return }
        var s = snippet
        s.cue = s.cue.trimmingCharacters(in: .whitespacesAndNewlines)
        s.apps = Self.tidy(s.apps)
        try validate(s)
        snippets[i] = s
        save()
    }

    func delete(id: Snippet.ID) {
        snippets.removeAll { $0.id == id }
        save()
    }

    func deleteAll() {
        snippets = []
        save()
    }

    /// Counts a use. Call after a snippet was typed.
    func recordUse(id: Snippet.ID, at date: Date = .now) {
        guard let i = snippets.firstIndex(where: { $0.id == id }) else { return }
        snippets[i].useCount += 1
        snippets[i].lastUsed = date
        save()
    }

    /// Throws if the snippet is empty, too long, or its cue clashes with another snippet's.
    func validate(_ snippet: Snippet) throws {
        let cue = snippet.cue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !SnippetMatcher.key(cue).isEmpty else { throw SnippetError.emptyCue }
        guard cue.count <= Snippet.maxCueLength else { throw SnippetError.cueTooLong }
        guard !snippet.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw SnippetError.emptyText }
        guard snippet.text.count <= Snippet.maxTextLength else { throw SnippetError.textTooLong }
        let key = SnippetMatcher.key(cue)
        if let other = snippets.first(where: { $0.id != snippet.id && SnippetMatcher.key($0.cue) == key && Self.overlaps($0, snippet) }) {
            throw SnippetError.duplicateCue(other.cue)
        }
    }

    // MARK: - Import and export

    struct ImportResult: Equatable {
        var added = 0
        /// Cues that were skipped: duplicates, empty, or too long.
        var skipped: [String] = []
    }

    /// Imports JSON (Bolo's export, an array of `{cue, text}`, or `{"snippets": [...]}`) or CSV with
    /// `cue,text[,apps]` columns. Up to 1,000 items; invalid or duplicate ones are skipped.
    @discardableResult
    func importData(_ data: Data) throws -> ImportResult {
        let incoming = try Self.decodeImport(data)
        guard incoming.count <= Self.maxImport else { throw SnippetError.tooManyToImport(incoming.count) }
        var result = ImportResult()
        for item in incoming {
            var s = Snippet(cue: item.cue.trimmingCharacters(in: .whitespacesAndNewlines), text: item.text,
                            apps: Self.tidy(item.apps), useCount: item.useCount, created: item.created, lastUsed: item.lastUsed)
            // Keep the ID only if it's new, so re-importing an export doesn't clash.
            if snippets.contains(where: { $0.id == item.id }) { s.id = UUID() } else { s.id = item.id }
            do {
                try validate(s)
                snippets.append(s)
                result.added += 1
            } catch {
                result.skipped.append(item.cue)
            }
        }
        if result.added > 0 { save() }
        return result
    }

    func importFile(at url: URL) throws -> ImportResult {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        return try importData(Data(contentsOf: url))
    }

    /// Pretty-printed JSON of every snippet, the same format as the file on disk.
    func exportData() throws -> Data {
        try Self.encoder.encode(snippets)
    }

    // MARK: - Persistence

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path(percentEncoded: false)) else { return }
        do {
            let data = try Data(contentsOf: fileURL)
            snippets = try Self.decoder.decode([Snippet].self, from: data)
        } catch {
            // Keep the unreadable file so nothing is lost, and start empty.
            let backup = fileURL.deletingPathExtension().appendingPathExtension("unreadable.json")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.moveItem(at: fileURL, to: backup)
            loadError = "Bolo couldn't read your snippets file. It was kept as \(backup.lastPathComponent)."
        }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Self.encoder.encode(snippets).write(to: fileURL, options: [.atomic])
        } catch {
            assertionFailure("Couldn't save snippets: \(error)")
        }
    }

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    // MARK: - Helpers

    private static func tidy(_ apps: [String]?) -> [String]? {
        let list = (apps ?? []).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var seen = Set<String>()
        let unique = list.filter { seen.insert($0.lowercased()).inserted }
        return unique.isEmpty ? nil : unique
    }

    /// Two snippets with the same cue clash only if they can fire in the same app.
    private static func overlaps(_ a: Snippet, _ b: Snippet) -> Bool {
        guard let x = a.apps, !x.isEmpty, let y = b.apps, !y.isEmpty else { return true }
        return !Set(x.map { $0.lowercased() }).isDisjoint(with: y.map { $0.lowercased() })
    }

    static func decodeImport(_ data: Data) throws -> [Snippet] {
        let trimmed = String(decoding: data.prefix(64), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("[") || trimmed.hasPrefix("{") {
            struct Wrapped: Decodable { var snippets: [Snippet] }
            if let list = try? decoder.decode([Snippet].self, from: data) { return list }
            if let wrapped = try? decoder.decode(Wrapped.self, from: data) { return wrapped.snippets }
            throw SnippetError.unreadableFile
        }
        guard let text = String(data: data, encoding: .utf8) else { throw SnippetError.unreadableFile }
        var rows = CSV.parse(text)
        guard !rows.isEmpty else { throw SnippetError.unreadableFile }
        if let header = rows.first?.map({ $0.lowercased().trimmingCharacters(in: .whitespaces) }),
           header.first == "cue" || header.first == "trigger" || header.first == "shortcut" {
            rows.removeFirst()
        }
        let list = rows.compactMap { row -> Snippet? in
            guard row.count >= 2 else { return nil }
            let apps = row.count >= 3 ? row[2].split(whereSeparator: { $0 == ";" || $0 == " " }).map(String.init) : nil
            return Snippet(cue: row[0], text: row[1], apps: apps)
        }
        guard !list.isEmpty else { throw SnippetError.unreadableFile }
        return list
    }
}

/// Minimal RFC 4180 CSV reader: commas, quoted fields with "" escapes and line breaks.
enum CSV {
    static func parse(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var quoted = false
        var chars = text.makeIterator()
        var pending: Character? = nil
        while let c = pending ?? chars.next() {
            pending = nil
            if quoted {
                if c == "\"" {
                    if let next = chars.next() {
                        if next == "\"" { field.append("\"") } else { quoted = false; pending = next }
                    } else {
                        quoted = false
                    }
                } else {
                    field.append(c)
                }
            } else {
                switch c {
                case "\"" where field.isEmpty: quoted = true
                case ",": row.append(field); field = ""
                case "\n", "\r\n", "\r":
                    row.append(field); field = ""
                    if !(row.count == 1 && row[0].isEmpty) { rows.append(row) }
                    row = []
                default: field.append(c)
                }
            }
        }
        row.append(field)
        if !(row.count == 1 && row[0].isEmpty) { rows.append(row) }
        return rows
    }
}
