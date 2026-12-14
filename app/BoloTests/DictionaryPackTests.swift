import XCTest
@testable import Bolo

/// The "AI and dev" starter pack, headless: bundled file, switch, guards, priority, pipeline.
@MainActor
final class DictionaryPackTests: XCTestCase {
    private var dir: URL!
    private var snippets: SnippetStore!
    private var styles: StyleSettingsStore!
    private var dictionary: DictionaryStore!

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appending(path: "bolo-pack-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        snippets = SnippetStore(fileURL: dir.appending(path: "snippets.json"))
        styles = StyleSettingsStore(fileURL: dir.appending(path: "styles.json"))
        styles.settings.variant = .us
        dictionary = DictionaryStore(fileURL: dir.appending(path: "dictionary.json"))
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func run(_ raw: String, language: DictationLanguage = .english) async -> String {
        let context = AppContext(bundleID: "com.apple.TextEdit", appName: nil, url: nil, windowTitle: nil,
                                 category: AppCategorizer.category(bundleID: "com.apple.TextEdit"), source: nil)
        return await AppModel.process(raw: raw, language: language, context: context, level: .light, aiCleanup: false,
                                      snippets: snippets, styles: styles, dictionary: dictionary).text
    }

    private var pack: DictionaryPack { DictionaryPack.bundled(id: "ai-dev")! }

    func testPackIsBundledAndOffByDefault() throws {
        XCTAssertEqual(pack.name, "AI and dev")
        XCTAssertGreaterThan(pack.entries.count, 60)
        XCTAssertFalse(dictionary.isPackEnabled("ai-dev"))
        XCTAssertTrue(dictionary.packEntries.isEmpty)
        // Every phrase is unique, and ids are stable.
        XCTAssertEqual(Set(pack.dictionaryEntries.map(\.key)).count, pack.entries.count)
        XCTAssertEqual(pack.dictionaryEntries.map(\.id), pack.dictionaryEntries.map(\.id))
    }

    func testFixesTechTermsWhenOn() async {
        dictionary.setPack("ai-dev", enabled: true)
        let a = await run("open cloud code and check the MCB server")
        XCTAssertEqual(a, "Open Claude Code and check the MCP server.")
        let b = await run("push it to git hub")
        XCTAssertEqual(b, "Push it to GitHub.")
        let c = await run("ask cloud to write the Github action")
        XCTAssertEqual(c, "Ask Claude to write the GitHub action.")
        let d = await run("the jason file is on local host")
        XCTAssertEqual(d, "The JSON file is on localhost.")
        let e = await run("deploy it to cooper netties with next js")
        XCTAssertEqual(e, "Deploy it to Kubernetes with Next.js.")
        let f = await run("it runs on Mac OS and ios")
        XCTAssertEqual(f, "It runs on macOS and iOS.")
    }

    func testEverydayWordsStay() async {
        dictionary.setPack("ai-dev", enabled: true)
        for raw in ["the cloud is cloudy", "move the cursor to the left", "we had a tailwind today",
                    "Jason sent a rag", "ask him about the cloud", "the copilot landed the plane"] {
            let out = await run(raw)
            let cleaned = await runWithPackOff(raw)
            XCTAssertEqual(out, cleaned, raw)
        }
    }

    private func runWithPackOff(_ raw: String) async -> String {
        dictionary.setPack("ai-dev", enabled: false)
        defer { dictionary.setPack("ai-dev", enabled: true) }
        return await run(raw)
    }

    func testTurningOffRestoresOldBehaviour() async {
        let before = await run("open cloud code and push to git hub")
        dictionary.setPack("ai-dev", enabled: true)
        let on = await run("open cloud code and push to git hub")
        XCTAssertEqual(on, "Open Claude Code and push to GitHub.")
        dictionary.setPack("ai-dev", enabled: false)
        let after = await run("open cloud code and push to git hub")
        XCTAssertEqual(after, before)
        XCTAssertTrue(dictionary.packEntries.isEmpty)
        XCTAssertTrue(dictionary.entries.isEmpty, "a pack never writes into the user's words")
    }

    func testSwitchIsSavedAndReloaded() {
        dictionary.setPack("ai-dev", enabled: true)
        let reloaded = DictionaryStore(fileURL: dictionary.fileURL)
        XCTAssertTrue(reloaded.isPackEnabled("ai-dev"))
        XCTAssertTrue(reloaded.entries.isEmpty)
    }

    func testUserEntryOverridesPackEntry() async throws {
        dictionary.setPack("ai-dev", enabled: true)
        // The user says "cloud code" is their own product.
        _ = try dictionary.add(phrase: "CloudCode", soundsLike: ["cloud code"])
        let out = await run("open cloud code")
        XCTAssertEqual(out, "Open CloudCode.")
        // And a user word with the same spelling as a pack word replaces it.
        _ = try dictionary.add(phrase: "Github")
        XCTAssertFalse(dictionary.packEntries.contains { $0.key == "github" })
        let gh = await run("push it to github")
        XCTAssertEqual(gh, "Push it to Github.")
    }

    func testPackFeedsEngineHintsAfterUserWords() throws {
        _ = try dictionary.add(phrase: "Zerodha")
        XCTAssertEqual(dictionary.vocabularyHints(for: .parakeet), ["Zerodha"])
        dictionary.setPack("ai-dev", enabled: true)
        let hints = dictionary.vocabularyHints(for: .parakeet)
        XCTAssertEqual(hints.first, "Zerodha")
        XCTAssertTrue(hints.contains("Claude Code"))
        XCTAssertTrue(hints.contains("Kubernetes"))
        XCTAssertTrue(hints.contains("RAG"), "phrase-only words still help the engine hear them")
        XCTAssertLessThanOrEqual(hints.count, 100)
    }

    func testHinglishUsesExactMatchesOnly() async {
        dictionary.setPack("ai-dev", enabled: true)
        let out = await run("cloud code pe check karo", language: .hinglish)
        XCTAssertTrue(out.contains("Claude Code"), out)
        // A fuzzy near-miss to a pack word is left alone in Hinglish.
        let near = DictionaryApplier.apply("Kubernets", entries: dictionary.activeEntries,
                                           options: { var o = DictionaryApplier.Options.default; o.fuzzyPackEntries = false; return o }())
        XCTAssertEqual(near, "Kubernets")
        XCTAssertEqual(DictionaryApplier.apply("Kubernets", entries: dictionary.activeEntries), "Kubernetes")
    }
}
