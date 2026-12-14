import Foundation
import SwiftData

/// One dictation, kept on this Mac only.
@Model
final class DictationRecord {
    var date: Date
    var rawText: String
    var cleanedText: String
    var appName: String
    var appBundleID: String?
    var engine: String
    var duration: Double

    init(date: Date = .now, rawText: String, cleanedText: String, appName: String, appBundleID: String?, engine: String, duration: Double) {
        self.date = date
        self.rawText = rawText
        self.cleanedText = cleanedText
        self.appName = appName
        self.appBundleID = appBundleID
        self.engine = engine
        self.duration = duration
    }
}

enum HistoryStore {
    /// ~/Library/Application Support/Bolo/History.store
    static func makeContainer() -> ModelContainer {
        let dir = URL.applicationSupportDirectory.appending(path: "Bolo", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let config = ModelConfiguration(url: dir.appending(path: "History.store"))
        do {
            return try ModelContainer(for: DictationRecord.self, configurations: config)
        } catch {
            // A broken store shouldn't stop dictation; fall back to memory.
            return try! ModelContainer(for: DictationRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        }
    }
}
