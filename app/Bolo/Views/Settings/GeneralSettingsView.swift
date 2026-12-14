import SwiftUI

/// Settings › General (mockup: Settings.dc.html). Same controls and bindings as before,
/// in glass cards.
struct GeneralSettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        SettingsCard("Shortcuts", footer: "Hold to dictate, let go to type. Double-tap for hands-free, then tap once to stop. Hold and press Space to switch to hands-free. Esc cancels.") {
            SettingsRow("Dictation key", subtitle: "The key you hold to talk.", icon: "keyboard") {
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
                SettingsRow("Globe key", subtitle: "Set System Settings › Keyboard › “Press 🌐 key to” to “Do Nothing”.",
                            icon: "globe", iconTint: .orange) {
                    Button("Open") { Permissions.openKeyboardSettings() }
                        .buttonStyle(.glass)
                }
            }
        }

        SettingsCard("Language", footer: "Hinglish uses Apple Speech (English, India) for now and is never translated. A dedicated Hinglish model is planned.") {
            SettingsRow("Language", subtitle: "Auto picks per app.", icon: "character.bubble") {
                SegmentedGlass(selection: $model.language, options: DictationLanguage.allCases, compact: true) { $0.label }
            }
            SettingsRow("Apple Speech accent", icon: "waveform") {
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
                        icon: "text.word.spacing") {
                Toggle("Show words in the pill while you speak", isOn: $model.livePreview)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            SettingsRow("Clean up with on-device AI (English)",
                        subtitle: "Fillers (um, uh, you know, matlab, yaar), “scratch that” and “no, I meant …” are always handled by rules. The AI pass uses Apple Intelligence on this Mac and is skipped for Hinglish.",
                        icon: "sparkles") {
                Toggle("Clean up with on-device AI (English)", isOn: $model.aiCleanup)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
        }

        SettingsCard("Permissions") {
            SettingsRow("Microphone", subtitle: "Only listens while you hold the key.", icon: "mic") {
                StatusBadge(text: model.micStatus.label, ok: model.micStatus == .granted)
            }
            SettingsRow("Accessibility", subtitle: "Notices the key and types into the app you're in.", icon: "accessibility") {
                StatusBadge(text: model.accessibilityStatus.label, ok: model.accessibilityStatus == .granted)
            }
            SettingsRow("Setup", subtitle: "Permissions, speech model and a quick test.", icon: "checklist") {
                Button("Open setup…") { WindowManager.shared.showOnboarding() }
                    .buttonStyle(.glass)
            }
        }
    }
}
