import SwiftUI

/// Settings › General (mockup: Settings.dc.html). Same controls and bindings as before,
/// in a grouped Form.
struct GeneralSettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        SettingsCard("Shortcuts", footer: "Hold to dictate, let go to type. Double-tap for hands-free, then tap once to stop. Hold and press Space to switch to hands-free. Esc cancels.") {
            SettingsRow("Dictation key", subtitle: "The key you hold to talk.") {
                Picker("Dictation key", selection: $model.hotkey) {
                    ForEach(HotkeyChoice.allCases) { Text($0.label).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
            SettingsRow("Talk", subtitle: "Hold to dictate, let go to insert.") {
                KeyCaps(model.hotkey.keyCaps)
            }
            SettingsRow("Hands-free", subtitle: "Double-tap, or hold and press Space. Tap again to stop.") {
                KeyCaps(model.hotkey.keyCaps + ["Space"])
            }
            SettingsRow("Cancel", subtitle: "Throws the recording away.") {
                KeyCaps(["esc"])
            }
            if model.hotkey == .fn {
                SettingsRow("Globe key", subtitle: "Set System Settings › Keyboard › “Press 🌐 key to” to “Do Nothing”.") {
                    Button("Open") { Permissions.openKeyboardSettings() }
                }
            }
        }

        SettingsCard("Language", footer: "Hinglish uses Apple Speech (English, India) for now and is never translated. A dedicated Hinglish model is planned.") {
            SettingsRow("Language", subtitle: "Auto picks per app.", icon: "character.bubble") {
                Picker("Language", selection: $model.language) {
                    ForEach(DictationLanguage.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            SettingsRow("Apple Speech accent", icon: "waveform", iconTint: .indigo) {
                Picker("Apple Speech accent", selection: $model.accent) {
                    ForEach(AppleAccent.allCases) { Text($0.label).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
        }

        SettingsCard("Live text and cleanup") {
            SettingsRow("Show words in the pill while you speak",
                        subtitle: "A preview from Apple Speech. With Parakeet, Apple Speech runs alongside just for the preview, and Parakeet still writes the final text. What gets typed is the cleaned version.",
                        icon: "text.word.spacing", iconTint: .teal) {
                Toggle("Show words in the pill while you speak", isOn: $model.livePreview)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            SettingsRow("Cleanup",
                        subtitle: "None types what you said. Light removes fillers and fixes punctuation. Medium also tightens the wording.",
                        icon: "wand.and.stars", iconTint: .orange) {
                Picker("Cleanup", selection: $model.cleanupLevel) {
                    ForEach(CleanupLevel.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            SettingsRow("Clean up with on-device AI (English)",
                        subtitle: "Fillers (um, uh, you know, matlab, yaar), “scratch that” and “no, I meant …” are always handled by rules. The AI pass uses Apple Intelligence on this Mac and is skipped for Hinglish.",
                        icon: "sparkles", iconTint: .purple) {
                Toggle("Clean up with on-device AI (English)", isOn: $model.aiCleanup)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
        }

        SettingsCard("Appearance", footer: "Used for switches, buttons, highlights and the pill's waveform. Type a hex value or click the rainbow for any colour.") {
            SettingsRow("Accent colour", icon: "paintpalette.fill", iconTint: .boloAccent) {
                AccentThemePicker()
            }
            SettingsRow("Use system accent colour", subtitle: "Follow the colour chosen in System Settings › Appearance.",
                        icon: "macwindow", iconTint: .gray) {
                Toggle("Use system accent colour", isOn: Bindable(AccentTheme.store).usesSystemAccent)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
        }

        SettingsCard("Permissions") {
            SettingsRow("Microphone", subtitle: "Only listens while you hold the key.", icon: "mic.fill", iconTint: .red) {
                StatusBadge(text: model.micStatus.label, ok: model.micStatus == .granted)
            }
            SettingsRow("Accessibility", subtitle: "Notices the key and types into the app you're in.", icon: "accessibility", iconTint: .blue) {
                StatusBadge(text: model.accessibilityStatus.label, ok: model.accessibilityStatus == .granted)
            }
            SettingsRow("Setup", subtitle: "Permissions, speech model and a quick test.", icon: "checklist", iconTint: .gray) {
                Button("Open setup…") { WindowManager.shared.showOnboarding() }
            }
        }
    }
}
