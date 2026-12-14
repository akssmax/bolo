import SwiftUI

/// Settings › Models (mockup: Settings-Models.dc.html).
struct ModelsSettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        SettingsCard("Speech recognition") {
            ParakeetRow()
            AppleSpeechCard()
            ModelCard(name: "Bolo Hinglish",
                      detail: "Our own Roman-script model: “kya scene hai”. Until then Hinglish uses Apple Speech (English, India).",
                      icon: "sparkles",
                      pills: [("Coming soon", .brand)],
                      size: "—") {
                Text("In training").font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }

        SettingsCard("Which model runs when") {
            SettingsRow("English", subtitle: model.parakeetReady ? nil : "Download Parakeet to choose.", icon: "textformat", iconTint: .blue) {
                if model.parakeetReady {
                    Picker("English engine", selection: $model.englishEngine) {
                        ForEach(SpeechEngine.allCases) { Text($0.label).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                } else {
                    Text("Apple Speech").foregroundStyle(.secondary)
                }
            }
            SettingsRow("Hinglish", icon: "character.bubble", iconTint: .orange) {
                Text("Apple Speech · English (India)").foregroundStyle(.secondary)
            }
        }

        SettingsCard("Cleanup", footer: "Models download from Hugging Face once, then work offline. Speech and cleanup never leave your Mac.") {
            SettingsRow("Apple Foundation Models", subtitle: "Apple's on-device model. No download.", icon: "sparkles", iconTint: .purple) {
                StatusPill(AICleaner.isAvailable ? "Available" : "Not available", tone: AICleaner.isAvailable ? .good : .warning)
            }
        }

        SettingsCard("Memory", footer: "Physical memory, as Activity Monitor's Memory column shows it. Parakeet runs inside Bolo, mostly on the Neural Engine. Apple Speech runs in a macOS service (localspeechrecognition) that other apps can share. Updates every second.") {
            ValueRow(title: "Bolo, total", value: model.appMemory.map(MemoryUsage.format) ?? "–", icon: "memorychip", iconTint: .gray)
            ValueRow(title: "Parakeet v2 model",
                     value: model.parakeetMemory.map { "~" + MemoryUsage.format($0) } ?? (model.parakeetReady ? "–" : "Not loaded"),
                     icon: "square.3.layers.3d", iconTint: .gray)
            ValueRow(title: "Apple speech service",
                     value: model.appleServiceMemory > 0 ? MemoryUsage.format(model.appleServiceMemory) : "Idle",
                     icon: "mic.fill", iconTint: .gray)
        }
    }
}
