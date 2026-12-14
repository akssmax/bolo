import SwiftUI

/// Settings › Models (mockup: Settings-Models.dc.html).
struct ModelsSettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 8) {
            CardLabel("Speech recognition")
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
            SettingsRow("English", subtitle: model.parakeetReady ? nil : "Download Parakeet to choose.", icon: "textformat") {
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
            SettingsRow("Hinglish", icon: "character.bubble") {
                Text("Apple Speech · English (India)").foregroundStyle(.secondary)
            }
        }

        SettingsCard("Cleanup", footer: "Models download from Hugging Face once, then work offline. Speech and cleanup never leave your Mac.") {
            SettingsRow("Apple Foundation Models", subtitle: "Apple's on-device model. No download.", icon: "sparkles") {
                StatusPill(AICleaner.isAvailable ? "Available" : "Not available", tone: AICleaner.isAvailable ? .good : .warning)
            }
        }

        SettingsCard("Memory", footer: "Physical memory, as Activity Monitor's Memory column shows it. Parakeet runs inside Bolo, mostly on the Neural Engine. Apple Speech runs in a macOS service (localspeechrecognition) that other apps can share. Updates every second.") {
            ValueRow(title: "Bolo, total", value: model.appMemory.map(MemoryUsage.format) ?? "–", icon: "memorychip")
            ValueRow(title: "Parakeet v2 model",
                     value: model.parakeetMemory.map { "~" + MemoryUsage.format($0) } ?? (model.parakeetReady ? "–" : "Not loaded"),
                     icon: "square.3.layers.3d")
            ValueRow(title: "Apple speech service",
                     value: model.appleServiceMemory > 0 ? MemoryUsage.format(model.appleServiceMemory) : "Idle",
                     icon: "mic")
        }
    }
}
