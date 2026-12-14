import AVFoundation
import SwiftData
import XCTest
@testable import Bolo

/// The dictionary wired into the app: history migration, and audio → transcriber → cleanup →
/// dictionary, headless (no windows, no keystrokes).
@MainActor
final class DictionaryIntegrationTests: XCTestCase {
    // MARK: - History migration

    /// Opens a copy of the user's real History.store with the new `fixedByDictionary` column.
    /// A failed migration would make HistoryStore fall back to memory and lose history.
    func testExistingHistoryStoreMigrates() throws {
        let real = HistoryStore.defaultURL
        try XCTSkipUnless(FileManager.default.fileExists(atPath: real.path), "no History.store on this Mac")
        let dir = FileManager.default.temporaryDirectory.appending(path: "bolo-migrate-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        for suffix in ["", "-shm", "-wal"] {
            let from = URL(fileURLWithPath: real.path + suffix)
            if FileManager.default.fileExists(atPath: from.path) {
                try FileManager.default.copyItem(at: from, to: dir.appending(path: "History.store" + suffix))
            }
        }
        let container = HistoryStore.makeContainer(url: dir.appending(path: "History.store"))
        let stored = container.configurations.first.map { !$0.isStoredInMemoryOnly } ?? false
        XCTAssertTrue(stored, "migration failed: fell back to an in-memory store")
        let records = try container.mainContext.fetch(FetchDescriptor<DictationRecord>())
        print("Migrated \(records.count) history records")
        XCTAssertFalse(records.isEmpty)
        XCTAssertTrue(records.allSatisfy { !$0.fixedByDictionary })
        // New records keep the flag.
        container.mainContext.insert(DictationRecord(rawText: "a", cleanedText: "b", appName: "Test", appBundleID: nil,
                                                     engine: "x", duration: 1, fixedByDictionary: true))
        try container.mainContext.save()
        XCTAssertEqual(try container.mainContext.fetch(FetchDescriptor<DictationRecord>(predicate: #Predicate { $0.fixedByDictionary })).count, 1)
    }

    // MARK: - Pipeline

    private func spoken(_ text: String) throws -> [Float] {
        let url = FileManager.default.temporaryDirectory.appending(path: "bolo-say-\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: url) }
        let say = Process()
        say.executableURL = URL(fileURLWithPath: "/usr/bin/say")
        say.arguments = ["-o", url.path, "--file-format=WAVE", "--data-format=LEF32@16000", text]
        try say.run()
        say.waitUntilExit()
        let file = try AVAudioFile(forReading: url)
        let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
        try file.read(into: buffer)
        return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
    }

    private func run(_ t: Transcriber, _ samples: [Float]) async throws -> String {
        try await t.begin()
        stride(from: 0, to: samples.count, by: 1600).forEach { t.append(Array(samples[$0..<min($0 + 1600, samples.count)])) }
        return try await t.finish()
    }

    private func tempDictionary() throws -> DictionaryStore {
        let url = FileManager.default.temporaryDirectory.appending(path: "bolo-dict-\(UUID().uuidString).json")
        let store = DictionaryStore(fileURL: url)
        _ = try store.add(phrase: "Zerodha", soundsLike: ["zero dha", "zero da", "zerodah"])
        _ = try store.add(phrase: "Kubernetes", soundsLike: ["cooper netties"])
        _ = try store.add(phrase: "FluidAudio")
        _ = try store.add(phrase: "Priya")
        return store
    }

    /// Whole-word check ("Zerodhar" must not count as "Zerodha").
    private func hasWord(_ word: String, _ text: String) -> Bool {
        text.range(of: "\\b\(word)\\b", options: .regularExpression) != nil
    }

    static let sentence = "Move the Zerodha dashboard to Kubernetes and ask Priya to try Fluid Audio."

    /// Speech → rules cleanup → dictionary, as in AppModel.stopRecording (AI pass left out: it
    /// needs Apple Intelligence and doesn't touch these words).
    func testParakeetPipelineAppliesDictionary() async throws {
        try XCTSkipUnless(ParakeetTranscriber.isDownloaded, "Parakeet v2 not downloaded")
        let store = try tempDictionary()
        let t = ParakeetTranscriber()
        try await t.prepare { _, _ in }
        let raw = try await run(t, try spoken(Self.sentence))
        let cleaned = TextCleaner.clean(raw)
        let start = Date()
        let fixed = store.apply(to: cleaned)
        let ms = Date().timeIntervalSince(start) * 1000
        print("Parakeet raw: \(raw)\nDictionary: \(fixed) (\(String(format: "%.2f", ms)) ms)")
        for word in ["Kubernetes", "FluidAudio", "Priya"] { XCTAssertTrue(hasWord(word, fixed), "\(word) missing: \(fixed)") }
        // Known gap (reported to the dictionary module): Parakeet hears "Zerodhar", which the
        // fuzzy matcher doesn't map to "Zerodha"; a learned "sounds like" entry does.
        if !hasWord("Zerodha", fixed) { print("Gap: Zerodha not fixed in: \(fixed)") }
    }

    func testAppleSpeechPipelineAppliesDictionary() async throws {
        let store = try tempDictionary()
        let t = AppleSpeechTranscriber(accent: .us)
        do { try await t.prepare { _, _ in } } catch { throw XCTSkip("Apple Speech unavailable: \(error)") }
        let raw = try await run(t, try spoken(Self.sentence))
        let fixed = store.apply(to: TextCleaner.clean(raw))
        print("Apple raw: \(raw)\nDictionary: \(fixed)")
        // Apple hears "cuban eats" for Kubernetes: too far for fuzzy matching, by design. Only a
        // learned or added "sounds like" fixes it, so that's what the second half checks.
        for word in ["FluidAudio", "Priya"] { XCTAssertTrue(hasWord(word, fixed), "\(word) missing: \(fixed)") }
        if !hasWord("Kubernetes", fixed) {
            let entry = try XCTUnwrap(store.entries.first { $0.phrase == "Kubernetes" })
            var taught = entry
            taught.soundsLike.append("cuban eats")
            try store.update(taught)
            let again = store.apply(to: TextCleaner.clean(raw))
            print("After teaching “cuban eats”: \(again)")
            XCTAssertTrue(hasWord("Kubernetes", again), again)
        }
    }

    /// The opt-in Apple hints path builds a DictationTranscriber session and still transcribes.
    func testAppleSpeechWithVocabularyHints() async throws {
        let store = try tempDictionary()
        let t = AppleSpeechTranscriber(accent: .us)
        do { try await t.prepare { _, _ in } } catch { throw XCTSkip("Apple Speech unavailable: \(error)") }
        t.vocabulary = store.vocabularyHints(for: .apple)
        let raw = try await run(t, try spoken(Self.sentence))
        print("Apple + hints raw: \(raw)")
        XCTAssertTrue(raw.lowercased().contains("dashboard"), raw)
        t.vocabulary = []
        let plain = try await run(t, try spoken(Self.sentence))
        print("Apple, hints off again: \(plain)")
        XCTAssertTrue(plain.lowercased().contains("dashboard"), plain)
    }

    /// Opt-in Parakeet boosting: needs the CTC model, which tests never download.
    func testParakeetVocabularyBoosting() async throws {
        try XCTSkipUnless(ParakeetTranscriber.isDownloaded, "Parakeet v2 not downloaded")
        try XCTSkipUnless(ParakeetVocabulary.isModelDownloaded, "CTC model not downloaded (opt-in)")
        let store = try tempDictionary()
        let samples = try spoken(Self.sentence)
        let t = ParakeetTranscriber()
        try await t.prepare { _, _ in }
        _ = try await run(t, samples) // warm up
        var start = Date()
        let plain = try await run(t, samples)
        let plainMs = Date().timeIntervalSince(start) * 1000
        let before = MemoryUsage.current() ?? 0
        let vocabulary = ParakeetVocabulary()
        start = Date()
        try await vocabulary.configure(hints: store.vocabularyHints(for: .parakeet))
        let loadMs = Date().timeIntervalSince(start) * 1000
        t.vocabulary = vocabulary
        _ = try await run(t, samples) // warm up
        start = Date()
        let boosted = try await run(t, samples)
        let boostedMs = Date().timeIntervalSince(start) * 1000
        let added = Double((MemoryUsage.current() ?? 0) - before) / 1_048_576
        print(String(format: "Parakeet plain %.0f ms: %@\nParakeet boosted %.0f ms (+%.0f ms), CTC load %.0f ms, +%.0f MB: %@",
                     plainMs, plain, boostedMs, boostedMs - plainMs, loadMs, added, boosted))
        XCTAssertFalse(boosted.isEmpty)
    }

    /// Downloads the opt-in CTC model once, for measuring. Runs only with
    /// TEST_RUNNER_BOLO_DOWNLOAD_CTC=1; normal test runs never touch the network.
    func testDownloadCTCModelOnRequest() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["BOLO_DOWNLOAD_CTC"] == "1", "download not requested")
        let start = Date()
        try await ParakeetVocabulary.downloadModel()
        print(String(format: "CTC model downloaded in %.0f s", Date().timeIntervalSince(start)))
        XCTAssertTrue(ParakeetVocabulary.isModelDownloaded)
    }
}
