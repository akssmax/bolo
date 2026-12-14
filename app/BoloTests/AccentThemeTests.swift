import SwiftUI
import XCTest
@testable import Bolo

@MainActor
final class AccentThemeTests: XCTestCase {
    private func freshDefaults() -> UserDefaults {
        let name = "bolo-accent-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    func testHexRoundTrip() {
        XCTAssertEqual(Color(hex: "#0a84ff")?.hexString, "#0a84ff")
        XCTAssertEqual(Color(hex: "ff8a4c")?.hexString, "#ff8a4c")
        XCTAssertNil(Color(hex: "#12345"))
        XCTAssertNil(Color(hex: "blue"))
    }

    func testSwatchOrderMatchesTheDesign() {
        XCTAssertEqual(AccentTheme.presets.map(\.presetHex), ["#0a84ff", "#ff8a4c", "#5fd6c8", "#8f6bff", "#ff453a", "#30d158"])
    }

    func testDefaultIsBoloBlue() {
        let store = AccentThemeStore(defaults: freshDefaults())
        XCTAssertEqual(store.theme, .blue)
        XCTAssertEqual(store.hex, AccentTheme.defaultHex)
    }

    func testChoiceIsSaved() {
        let defaults = freshDefaults()
        let store = AccentThemeStore(defaults: defaults)
        store.theme = .teal
        XCTAssertEqual(AccentThemeStore(defaults: defaults).theme, .teal)
        store.customColor.wrappedValue = Color(hex: "#123456")!
        let reloaded = AccentThemeStore(defaults: defaults)
        XCTAssertEqual(reloaded.theme, .custom)
        XCTAssertEqual(reloaded.hex, "#123456")
    }

    func testHexField() {
        let store = AccentThemeStore(defaults: freshDefaults())
        XCTAssertTrue(store.setHex("#8F6BFF"))
        XCTAssertEqual(store.theme, .violet, "a preset's hex selects the preset")
        XCTAssertTrue(store.setHex("#00aa77"))
        XCTAssertEqual(store.theme, .custom)
        XCTAssertFalse(store.setHex("#zz0000"))
        XCTAssertEqual(store.hex, "#00aa77", "bad input changes nothing")
    }

    func testSystemAccent() {
        let store = AccentThemeStore(defaults: freshDefaults())
        store.setHex("#00aa77")
        store.usesSystemAccent = true
        XCTAssertEqual(store.theme, .system)
        XCTAssertEqual(store.hex, Color(nsColor: .controlAccentColor).hexString)
        store.usesSystemAccent = false
        XCTAssertEqual(store.theme, .custom, "turning it off goes back to the custom colour")
    }

    /// Labels on accent backgrounds: at least 4.5:1 for every preset and a spread of custom colours.
    func testLabelsOnAccentAreReadable() {
        var colours = AccentTheme.presets.map { Color(hex: $0.presetHex!)! }
        for v in stride(from: 0, through: 255, by: 17) {
            colours.append(Color(red: Double(v) / 255, green: Double(255 - v) / 255, blue: 0.5))
            colours.append(Color(white: Double(v) / 255))
        }
        for c in colours {
            XCTAssertGreaterThanOrEqual(Color.contrast(c, c.readableLabel), 4.5, c.hexString)
            XCTAssertGreaterThanOrEqual(Color.contrast(c, c.readableGlyph), 3, c.hexString)
        }
        XCTAssertEqual(Color(hex: "#5fd6c8")!.readableLabel, .black)
        XCTAssertEqual(Color(hex: "#ff453a")!.readableGlyph, .white)
    }
}
