import SwiftUI

// Placeholders for the five sections whose real views are still being integrated
// (Bolo/Personalization/**). Each is wired in SettingsDetail (SettingsView.swift); swap one
// line there per section when its view lands:
//
//   LanguageStylePlaceholderView → StylesSettingsView
//   DictionaryPlaceholderView    → DictionarySettingsView
//   SnippetsPlaceholderView      → SnippetsSettingsView
//   PrivacyPlaceholderView       → (privacy settings)
//   AboutPlaceholderView         → (about page)

struct LanguageStylePlaceholderView: View {
    var body: some View {
        ComingSoonCard(icon: SettingsSection.languageStyle.icon, items: [
            ("Spelling and phrasing", "US, UK or Indian English: “We'll organise the colour review. Budget: ₹2 lakh.”"),
            ("Hinglish default mode", "English, Hinglish or Auto, picked per app."),
            ("Per-app styles", "Formal in Mail, casual in Slack and WhatsApp, code in Cursor."),
        ])
    }
}

struct DictionaryPlaceholderView: View {
    var body: some View {
        ComingSoonCard(icon: SettingsSection.dictionary.icon, items: [
            ("Your words", "Names, brands and jargon Bolo should always spell right."),
            ("Learns from your fixes", "Correct a word once and Bolo remembers it."),
            ("Import and export", "A plain-text list you can keep anywhere."),
        ])
    }
}

struct SnippetsPlaceholderView: View {
    var body: some View {
        ComingSoonCard(icon: SettingsSection.snippets.icon, items: [
            ("Voice shortcuts", "Say “my address” and Bolo types the whole thing."),
            ("Templates", "Sign-offs, links and replies you use every day."),
        ])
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
