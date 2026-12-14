import XCTest
@testable import Bolo

@MainActor
final class SnippetStoreTests: XCTestCase {
    private var dir: URL!

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appending(path: "BoloSnippetTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func makeStore(_ name: String = "snippets.json") -> SnippetStore {
        SnippetStore(fileURL: dir.appending(path: name))
    }

    func testRoundTripThroughDisk() throws {
        let store = makeStore()
        let a = try store.add(cue: "my address", text: "12 MG Road\nBengaluru")
        let b = try store.add(cue: "booking link", text: "https://cal.com/akshay", apps: ["com.apple.mail", "com.apple.mail", " "])
        var edited = b
        edited.text = "https://cal.com/akshay/30"
        try store.update(edited)
        store.recordUse(id: a.id, at: Date(timeIntervalSince1970: 1_800_000_000))

        let reloaded = makeStore()
        XCTAssertEqual(reloaded.snippets.count, 2)
        XCTAssertEqual(reloaded.snippets.map(\.cue), ["my address", "booking link"])
        XCTAssertEqual(reloaded.snippet(id: b.id)?.text, "https://cal.com/akshay/30")
        XCTAssertEqual(reloaded.snippet(id: b.id)?.apps, ["com.apple.mail"])
        XCTAssertEqual(reloaded.snippet(id: a.id)?.useCount, 1)
        XCTAssertEqual(reloaded.snippet(id: a.id)?.lastUsed, Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertEqual(reloaded.snippets(for: "com.apple.Notes").map(\.cue), ["my address"])

        reloaded.delete(id: a.id)
        XCTAssertEqual(makeStore().snippets.map(\.cue), ["booking link"])
    }

    func testValidation() throws {
        let store = makeStore()
        try store.add(cue: "booking link", text: "x")
        XCTAssertThrowsError(try store.add(cue: "  ", text: "x")) { XCTAssertEqual($0 as? SnippetError, .emptyCue) }
        XCTAssertThrowsError(try store.add(cue: String(repeating: "a", count: 61), text: "x")) { XCTAssertEqual($0 as? SnippetError, .cueTooLong) }
        XCTAssertThrowsError(try store.add(cue: "long one", text: String(repeating: "a", count: 4001))) { XCTAssertEqual($0 as? SnippetError, .textTooLong) }
        XCTAssertThrowsError(try store.add(cue: "empty", text: " \n ")) { XCTAssertEqual($0 as? SnippetError, .emptyText) }
        XCTAssertThrowsError(try store.add(cue: "The Booking-Link", text: "y")) { XCTAssertEqual($0 as? SnippetError, .duplicateCue("booking link")) }
        XCTAssertNoThrow(try store.add(cue: String(repeating: "a", count: 60), text: String(repeating: "b", count: 4000)))
    }

    func testSameCueInDifferentAppsIsAllowed() throws {
        let store = makeStore()
        try store.add(cue: "sign off", text: "Regards", apps: ["com.apple.mail"])
        XCTAssertNoThrow(try store.add(cue: "sign off", text: "cheers", apps: ["com.tinyspeck.slackmacgap"]))
        XCTAssertThrowsError(try store.add(cue: "sign off", text: "everywhere"))
    }

    func testExportImportRoundTrip() throws {
        let store = makeStore()
        try store.add(cue: "my address", text: "12 MG Road")
        try store.add(cue: "UPI id", text: "akshay@okicici", apps: ["net.whatsapp.WhatsApp"])
        let data = try store.exportData()

        let other = makeStore("other.json")
        let result = try other.importData(data)
        XCTAssertEqual(result.added, 2)
        XCTAssertEqual(other.snippets.map(\.cue), ["my address", "UPI id"])
        XCTAssertEqual(other.snippets.last?.apps, ["net.whatsapp.WhatsApp"])

        // Importing the same file again skips duplicates.
        let again = try other.importData(data)
        XCTAssertEqual(again.added, 0)
        XCTAssertEqual(again.skipped, ["my address", "UPI id"])
    }

    func testImportsMinimalJSONAndCSV() throws {
        let store = makeStore()
        let json = #"[{"cue": "sign off", "text": "Thanks,\nAkshay"}]"#
        XCTAssertEqual(try store.importData(Data(json.utf8)).added, 1)

        let csv = "cue,text\nbooking link,https://cal.com/a\n\"bug report\",\"Steps:\n1. …\nExpected: \"\"x\"\"\"\n"
        let r = try store.importData(Data(csv.utf8))
        XCTAssertEqual(r.added, 2)
        XCTAssertEqual(store.snippets.last?.text, "Steps:\n1. …\nExpected: \"x\"")
        XCTAssertThrowsError(try store.importData(Data("not a snippet file".utf8)))
    }

    func testImportLimit() throws {
        let items = (0...SnippetStore.maxImport).map { ["cue": "cue \($0)", "text": "t"] }
        let data = try JSONSerialization.data(withJSONObject: items)
        let store = makeStore()
        XCTAssertThrowsError(try store.importData(data)) { XCTAssertEqual($0 as? SnippetError, .tooManyToImport(1001)) }
        XCTAssertTrue(store.snippets.isEmpty)
    }

    func testUnreadableFileIsKept() throws {
        let url = dir.appending(path: "snippets.json")
        try Data("{oops".utf8).write(to: url)
        let store = makeStore()
        XCTAssertTrue(store.snippets.isEmpty)
        XCTAssertNotNil(store.loadError)
        XCTAssertTrue(FileManager.default.fileExists(atPath: dir.appending(path: "snippets.unreadable.json").path(percentEncoded: false)))
    }
}
