import SwiftData
import SwiftUI

/// The menu bar dropdown (matches design/project/Main.dc.html).
struct MenuView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \DictationRecord.date, order: .reverse) private var history: [DictationRecord]
    @State private var copiedID: PersistentIdentifier?

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 12) {
            header

            HStack {
                Text("Hold to talk")
                Spacer()
                HStack(spacing: 4) {
                    ForEach(model.hotkey.keyCaps, id: \.self) { KeyCap($0) }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .glassEffect(.regular, in: .rect(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 4) {
                Text("Language")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                SegmentedGlass(selection: $model.language, options: DictationLanguage.allCases) { $0.label }
            }

            Toggle(isOn: $model.aiCleanup) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Clean up with on-device AI")
                    Text(AICleaner.isAvailable ? "Apple Intelligence · English only" : "Apple Intelligence is off · rules only")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)
            .padding(.horizontal, 4)

            Divider()

            Text("Recent")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
            if history.isEmpty {
                Text("Nothing yet. Hold \(model.hotkey.keyCaps.joined(separator: " ")) and speak.")
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            } else {
                VStack(spacing: 0) {
                    ForEach(history.prefix(3)) { item in
                        Button {
                            model.copyToClipboard(item.cleanedText)
                            copiedID = item.persistentModelID
                        } label: {
                            HStack(spacing: 10) {
                                Text(item.cleanedText)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer(minLength: 8)
                                Text(copiedID == item.persistentModelID ? "Copied" : item.appName)
                                    .foregroundStyle(.secondary)
                                    .fixedSize()
                            }
                            .padding(.vertical, 6)
                            .padding(.horizontal, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Copy")
                    }
                }
            }

            Divider()

            if let memory = model.memoryLine {
                HStack {
                    Text("Memory")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(memory)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .font(.caption)
                .padding(.horizontal, 4)
                .help("Physical memory, as Activity Monitor shows it. Apple Speech runs in a system service outside Bolo.")
            }

            HStack {
                Button("Settings…") {
                    dismiss()
                    WindowManager.shared.showSettings()
                }
                .keyboardShortcut(",")
                Spacer()
                Button("Check for Updates…") {
                    dismiss()
                    Updater.shared.checkForUpdates()
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 4)
        }
        .font(.system(size: 13.5))
        .padding(16)
        .frame(width: 340)
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Bolo").font(.system(size: 16, weight: .bold))
                Text(model.statusLine)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            if model.micStatus != .granted || model.accessibilityStatus != .granted {
                Button("Set up") {
                    dismiss()
                    WindowManager.shared.showOnboarding()
                }
                .buttonStyle(.glassProminent)
            } else {
                HStack(spacing: 6) {
                    Circle().fill(.green).frame(width: 7, height: 7)
                    Text("Offline OK").font(.caption)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .glassEffect(.regular.tint(.green.opacity(0.25)), in: .capsule)
            }
        }
    }
}

struct KeyCap: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(size: 12.5, weight: .medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(.white.opacity(0.18), in: .rect(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.white.opacity(0.25)))
    }
}

/// A glass segmented control like the mockup's language picker.
struct SegmentedGlass<T: Hashable>: View {
    @Binding var selection: T
    let options: [T]
    let label: (T) -> String
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 6) {
            ForEach(options, id: \.self) { option in
                let selected = option == selection
                Button {
                    withAnimation(.snappy(duration: 0.2)) { selection = option }
                } label: {
                    Text(label(option))
                        .fontWeight(selected ? .semibold : .regular)
                        .foregroundStyle(selected ? Color.black.opacity(0.85) : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: 9)
                                    .fill(.white.opacity(0.92))
                                    .matchedGeometryEffect(id: "sel", in: ns)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(.white.opacity(0.1), in: .rect(cornerRadius: 12))
    }
}
