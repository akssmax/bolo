import Foundation

/// A saved piece of text that a short spoken cue expands to, e.g. "my address" → the full address.
///
/// Limits follow Wispr Flow: a cue of up to 60 characters, text of up to 4,000 characters.
/// The text may contain `{date}`, `{time}` and `{day}`, filled in when the snippet is typed.
struct Snippet: Codable, Identifiable, Hashable, Sendable {
    static let maxCueLength = 60
    static let maxTextLength = 4000

    var id: UUID
    /// What you say, e.g. "booking link". Matched loosely: case, punctuation, "the"/"my" and small
    /// mishearings don't matter.
    var cue: String
    /// What Bolo types. Multi-line is fine. Never cleaned up or rewritten by AI.
    var text: String
    /// Bundle IDs the snippet works in. `nil` or empty means every app.
    var apps: [String]?
    var useCount: Int
    var created: Date
    var lastUsed: Date?

    init(id: UUID = UUID(), cue: String, text: String, apps: [String]? = nil,
         useCount: Int = 0, created: Date = .now, lastUsed: Date? = nil) {
        self.id = id
        self.cue = cue
        self.text = text
        self.apps = apps
        self.useCount = useCount
        self.created = created
        self.lastUsed = lastUsed
    }

    /// Whether the snippet may expand in the app with this bundle ID. A scoped snippet never
    /// expands when the app is unknown.
    func applies(to bundleID: String?) -> Bool {
        guard let apps, !apps.isEmpty else { return true }
        guard let bundleID else { return false }
        return apps.contains { $0.caseInsensitiveCompare(bundleID) == .orderedSame }
    }

    // Lenient decoding, so hand-written or imported files only need "cue" and "text".
    private enum CodingKeys: String, CodingKey {
        case id, cue, text, apps, useCount, created, lastUsed
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        cue = try c.decode(String.self, forKey: .cue)
        text = try c.decode(String.self, forKey: .text)
        apps = try c.decodeIfPresent([String].self, forKey: .apps)
        useCount = try c.decodeIfPresent(Int.self, forKey: .useCount) ?? 0
        created = try c.decodeIfPresent(Date.self, forKey: .created) ?? .now
        lastUsed = try c.decodeIfPresent(Date.self, forKey: .lastUsed)
    }
}

/// Why a snippet can't be saved.
enum SnippetError: LocalizedError, Equatable {
    case emptyCue
    case cueTooLong
    case emptyText
    case textTooLong
    case duplicateCue(String)
    case tooManyToImport(Int)
    case unreadableFile

    var errorDescription: String? {
        switch self {
        case .emptyCue: "Say what you'll say to use this snippet."
        case .cueTooLong: "Keep the cue under \(Snippet.maxCueLength) characters."
        case .emptyText: "Add the text Bolo should type."
        case .textTooLong: "Snippets can be up to \(Snippet.maxTextLength) characters."
        case .duplicateCue(let cue): "You already have a snippet for “\(cue)”."
        case .tooManyToImport(let n): "That file has \(n) snippets. Bolo imports up to \(SnippetStore.maxImport) at a time."
        case .unreadableFile: "Bolo couldn't read that file. Use JSON exported from Bolo, or a CSV with cue,text columns."
        }
    }
}
