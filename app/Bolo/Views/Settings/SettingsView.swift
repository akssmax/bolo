import SwiftData
import SwiftUI

/// The eight Settings sections, in sidebar order (mockups: design/project/Settings*.dc.html).
enum SettingsSection: String, CaseIterable, Identifiable {
    case general, models, languageStyle, dictionary, snippets, history, privacy, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .models: "Models"
        case .languageStyle: "Language & style"
        case .dictionary: "Dictionary"
        case .snippets: "Snippets"
        case .history: "History"
        case .privacy: "Privacy"
        case .about: "About"
        }
    }

    var subtitle: String {
        switch self {
        case .general: "Your shortcut, microphone and how Bolo starts."
        case .models: "What turns your voice into text, and what tidies it up."
        case .languageStyle: "How your words should read once they're typed."
        case .dictionary: "Names and words Bolo should always get right."
        case .snippets: "Say a short cue, get a longer block of text."
        case .history: "What you said, and what Bolo typed. Only on this Mac."
        case .privacy: "What Bolo keeps, and for how long."
        case .about: "Made in the open, for how India actually talks."
        }
    }

    var icon: String {
        switch self {
        case .general: "gearshape"
        case .models: "square.3.layers.3d"
        case .languageStyle: "character.bubble"
        case .dictionary: "book.closed"
        case .snippets: "chevron.left.forwardslash.chevron.right"
        case .history: "clock.arrow.circlepath"
        case .privacy: "lock.shield"
        case .about: "info.circle"
        }
    }
}

/// Settings window: the system sidebar (NavigationSplitView + List(.sidebar)) with eight
/// sections and a quiet privacy footer; each section is a grouped Form, titled in the toolbar
/// like System Settings.
struct SettingsView: View {
    @State private var selection: SettingsSection = Self.initialSection

    private static var initialSection: SettingsSection {
        #if DEBUG
        // Screenshot harness: BOLO_SETTINGS_SECTION=models opens that section.
        if let raw = ProcessInfo.processInfo.environment["BOLO_SETTINGS_SECTION"],
           let section = SettingsSection(rawValue: raw) { return section }
        #endif
        return .general
    }

    var body: some View {
        NavigationSplitView {
            List(SettingsSection.allCases, selection: Binding($selection)) { section in
                Label(section.title, systemImage: section.icon)
                    .tag(section)
            }
            .listStyle(.sidebar)
            .safeAreaInset(edge: .bottom) { PrivacyFooter() }
            .frame(minWidth: 210)
            .navigationSplitViewColumnWidth(min: 210, ideal: 215)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            SettingsDetail(section: selection)
                .navigationTitle(selection.title)
                .navigationSubtitle(selection.subtitle)
        }
        .frame(minWidth: 760, minHeight: 560)
    }
}

/// Picks the view for a section. The five "coming" sections are placeholders (see
/// PlaceholderSections.swift) — swap each for its real view here when it lands.
private struct SettingsDetail: View {
    let section: SettingsSection

    var body: some View {
        switch section {
        case .general: SettingsPage { GeneralSettingsView() }
        case .models: SettingsPage { ModelsSettingsView() }
        case .history: HistorySettingsView()
        case .languageStyle: SettingsPage { LanguageStylePlaceholderView() }
        case .dictionary: SettingsPage { DictionaryPlaceholderView() }
        case .snippets: SettingsPage { SnippetsPlaceholderView() }
        case .privacy: SettingsPage { PrivacyPlaceholderView() }
        case .about: SettingsPage { AboutPlaceholderView() }
        }
    }
}

/// A section page: a grouped Form, the native macOS settings look. Put `SettingsCard`s in it.
struct SettingsPage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        Form { content }
            .formStyle(.grouped)
    }
}

/// "Nothing leaves your Mac", small and quiet at the foot of the sidebar.
private struct PrivacyFooter: View {
    var body: some View {
        Label("Nothing leaves your Mac", systemImage: "lock.fill")
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .help("Speech and cleanup run on this Mac. Nothing is uploaded.")
            .accessibilityElement(children: .combine)
    }
}
