import XCTest
#if canImport(BoloDictionary)
@testable import BoloDictionary
#else
@testable import Bolo
#endif

@MainActor
final class DictionaryStoreTests: XCTestCase {
    private var url: URL!

    override func setUp() async throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "bolo-dict-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
            .appending(path: "Dictionary.json")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }

    func testRoundTrip() throws {
        let store = DictionaryStore(fileURL: url)
        try store.add(phrase: "  Kubernetes ", soundsLike: ["cooper netties", "Cooper  Netties", "kubernetes", ""])
        try store.add(phrase: "lakh", soundsLike: ["lack"], source: .learned)
        store.learnFromCorrections = false
        store.recordUse([store.entries[0].id])

        let reloaded = DictionaryStore(fileURL: url)
        XCTAssertEqual(reloaded.entries, store.entries)
        XCTAssertEqual(reloaded.entries.map(\.phrase), ["lakh", "Kubernetes"])
        XCTAssertEqual(reloaded.entries[1].soundsLike, ["cooper netties"])
        XCTAssertEqual(reloaded.entries[0].useCount, 1)
        XCTAssertFalse(reloaded.learnFromCorrections)
        // Pretty JSON on disk, readable by people.
        let json = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(json.contains("\"phrase\" : \"Kubernetes\""))
    }

    func testMissingFieldsInFileAreFilledIn() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"entries":[{"phrase":"Zerodha"}]}"#.utf8).write(to: url)
        let store = DictionaryStore(fileURL: url)
        XCTAssertEqual(store.entries.map(\.phrase), ["Zerodha"])
        XCTAssertEqual(store.entries[0].source, .added)
        XCTAssertTrue(store.learnFromCorrections)
    }

    func testUnreadableFileIsKeptAside() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: url)
        let store = DictionaryStore(fileURL: url)
        XCTAssertTrue(store.entries.isEmpty)
        XCTAssertNotNil(store.lastError)
        let backup = url.deletingPathExtension().appendingPathExtension("unreadable.json")
        XCTAssertEqual(try String(contentsOf: backup, encoding: .utf8), "not json")
    }

    func testAddMergesDuplicatesAndUserCasingWins() throws {
        let store = DictionaryStore(fileURL: url)
        try store.add(phrase: "swiftui", soundsLike: ["swift you eye"], source: .learned)
        try store.add(phrase: "SwiftUI", soundsLike: ["swift ewe eye"], source: .added)
        XCTAssertEqual(store.entries.count, 1)
        XCTAssertEqual(store.entries[0].phrase, "SwiftUI")
        XCTAssertEqual(store.entries[0].source, .added)
        XCTAssertEqual(store.entries[0].soundsLike, ["swift you eye", "swift ewe eye"])
        // A learned duplicate doesn't downgrade an added entry.
        try store.add(phrase: "SWIFTUI", source: .learned)
        XCTAssertEqual(store.entries[0].source, .added)
        XCTAssertEqual(store.entries[0].phrase, "SwiftUI")
    }

    func testSoundsLikeMovesToTheNewestEntry() throws {
        let store = DictionaryStore(fileURL: url)
        try store.add(phrase: "Lakh", soundsLike: ["lack"])
        try store.add(phrase: "lakh rupees", soundsLike: ["lack"])
        XCTAssertEqual(store.entries.first { $0.phrase == "Lakh" }?.soundsLike, [])
    }

    func testRejectsEmptyAndTooLong() {
        let store = DictionaryStore(fileURL: url)
        XCTAssertThrowsError(try store.add(phrase: "  ,  "))
        XCTAssertThrowsError(try store.add(phrase: String(repeating: "a", count: 61)))
    }

    func testUpdate() throws {
        let store = DictionaryStore(fileURL: url)
        var entry = try store.add(phrase: "Kuberntes")
        try store.add(phrase: "Zerodha")
        entry.phrase = "Kubernetes"
        entry.soundsLike = ["kubernets"]
        try store.update(entry)
        XCTAssertEqual(store.entry(id: entry.id)?.phrase, "Kubernetes")
        entry.phrase = "zerodha"
        XCTAssertThrowsError(try store.update(entry))
    }

    func testDeleteAndUndo() throws {
        let store = DictionaryStore(fileURL: url)
        let a = try store.add(phrase: "Alpha")
        let b = try store.add(phrase: "Bravo")
        let c = try store.add(phrase: "Charlie")
        let removed = store.delete(ids: [b.id, c.id])
        XCTAssertEqual(store.entries.map(\.phrase), ["Alpha"])
        store.restore(removed)
        XCTAssertEqual(store.entries.map(\.phrase), ["Charlie", "Bravo", "Alpha"])
        XCTAssertEqual(DictionaryStore(fileURL: url).entries.map(\.id), [c.id, b.id, a.id])
    }

    func testSearchAndFilter() throws {
        let store = DictionaryStore(fileURL: url)
        try store.add(phrase: "Kubernetes", soundsLike: ["cooper netties"])
        try store.add(phrase: "lakh", soundsLike: ["lack"], source: .learned)
        XCTAssertEqual(store.search("", filter: .learned).map(\.phrase), ["lakh"])
        XCTAssertEqual(store.search("", filter: .added).map(\.phrase), ["Kubernetes"])
        XCTAssertEqual(store.search("COOPER").map(\.phrase), ["Kubernetes"])
        XCTAssertEqual(store.search("zzz"), [])
    }

    func testLearnedEntriesAreCapped() throws {
        let store = DictionaryStore(fileURL: url)
        try store.add(phrase: "Mine")
        for i in 0..<(DictionaryStore.maxLearned + 5) {
            try store.add(phrase: "Learned\(i)", source: .learned)
        }
        XCTAssertEqual(store.entries.filter { $0.source == .learned }.count, DictionaryStore.maxLearned)
        XCTAssertNotNil(store.entries.first { $0.phrase == "Mine" })
        XCTAssertNotNil(store.entries.first { $0.phrase == "Learned\(DictionaryStore.maxLearned + 4)" })
        XCTAssertNil(store.entries.first { $0.phrase == "Learned0" })
    }

    func testPlainTextImportExport() throws {
        let store = DictionaryStore(fileURL: url)
        let n = store.importPlainText("""
        # my words
        Kubernetes = cooper netties, kubernets
        Zerodha

        Priya Raghunathan=priya raghu nathan
        """)
        XCTAssertEqual(n, 3)
        let text = store.exportPlainText()
        XCTAssertTrue(text.contains("Kubernetes = cooper netties, kubernets\n"))
        XCTAssertTrue(text.contains("\nZerodha\n"))

        let other = DictionaryStore(fileURL: url.deletingLastPathComponent().appending(path: "other.json"))
        other.importPlainText(text)
        XCTAssertEqual(Set(other.entries.map(\.phrase)), Set(store.entries.map(\.phrase)))
        XCTAssertEqual(other.entries.first { $0.phrase == "Kubernetes" }?.soundsLike, ["cooper netties", "kubernets"])
    }

    func testApplyCountsUse() throws {
        let store = DictionaryStore(fileURL: url)
        try store.add(phrase: "Kubernetes")
        XCTAssertEqual(store.apply(to: "restart kubernets now"), "restart Kubernetes now")
        XCTAssertEqual(store.entries[0].useCount, 1)
    }

    func testVocabularyHints() throws {
        let store = DictionaryStore(fileURL: url)
        try store.add(phrase: "ok")                                   // too short for Parakeet
        try store.add(phrase: "Zerodha", source: .learned)
        try store.add(phrase: "Kubernetes")
        XCTAssertEqual(store.vocabularyHints(for: .apple), ["Kubernetes", "ok", "Zerodha"])
        XCTAssertEqual(store.vocabularyHints(for: .parakeet), ["Kubernetes", "Zerodha"])
    }
}
