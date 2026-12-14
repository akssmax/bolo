import SwiftUI
import XCTest
@testable import Bolo

/// Offscreen renders of the dictionary views, for review before they're placed in Settings.
/// The hosting window is never ordered on screen, so nothing takes focus. PNGs go to
/// $TMPDIR/bolo-renders.
@MainActor
final class DictionaryViewRenderTests: XCTestCase {
    private func render(_ view: some View, size: CGSize, name: String, dark: Bool = true) throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: "bolo-renders")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let rep = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: rep)
        try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: dir.appending(path: name))
        window.contentView = nil
        print("Rendered \(dir.appending(path: name).path)")
    }

    func testRenderDictionaryViews() throws {
        let dir = FileManager.default.temporaryDirectory
        let store = DictionaryStore(fileURL: dir.appending(path: "bolo-dict-\(UUID().uuidString).json"))
        _ = try store.add(phrase: "Kubernetes", soundsLike: ["cooper netties", "cuban eats"])
        _ = try store.add(phrase: "Zerodha", soundsLike: ["zero dha"])
        _ = try store.add(phrase: "FluidAudio")
        _ = try store.add(phrase: "lakh", soundsLike: ["lack"], source: .learned)
        try render(DictionarySettingsView(store: store).padding(), size: CGSize(width: 620, height: 520), name: "dictionary-settings.png")
        try render(TeachCorrectionView(learner: CorrectionLearner(store: store), heard: "cuban eats").padding(),
                   size: CGSize(width: 460, height: 240), name: "teach-correction.png")
    }

    func testRenderSettingsSections() throws {
        let model = AppModel.shared
        try render(DictionarySectionView().environment(model), size: CGSize(width: 680, height: 640), name: "settings-dictionary.png")
        let context = model.container.mainContext
        context.insert(DictationRecord(rawText: "deploy it on cuban eats tomorrow", cleanedText: "Deploy it on Cuban eats tomorrow.",
                                       appName: "Slack", appBundleID: "com.tinyspeck.slackmacgap", engine: "Parakeet v2", duration: 3))
        try render(HistorySettingsView().environment(model).modelContainer(model.container),
                   size: CGSize(width: 680, height: 640), name: "settings-history.png")
    }

    func testRenderAccentPicker() throws {
        let store = AccentTheme.store
        let saved = (store.theme, store.customHex)
        defer { store.theme = saved.0; store.customHex = saved.1 }
        for (theme, dark) in [(AccentTheme.blue, false), (.blue, true), (.teal, false), (.violet, true)] {
            store.theme = theme
            let page = Form {
                SettingsCard("Appearance") {
                    SettingsRow("Accent colour", icon: "paintpalette.fill") { AccentThemePicker() }
                    SettingsRow("Use system accent colour", icon: "macwindow", iconTint: .gray) {
                        Toggle("", isOn: .constant(false)).toggleStyle(.switch).labelsHidden()
                    }
                }
                SettingsCard("Preview") {
                    HStack {
                        Toggle("", isOn: .constant(true)).toggleStyle(.switch).labelsHidden()
                        Button("Add word") {}.boloProminentButton()
                        Link("A link", destination: URL(string: "https://example.com")!)
                        LevelMeter(levels: [0.2, 0.6, 0.9, 0.4, 0.7, 0.3, 0.5]).frame(width: 60, height: 34)
                    }
                }
            }
            .formStyle(.grouped)
            .boloTint()
            try render(page, size: CGSize(width: 620, height: 280),
                       name: "accent-\(theme.rawValue)-\(dark ? "dark" : "light").png", dark: dark)
        }
    }

    func testRenderPrivacyAboutModels() throws {
        let model = AppModel.shared
        for (name, view) in [("privacy", AnyView(SettingsPage { PrivacySettingsView() })),
                             ("about", AnyView(SettingsPage { AboutSettingsView() })),
                             ("models", AnyView(SettingsPage { ModelsSettingsView() }))] {
            try render(view.environment(model).modelContainer(model.container).boloTint(),
                       size: CGSize(width: 640, height: 900), name: "settings-\(name).png", dark: false)
        }
    }
}
