import XCTest
@testable import Bolo

/// The text half of a dictation, headless: snippet → cleanup → style rules → dictionary.
/// Uses throwaway stores, never the user's own files.
@MainActor
final class DictationPipelineTests: XCTestCase {
    private var dir: URL!
    private var snippets: SnippetStore!
    private var styles: StyleSettingsStore!
    private var dictionary: DictionaryStore!

    override func setUp() async throws {
        dir = FileManager.default.temporaryDirectory.appending(path: "bolo-pipeline-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        snippets = SnippetStore(fileURL: dir.appending(path: "snippets.json"))
        styles = StyleSettingsStore(fileURL: dir.appending(path: "styles.json"))
        styles.settings.variant = .us
        dictionary = DictionaryStore(fileURL: dir.appending(path: "dictionary.json"))
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func context(_ bundleID: String?) -> AppContext {
        AppContext(bundleID: bundleID, appName: nil, url: nil, windowTitle: nil,
                   category: AppCategorizer.category(bundleID: bundleID), source: nil)
    }

    private func run(_ raw: String, in bundleID: String? = "com.apple.TextEdit", language: DictationLanguage = .english,
                     level: CleanupLevel = .light, ai: Bool = false) async -> AppModel.ProcessedText {
        await AppModel.process(raw: raw, language: language, context: context(bundleID), level: level, aiCleanup: ai,
                               snippets: snippets, styles: styles, dictionary: dictionary)
    }

    func testHinglishCommaAfterEveryWordIsRemoved() async {
        let result = await run("Aap, Kya, Kar, Rei, America, Bata, Engi, Jara.", language: .hinglish)
        XCTAssertFalse(result.text.contains(","), result.text)
        XCTAssertTrue(result.text.contains("America"), result.text)
        XCTAssertTrue(result.text.hasPrefix("Aap kya kar"), result.text)
    }

    func testSnippetIsTypedAsSavedAndCounted() async throws {
        let link = try snippets.add(cue: "my booking link", text: "https://cal.com/priya/30min")
        let result = await run("my booking link")
        XCTAssertEqual(result.text, "https://cal.com/priya/30min")
        XCTAssertEqual(result.snippet?.id, link.id)
        XCTAssertNil(result.cleanup)
        XCTAssertNotNil(snippets.snippets.first?.lastUsed)
    }

    func testDictionaryRunsAfterCleanup() async throws {
        _ = try dictionary.add(phrase: "Zerodha", soundsLike: ["zero dha"])
        let result = await run("um open the zero dha app")
        XCTAssertEqual(result.text, "Open the Zerodha app.")
        XCTAssertTrue(result.fixedByDictionary)
        XCTAssertNil(result.snippet)
    }

    func testBacktrackKeepsTheCorrection() async {
        let result = await run("let's meet at 3 pm no wait 4 pm")
        XCTAssertTrue(result.text.contains("4"), result.text)
        XCTAssertFalse(result.text.contains("3"), result.text)
    }

    func testUKSpelling() async {
        styles.settings.variant = .uk
        let result = await run("we will organize the color review", in: "com.apple.mail")
        XCTAssertTrue(result.text.contains("organise"), result.text)
        XCTAssertTrue(result.text.contains("colour"), result.text)
    }

    func testCleanupLevelNoneTypesWhatWasSaid() async {
        let result = await run("um so basically we ship friday", level: .none)
        XCTAssertTrue(result.text.lowercased().contains("basically"), result.text)
    }

    func testHinglishNeverGoesToAppleModel() async {
        let result = await run("kal meeting hai na yaar, sabko bata dena", language: .hinglish, ai: true)
        XCTAssertEqual(result.cleanup?.engine, .rulesOnly)
    }

    func testCodeEditorsSkipTheAI() async {
        let result = await run("rename the user id variable to account id please", in: "com.todesktop.230313mzl4w4u92", ai: true)
        XCTAssertEqual(result.cleanup?.engine, .rulesOnly)
    }
}
