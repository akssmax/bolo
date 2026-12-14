import SwiftData
import SwiftUI

/// The menu bar dropdown (mockups: design/project/Main.dc.html and Menu-Variants.dc.html).
struct MenuView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \DictationRecord.date, order: .reverse) private var history: [DictationRecord]
    @State private var copiedID: PersistentIdentifier?

    private var needsPermission: Bool {
        model.micStatus != .granted || model.accessibilityStatus != .granted
    }

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 12) {
            header

            if needsPermission {
                permissionCard
            } else if let progress = model.parakeetProgress {
                downloadCard(progress)
            }

            HStack {
                Text("Hold to talk").font(.system(size: 13.5, weight: .medium))
                Spacer()
                KeyCaps(model.hotkey.keyCaps)
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 5) {
                Text("Language")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                SegmentedGlass(selection: $model.language, options: DictationLanguage.allCases) { $0.label }
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Clean up with on-device AI").font(.system(size: 13.5, weight: .medium))
                    Text(AICleaner.isAvailable ? "Apple Intelligence · English only" : "Apple Intelligence is off · rules only")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("Clean up with on-device AI", isOn: $model.aiCleanup)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            .padding(.horizontal, 4)

            Divider().padding(.horizontal, 4)

            recent

            Divider().padding(.horizontal, 4)

            if let memory = model.memoryLine {
                HStack {
                    Text("Memory")
                    Spacer()
                    Text(memory).monospacedDigit()
                }
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
                .help("Physical memory, as Activity Monitor shows it. Apple Speech runs in a system service outside Bolo.")
            }

            // Footer items. Extra items (e.g. "Check for Updates…") go between Settings and Quit.
            HStack(spacing: 14) {
                MenuTextButton("Settings…") {
                    dismiss()
                    WindowManager.shared.showSettings()
                }
                .keyboardShortcut(",")
                Spacer()
                MenuTextButton("Check for Updates…") {
                    dismiss()
                    Updater.shared.checkForUpdates()
                }
                Spacer()
                MenuTextButton("Quit") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            }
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
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            if needsPermission {
                StatusPill("Needs permission", tone: .warning, icon: "exclamationmark.triangle")
            } else if model.parakeetProgress != nil {
                StatusPill("Getting ready", tone: .info, icon: "arrow.down")
            } else {
                HStack(spacing: 6) {
                    Circle().fill(.green).frame(width: 7, height: 7)
                    Text("Offline OK").font(.system(size: 12, weight: .medium))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .glassEffect(.regular.tint(.green.opacity(0.25)), in: .capsule)
                .help("Speech and cleanup run on this Mac")
            }
        }
    }

    /// Menu-Variants: "When a permission is missing".
    private var permissionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(model.accessibilityStatus != .granted ? "Bolo can't type into apps yet" : "Bolo can't hear you yet")
                .font(.system(size: 13.5, weight: .semibold))
            Text(model.accessibilityStatus != .granted
                 ? "Accessibility is off, so text is copied to the clipboard instead."
                 : "Allow the microphone so Bolo can listen while you hold the key.")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 4) {
                permissionLine("Microphone", model.micStatus)
                permissionLine("Accessibility", model.accessibilityStatus)
            }
            .padding(.vertical, 2)
            Button {
                dismiss()
                WindowManager.shared.showOnboarding()
            } label: {
                Text("Set up").frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
        }
        .padding(14)
        .glassEffect(.regular.tint(Color.orange.opacity(0.08)), in: .rect(cornerRadius: 14))
    }

    private func permissionLine(_ name: String, _ status: Permissions.Status) -> some View {
        HStack {
            Text(name).font(.system(size: 12.5, weight: .medium))
            Spacer()
            Text(status.label)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(status == .granted ? Color.green : Color.orange)
        }
    }

    /// Menu-Variants: "While the first model downloads".
    private func downloadCard(_ progress: Double) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Downloading Parakeet v2").font(.system(size: 13.5, weight: .semibold))
                Spacer()
                Text(progress, format: .percent.precision(.fractionLength(0)))
                    .font(.system(size: 13, weight: .semibold).monospacedDigit())
            }
            ProgressView(value: progress).tint(.boloAccent)
            Text(model.parakeetStatus)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 14))
    }

    @ViewBuilder private var recent: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Recent")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
                .padding(.bottom, 2)
            if history.isEmpty {
                Text("Nothing yet. Hold \(model.hotkey.keyCaps.joined(separator: " ")) and speak.")
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 6)
            } else {
                ForEach(history.prefix(3)) { item in
                    RecentRow(text: item.cleanedText,
                              trailing: copiedID == item.persistentModelID ? "Copied" : item.appName) {
                        model.copyToClipboard(item.cleanedText)
                        copiedID = item.persistentModelID
                    }
                }
            }
        }
    }
}

/// A recent dictation; click to copy. Highlights on hover like a menu item.
private struct RecentRow: View {
    let text: String
    let trailing: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(text)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 8)
                Text(trailing)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 6)
            .background(hovering ? Color.primary.opacity(0.08) : .clear, in: .rect(cornerRadius: 7))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("Copy")
    }
}

/// Plain text button for the menu footer, with a hover highlight.
struct MenuTextButton: View {
    let title: String
    let action: () -> Void
    @State private var hovering = false

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(hovering ? Color.primary.opacity(0.08) : .clear, in: .rect(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
