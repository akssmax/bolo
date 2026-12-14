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
        case .languageStyle: "translate"
        case .dictionary: "book.closed"
        case .snippets: "chevron.left.forwardslash.chevron.right"
        case .history: "clock.arrow.circlepath"
        case .privacy: "lock.shield"
        case .about: "info.circle"
        }
    }
}

/// Settings window: a glass sidebar with eight sections and the privacy badge.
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
                Label {
                    Text(section.title)
                } icon: {
                    Image(systemName: section.icon).foregroundStyle(.primary)
                }
                .tag(section)
            }
            .listStyle(.sidebar)
            .safeAreaInset(edge: .bottom) {
                PrivacyBadge()
                    .padding(10)
            }
            .frame(minWidth: 220)
            .navigationSplitViewColumnWidth(min: 220, ideal: 220, max: 280)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            SettingsDetail(section: selection)
                .navigationTitle(selection.title)
                .toolbar(removing: .title)
                .toolbar(.hidden, for: .windowToolbar)
        }
        .frame(minWidth: 820, minHeight: 560)
    }
}

/// Picks the view for a section. The five "coming" sections are placeholders (see
/// PlaceholderSections.swift) — swap each for its real view here when it lands.
private struct SettingsDetail: View {
    let section: SettingsSection

    var body: some View {
        Group {
            switch section {
            case .general: SettingsPage(section) { GeneralSettingsView() }
            case .models: SettingsPage(section) { ModelsSettingsView() }
            case .history: HistorySettingsView()
            case .languageStyle: SettingsPage(section) { LanguageStylePlaceholderView() }
            case .dictionary: SettingsPage(section) { DictionaryPlaceholderView() }
            case .snippets: SettingsPage(section) { SnippetsPlaceholderView() }
            case .privacy: SettingsPage(section) { PrivacyPlaceholderView() }
            case .about: SettingsPage(section) { AboutPlaceholderView() }
            }
        }
        .background(GlassBackdrop())
    }
}

/// A scrolling section page: header, then cards, at a readable width.
struct SettingsPage<Content: View, Accessory: View>: View {
    let section: SettingsSection
    @ViewBuilder var accessory: Accessory
    @ViewBuilder var content: Content

    init(_ section: SettingsSection, @ViewBuilder accessory: () -> Accessory, @ViewBuilder content: () -> Content) {
        self.section = section
        self.accessory = accessory()
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: section.title, subtitle: section.subtitle) { accessory }
                content
            }
            .frame(maxWidth: 760, alignment: .leading)
            .padding(.horizontal, 32)
            .padding(.top, 8)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity)
        }
        .scrollContentBackground(.hidden)
    }
}

extension SettingsPage where Accessory == EmptyView {
    init(_ section: SettingsSection, @ViewBuilder content: () -> Content) {
        self.init(section, accessory: { EmptyView() }, content: content)
    }
}
