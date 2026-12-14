import XCTest
@testable import Bolo

final class StyleSettingsTests: XCTestCase {
    func testDefaultsMirrorTheMockup() {
        let s = StyleSettings(variant: .india)
        XCTAssertEqual(s.apps.map(\.name), ["Mail", "Slack", "WhatsApp", "Cursor", "Notes"])
        XCTAssertEqual(s.resolve(bundleID: "com.apple.mail", category: .email).style, .formal)
        XCTAssertEqual(s.resolve(bundleID: "com.tinyspeck.slackmacgap", category: .workMessaging).style, .casual)
        XCTAssertEqual(s.resolve(bundleID: "net.whatsapp.WhatsApp", category: .personalMessaging).mode, .hinglish)
        XCTAssertEqual(s.resolve(bundleID: "com.todesktop.230313mzl4w4u92", category: .code).style, .code)
        XCTAssertEqual(s.resolve(bundleID: "com.apple.Notes", category: .document).mode, .auto)
    }

    func testCategoryDefaultsAndOverrides() {
        var s = StyleSettings(variant: .uk, apps: [])
        XCTAssertEqual(s.resolve(bundleID: "com.openai.chat", category: .ai).style, .raw)
        XCTAssertEqual(s.resolve(bundleID: "com.apple.Terminal", category: .code).style, .code)
        XCTAssertEqual(s.resolve(bundleID: "x", category: .personalMessaging).style, .casual)

        s.setStyle(.veryCasual, for: .personalMessaging)
        XCTAssertEqual(s.resolve(bundleID: "x", category: .personalMessaging).style, .veryCasual)
        s.setStyle(.casual, for: .personalMessaging) // back to default: stored as nil
        XCTAssertTrue(s.categoryStyles.isEmpty)

        s.addApp(bundleID: "com.openai.chat", name: "ChatGPT", style: .formal)
        s.addApp(bundleID: "com.openai.chat", name: "ChatGPT again", style: .casual) // ignored
        XCTAssertEqual(s.apps.count, 1)
        let r = s.resolve(bundleID: "COM.OPENAI.CHAT", category: .ai)
        XCTAssertEqual(r.style, .formal)
        XCTAssertEqual(r.variant, .uk)
        XCTAssertNil(r.mode)
        s.removeApp(bundleID: "com.openai.chat")
        XCTAssertTrue(s.apps.isEmpty)
    }

    func testHinglishSwitch() {
        var s = StyleSettings()
        XCTAssertEqual(s.language(for: "net.whatsapp.WhatsApp", default: .english), .hinglish)
        XCTAssertEqual(s.language(for: "com.example.other", default: .auto), .auto)
        s.hinglishEnabled = false
        XCTAssertEqual(s.language(for: "net.whatsapp.WhatsApp", default: .english), .english)
        XCTAssertEqual(s.language(for: "com.example.other", default: .auto), .english)
        XCTAssertEqual(s.resolve(bundleID: "net.whatsapp.WhatsApp", category: .personalMessaging).mode, .english)
    }

    func testCodableRoundTripAndLenientDecoding() throws {
        var s = StyleSettings(variant: .india, hinglishEnabled: false)
        s.setStyle(.excited, for: .workMessaging)
        s.addApp(bundleID: "com.hnc.Discord", name: "Discord", mode: .hinglish, style: .veryCasual)
        let data = try JSONEncoder().encode(s)
        XCTAssertEqual(try JSONDecoder().decode(StyleSettings.self, from: data), s)
        // Category keys are readable strings in the file.
        XCTAssertTrue(String(decoding: data, as: UTF8.self).contains("\"workMessaging\""))

        let partial = try JSONDecoder().decode(StyleSettings.self, from: Data(#"{"variant": "uk"}"#.utf8))
        XCTAssertEqual(partial.variant, .uk)
        XCTAssertEqual(partial.apps, StyleSettings.defaultApps)
        XCTAssertTrue(partial.hinglishEnabled)
    }

    @MainActor
    func testStoreRoundTrip() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "BoloStyleTests-\(UUID().uuidString)/styles.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = StyleSettingsStore(fileURL: url)
        store.settings.variant = .uk
        store.settings.addApp(bundleID: "com.apple.Terminal", name: "Terminal", style: .raw)
        let reloaded = StyleSettingsStore(fileURL: url)
        XCTAssertEqual(reloaded.settings, store.settings)
        let context = AppContext(bundleID: "com.apple.Terminal", appName: "Terminal", url: nil, windowTitle: nil, category: .code, source: nil)
        XCTAssertEqual(reloaded.resolve(for: context).style, .raw)
    }

    func testStylePrompts() {
        XCTAssertNil(StylePrompt.instructions(for: .code, category: .code, variant: .us))
        XCTAssertNil(StylePrompt.instructions(for: .raw, category: .ai, variant: .us))
        for style in [Style.formal, .casual, .veryCasual, .excited] {
            let p = StylePrompt.instructions(for: style, category: .personalMessaging, variant: .india)
            XCTAssertNotNil(p)
            XCTAssertTrue(p!.contains("Do not add content"))
            XCTAssertTrue(p!.contains("do not translate"))
            XCTAssertTrue(p!.contains("Hinglish"))
            XCTAssertTrue(p!.contains("Example:"))
            XCTAssertTrue(p!.contains("British spelling"))
            XCTAssertLessThan(p!.count, 1600, "\(style) prompt is long")
        }
        XCTAssertTrue(StylePrompt.instructions(for: .casual, category: .personalMessaging, variant: .us)!.contains("No full stop"))
        XCTAssertFalse(StylePrompt.instructions(for: .casual, category: .email, variant: .us)!.contains("No full stop"))
    }
}
