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
    /// The personal dictionary changed something in this dictation (History's "Needs a fix" tag).
    /// Added after 0.1; the default lets SwiftData migrate older stores in place.
    var fixedByDictionary: Bool = false

    init(date: Date = .now, rawText: String, cleanedText: String, appName: String, appBundleID: String?, engine: String,
         duration: Double, fixedByDictionary: Bool = false) {
        self.date = date
        self.rawText = rawText
        self.cleanedText = cleanedText
        self.appName = appName
        self.appBundleID = appBundleID
        self.engine = engine
        self.duration = duration
        self.fixedByDictionary = fixedByDictionary
    }
}

enum HistoryStore {
    /// ~/Library/Application Support/Bolo/History.store
    static var defaultURL: URL {
        URL.applicationSupportDirectory.appending(path: "Bolo", directoryHint: .isDirectory).appending(path: "History.store")
    }

    static func makeContainer(url: URL = defaultURL) -> ModelContainer {
        if Headless.isOn {
            return try! ModelContainer(for: DictationRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let config = ModelConfiguration(url: url)
        do {
            return try ModelContainer(for: DictationRecord.self, configurations: config)
        } catch {
            // A broken store shouldn't stop dictation; fall back to memory.
            return try! ModelContainer(for: DictationRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        }
    }
}
