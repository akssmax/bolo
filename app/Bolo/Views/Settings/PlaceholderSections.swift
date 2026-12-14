import SwiftUI

// Placeholders for the five sections whose real views are still being integrated
// (Bolo/Personalization/**). Each is wired in SettingsDetail (SettingsView.swift); swap one
// line there per section when its view lands:
//
//   PrivacyPlaceholderView       → (privacy settings)
//   AboutPlaceholderView         → (about page)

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

struct PrivacyPlaceholderView: View {
    var body: some View {
        SettingsCard {
            SettingsRow("Nothing leaves your Mac", icon: "lock.fill", iconTint: .boloOrange) {
                EmptyView()
            }
            ForEach(["Speech recognised on this Mac", "Cleanup on this Mac", "No account, no cloud", "Works offline"], id: \.self) {
                Label($0, systemImage: "checkmark").foregroundStyle(.secondary)
            }
        }
        ComingSoonCard(icon: SettingsSection.privacy.icon, items: [
            ("Keep history for", "Choose how long dictations stay on this Mac."),
            ("Delete all history", "For now, use Clear all in History."),
            ("Screen context", "Off by default. Reads words near your cursor so names come out right."),
        ])
    }
}

struct AboutPlaceholderView: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? ""
        return build.isEmpty ? short : "\(short) (\(build))"
    }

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
                    Text("Version \(version) preview").foregroundStyle(.secondary)
                }
                Text("Free, open-source dictation for Mac. Speech and cleanup run on your Mac.")
                    .foregroundStyle(.secondary)
            }
          }
          .padding(.vertical, 4)
        }
        ComingSoonCard(icon: SettingsSection.about.icon, items: [
            ("Licence and source", "Links to the code and how to report an issue."),
            ("Built with", "FluidAudio, Parakeet, Apple Speech and Foundation Models, with their licences."),
        ])
        SettingsCard("US and UK spelling list") {
            Text(SpellingVariants.licenseNotice)
                .font(.caption)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// "Coming in the next build", with a short list of what the section will hold.
struct ComingSoonCard: View {
    let icon: String
    let items: [(String, String)]

    var body: some View {
        SettingsCard {
            SettingsRow("Coming in the next build", subtitle: "Here's what this section will hold.",
                        icon: icon, iconTint: .boloOrange) {
                StatusPill("Coming soon", tone: .brand)
            }
            ForEach(items, id: \.0) { item in
                SettingsRow(item.0, subtitle: item.1)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
