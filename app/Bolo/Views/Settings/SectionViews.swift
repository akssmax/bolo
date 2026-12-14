import SwiftData
import SwiftUI

/// Settings › Language & style: the styles module's own grouped Form.
struct LanguageStyleSectionView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        StylesSettingsView(store: model.styles, defaultMode: $model.language)
    }
}

/// Settings › Snippets.
struct SnippetsSectionView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        SnippetsSettingsView(store: model.snippets, showsTitle: false)
    }
}

enum BoloLinks {
    static let website = URL(string: "https://bolo.akshaysaini.xyz")!
    static let privacy = URL(string: "https://bolo.akshaysaini.xyz/privacy")!
    static let credits = URL(string: "https://bolo.akshaysaini.xyz/credits")!
    static let source = URL(string: "https://github.com/akssmax/bolo")!
    static let issues = URL(string: "https://github.com/akssmax/bolo/issues")!
}

/// Settings › Privacy: what runs where, what's stored where, and deleting history.
struct PrivacySettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Query private var records: [DictationRecord]
    @State private var confirmDelete = false

    private var folder: URL { URL.applicationSupportDirectory.appending(path: "Bolo", directoryHint: .isDirectory) }

    var body: some View {
        SettingsCard("On this Mac", footer: "Bolo has no account, no analytics and sends no crash reports.") {
            SettingsRow("Speech is recognised on this Mac", subtitle: "Parakeet runs inside Bolo; Apple Speech runs in a macOS service.",
                        icon: "waveform", iconTint: .blue) { check }
            SettingsRow("Cleanup runs on this Mac", subtitle: "Rules, plus Apple's on-device model for English when Apple Intelligence is on. Hinglish uses rules only.",
                        icon: "sparkles", iconTint: .purple) { check }
            SettingsRow("The network is used only for", subtitle: "Model downloads you start (Parakeet, the dictionary model) and checking for Bolo updates. Nothing you say or type is sent.",
                        icon: "network", iconTint: .gray) { EmptyView() }
        }

        SettingsCard("What's stored", footer: "All in your Library, readable only by you. Settings are in Bolo's preferences.") {
            ValueRow(title: "History (\(records.count) dictations)", value: "History.store", icon: "clock.arrow.circlepath", iconTint: .gray)
            ValueRow(title: "Dictionary", value: "Dictionary.json", icon: "book.closed", iconTint: .gray)
            ValueRow(title: "Snippets", value: "snippets.json", icon: "text.badge.plus", iconTint: .gray)
            ValueRow(title: "Language & style", value: "styles.json", icon: "textformat", iconTint: .gray)
            SettingsRow("~/Library/Application Support/Bolo", icon: "folder", iconTint: .gray) {
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([folder]) }
            }
        }

        SettingsCard("History") {
            SettingsRow("Delete all history", subtitle: "Removes every saved dictation from this Mac. Your dictionary and snippets stay.",
                        icon: "trash", iconTint: .red) {
                Button("Delete All…", role: .destructive) { confirmDelete = true }
                    .disabled(records.isEmpty)
            }
        }
        .confirmationDialog("Delete all \(records.count) dictations?", isPresented: $confirmDelete) {
            Button("Delete All", role: .destructive) {
                try? context.delete(model: DictationRecord.self)
                try? context.save()
            }
        } message: {
            Text("This can't be undone.")
        }

        SettingsCard {
            SettingsRow("Privacy policy", icon: "hand.raised.fill", iconTint: .blue) {
                Link("bolo.akshaysaini.xyz/privacy", destination: BoloLinks.privacy)
            }
        }
    }

    private var check: some View {
        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityLabel("Yes")
    }
}

/// Settings › About: version, updates, links and licences.
struct AboutSettingsView: View {
    @State private var showSpellingNotice = false

    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? ""
        return build.isEmpty || build == short ? short : "\(short) (\(build))"
    }

    static let credits: [(name: String, what: String, licence: String)] = [
        ("Bolo", "This app", "MIT"),
        ("Parakeet TDT 0.6B v2", "NVIDIA's English speech model", "CC-BY-4.0"),
        ("FluidAudio", "Runs Parakeet on the Neural Engine", "Apache 2.0"),
        ("Sparkle", "Updates", "MIT"),
        ("Apple Speech, Foundation Models", "Built into macOS", "Apple"),
        ("VarCon (SCOWL)", "US/UK spelling list", "See notice"),
    ]

    var body: some View {
        Section {
            HStack(spacing: 16) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 72, height: 72)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("Bolo").font(.system(size: 22, weight: .bold))
                        Text("Version \(Self.version)").foregroundStyle(.secondary)
                    }
                    Text("Free, open-source dictation for Mac. Speech and cleanup run on your Mac.")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }

        SettingsCard("Updates", footer: "Bolo checks bolo.akshaysaini.xyz for new versions. Updates are signed and checked before they install.") {
            SettingsRow("Check for updates", icon: "arrow.triangle.2.circlepath", iconTint: .green) {
                Button("Check Now") { Updater.shared.checkForUpdates() }
            }
        }

        SettingsCard("Links") {
            SettingsRow("Source code", icon: "chevron.left.forwardslash.chevron.right", iconTint: .gray) {
                Link("github.com/akssmax/bolo", destination: BoloLinks.source)
            }
            SettingsRow("Report an issue", icon: "exclamationmark.bubble", iconTint: .orange) {
                Link("GitHub Issues", destination: BoloLinks.issues)
            }
            SettingsRow("Website", icon: "globe", iconTint: .blue) {
                Link("bolo.akshaysaini.xyz", destination: BoloLinks.website)
            }
        }

        SettingsCard("Licences and credits", footer: "Full texts: bolo.akshaysaini.xyz/credits") {
            ForEach(Self.credits, id: \.name) { item in
                SettingsRow(item.name, subtitle: item.what) {
                    Text(item.licence).foregroundStyle(.secondary)
                }
            }
            DisclosureGroup("US/UK spelling list notice", isExpanded: $showSpellingNotice) {
                Text(SpellingVariants.licenseNotice)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
