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

    func testDefaultIsBoloBlue() {
        let store = AccentThemeStore(defaults: freshDefaults())
        XCTAssertEqual(store.theme, .standard)
        XCTAssertEqual(store.color.hexString, AccentTheme.defaultHex)
    }

    func testChoiceIsSaved() {
        let defaults = freshDefaults()
        let store = AccentThemeStore(defaults: defaults)
        store.theme = .green
        XCTAssertEqual(AccentThemeStore(defaults: defaults).theme, .green)
        store.customColor.wrappedValue = Color(hex: "#123456")!
        let reloaded = AccentThemeStore(defaults: defaults)
        XCTAssertEqual(reloaded.theme, .custom)
        XCTAssertEqual(reloaded.color.hexString, "#123456")
    }

    func testEveryPresetIsAValidColour() {
        for theme in AccentTheme.allCases where theme != .custom {
            XCTAssertNotNil(Color(hex: theme.presetHex!), theme.label)
        }
    }
}
