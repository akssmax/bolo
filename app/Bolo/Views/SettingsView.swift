import SwiftData
import SwiftUI

/// Settings window: General, Models, History.
struct SettingsView: View {
    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { GeneralSettings() }
            Tab("Models", systemImage: "cpu") { ModelSettings() }
            Tab("History", systemImage: "clock") { HistorySettings() }
        }
        .frame(minWidth: 640, minHeight: 460)
    }
}

private struct GeneralSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Form {
            Section("Dictation key") {
                Picker("Hold to talk", selection: $model.hotkey) {
                    ForEach(HotkeyChoice.allCases) { Text($0.label).tag($0) }
                }
                Text("Hold to dictate, let go to type. Double-tap for hands-free, then tap once to stop. Hold and press Space to switch to hands-free. Esc cancels.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if model.hotkey == .fn {
                    HStack {
                        Text("Set System Settings › Keyboard › “Press 🌐 key to” to “Do Nothing”.")
                            .font(.caption)
                        Spacer()
                        Button("Open") { Permissions.openKeyboardSettings() }
                    }
                }
            }
            Section("Language") {
                Picker("Language", selection: $model.language) {
                    ForEach(DictationLanguage.allCases) { Text($0.label).tag($0) }
                }
                Picker("Apple Speech accent", selection: $model.accent) {
                    ForEach(AppleAccent.allCases) { Text($0.label).tag($0) }
                }
                Text("Hinglish uses Apple Speech (English, India) for now and is never translated. A dedicated Hinglish model is planned.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Live text") {
                Toggle("Show words in the pill while you speak", isOn: $model.livePreview)
                Text("A preview from Apple Speech. With Parakeet, Apple Speech runs alongside just for the preview, and Parakeet still writes the final text. What gets typed is the cleaned version.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Cleanup") {
                Toggle("Clean up with on-device AI (English)", isOn: $model.aiCleanup)
                Text("Fillers (um, uh, you know, matlab, yaar), “scratch that” and “no, I meant …” are always handled by rules. The AI pass uses Apple Intelligence on this Mac and is skipped for Hinglish.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Permissions") {
                LabeledContent("Microphone", value: model.micStatus.label)
                LabeledContent("Accessibility", value: model.accessibilityStatus.label)
                Button("Open setup…") { WindowManager.shared.showOnboarding() }
            }
        }
        .formStyle(.grouped)
    }
}

private struct ModelSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Form {
            Section("Speech recognition") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Apple Speech · \(model.accent.label)").fontWeight(.semibold)
                        Text("Built into macOS 26. No download.").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    StatusBadge(text: model.appleReady ? "Ready" : model.appleStatus, ok: model.appleReady)
                }
                ParakeetRow()
                if model.parakeetReady {
                    Picker("English engine", selection: $model.englishEngine) {
                        ForEach(SpeechEngine.allCases) { Text($0.label).tag($0) }
                    }
                    Button("Delete Parakeet model", role: .destructive) { model.deleteParakeet() }
                }
            }
            Section("Memory") {
                LabeledContent("Bolo, total", value: model.appMemory.map(MemoryUsage.format) ?? "–")
                LabeledContent("Parakeet v2 model", value: model.parakeetMemory.map { "~" + MemoryUsage.format($0) } ?? (model.parakeetReady ? "–" : "Not loaded"))
                LabeledContent("Apple speech service", value: model.appleServiceMemory > 0 ? MemoryUsage.format(model.appleServiceMemory) : "Idle")
                Text("Physical memory, as Activity Monitor's Memory column shows it. Parakeet runs inside Bolo, mostly on the Neural Engine. Apple Speech runs in a macOS service (localspeechrecognition) that other apps can share. Updates every second.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Cleanup engine") {
                LabeledContent("Apple Foundation Models", value: AICleaner.isAvailable ? "Available" : "Not available")
                Text("Models download from Hugging Face once, then work offline. Speech and cleanup never leave your Mac.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

private struct HistorySettings: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Query(sort: \DictationRecord.date, order: .reverse) private var records: [DictationRecord]
    @State private var showRaw = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Toggle("Show what you said", isOn: $showRaw)
                Spacer()
                Text("\(records.count) dictations, stored only on this Mac")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Clear all", role: .destructive) {
                    try? context.delete(model: DictationRecord.self)
                    try? context.save()
                }
                .disabled(records.isEmpty)
            }
            .padding(12)
            List(records) { record in
                VStack(alignment: .leading, spacing: 4) {
                    Text(record.cleanedText).textSelection(.enabled)
                    if showRaw, record.rawText != record.cleanedText {
                        Text("Said: \(record.rawText)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                    HStack(spacing: 6) {
                        Text(record.appName)
                        Text("·")
                        Text(record.date, format: .dateTime.day().month().hour().minute())
                        Text("·")
                        Text(record.engine)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                .contextMenu {
                    Button("Copy") { model.copyToClipboard(record.cleanedText) }
                    Button("Delete", role: .destructive) {
                        context.delete(record)
                        try? context.save()
                    }
                }
            }
        }
    }
}
