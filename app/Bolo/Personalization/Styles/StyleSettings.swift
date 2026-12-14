import Foundation
import Observation

extension AppCategory: CodingKeyRepresentable {}

/// One row of the per-app table in Settings › Language & style.
struct AppStyleOverride: Codable, Identifiable, Hashable, Sendable {
    var bundleID: String
    var name: String
    /// English, Hinglish or Auto for this app. `nil` follows the default mode.
    var mode: DictationLanguage?
    /// `nil` follows the app's category.
    var style: Style?

    var id: String { bundleID }
}

/// Everything the style rules need for one dictation.
struct ResolvedStyle: Equatable, Sendable {
    var style: Style
    var category: AppCategory
    var variant: EnglishVariant
    /// The language for this app, if it overrides the global setting.
    var mode: DictationLanguage?
    var lowercaseVeryCasual: Bool
}

/// The Language & style settings: English variant, Hinglish, a style per category and per-app overrides.
struct StyleSettings: Codable, Equatable, Sendable {
    var variant: EnglishVariant
    /// The mockup's Hinglish switch. Off: apps set to Hinglish or Auto dictate in English.
    var hinglishEnabled: Bool
    var categoryStyles: [AppCategory: Style]
    var apps: [AppStyleOverride]
    /// Very casual starts personal messages in lower case.
    var lowercaseVeryCasual: Bool

    static let defaultApps: [AppStyleOverride] = [
        AppStyleOverride(bundleID: "com.apple.mail", name: "Mail", mode: .english, style: .formal),
        AppStyleOverride(bundleID: "com.tinyspeck.slackmacgap", name: "Slack", mode: .english, style: .casual),
        AppStyleOverride(bundleID: "net.whatsapp.WhatsApp", name: "WhatsApp", mode: .hinglish, style: .casual),
        AppStyleOverride(bundleID: "com.todesktop.230313mzl4w4u92", name: "Cursor", mode: .english, style: .code),
        AppStyleOverride(bundleID: "com.apple.Notes", name: "Notes", mode: .auto, style: .casual),
    ]

    init(variant: EnglishVariant = .systemDefault,
         hinglishEnabled: Bool = true,
         categoryStyles: [AppCategory: Style] = [:],
         apps: [AppStyleOverride] = StyleSettings.defaultApps,
         lowercaseVeryCasual: Bool = true) {
        self.variant = variant
        self.hinglishEnabled = hinglishEnabled
        self.categoryStyles = categoryStyles
        self.apps = apps
        self.lowercaseVeryCasual = lowercaseVeryCasual
    }

    // MARK: - Lookups

    func style(for category: AppCategory) -> Style {
        categoryStyles[category] ?? category.defaultStyle
    }

    func override(for bundleID: String?) -> AppStyleOverride? {
        guard let bundleID else { return nil }
        return apps.first { $0.bundleID.caseInsensitiveCompare(bundleID) == .orderedSame }
    }

    /// The style for a dictation into this app: its row in the per-app table if it has one, otherwise
    /// the style for its category (AI apps default to `.raw`, code to `.code`).
    func resolve(bundleID: String?, category: AppCategory) -> ResolvedStyle {
        let row = override(for: bundleID)
        let style = row?.style ?? style(for: category)
        var mode = row?.mode
        if !hinglishEnabled, mode == .hinglish || mode == .auto { mode = .english }
        return ResolvedStyle(style: style, category: category, variant: variant, mode: mode,
                             lowercaseVeryCasual: lowercaseVeryCasual)
    }

    /// The language to dictate in, given the global setting from the menu.
    func language(for bundleID: String?, default global: DictationLanguage) -> DictationLanguage {
        let mode = override(for: bundleID)?.mode ?? global
        return !hinglishEnabled && mode != .english ? .english : mode
    }

    // MARK: - Editing

    mutating func setStyle(_ style: Style?, for category: AppCategory) {
        categoryStyles[category] = style == category.defaultStyle ? nil : style
    }

    /// Adds an app row (or returns quietly if it's there already).
    mutating func addApp(bundleID: String, name: String, mode: DictationLanguage? = nil, style: Style? = nil) {
        guard override(for: bundleID) == nil else { return }
        apps.append(AppStyleOverride(bundleID: bundleID, name: name, mode: mode, style: style))
    }

    mutating func removeApp(bundleID: String) {
        apps.removeAll { $0.bundleID.caseInsensitiveCompare(bundleID) == .orderedSame }
    }

    mutating func update(_ row: AppStyleOverride) {
        guard let i = apps.firstIndex(where: { $0.bundleID == row.bundleID }) else { return }
        apps[i] = row
    }

    // Lenient decoding so settings from older versions still load.
    private enum CodingKeys: String, CodingKey {
        case variant, hinglishEnabled, categoryStyles, apps, lowercaseVeryCasual
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        variant = (try? c.decodeIfPresent(EnglishVariant.self, forKey: .variant)) ?? .systemDefault
        hinglishEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .hinglishEnabled)) ?? true
        categoryStyles = (try? c.decodeIfPresent([AppCategory: Style].self, forKey: .categoryStyles)) ?? [:]
        apps = (try? c.decodeIfPresent([AppStyleOverride].self, forKey: .apps)) ?? StyleSettings.defaultApps
        lowercaseVeryCasual = (try? c.decodeIfPresent(Bool.self, forKey: .lowercaseVeryCasual)) ?? true
    }
}

/// Saves `StyleSettings` as JSON in `~/Library/Application Support/Bolo/styles.json`.
@MainActor
@Observable
final class StyleSettingsStore {
    var settings: StyleSettings {
        didSet { if settings != oldValue { save() } }
    }

    @ObservationIgnored let fileURL: URL

    nonisolated static var defaultURL: URL {
        URL.applicationSupportDirectory
            .appending(path: "Bolo", directoryHint: .isDirectory)
            .appending(path: "styles.json")
    }

    init(fileURL: URL = StyleSettingsStore.defaultURL) {
        self.fileURL = fileURL
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(StyleSettings.self, from: data) {
            settings = decoded
        } else {
            settings = StyleSettings()
        }
    }

    /// Shortcut for the dictation loop.
    func resolve(for context: AppContext) -> ResolvedStyle {
        settings.resolve(bundleID: context.bundleID, category: context.category)
    }

    func reset() {
        settings = StyleSettings()
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(settings).write(to: fileURL, options: [.atomic])
        } catch {
            assertionFailure("Couldn't save style settings: \(error)")
        }
    }
}
