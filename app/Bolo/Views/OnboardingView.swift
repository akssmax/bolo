import SwiftUI

/// First-run setup (matches design/project/Onboarding.dc.html): permissions, model, try it.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var testText = ""
    @FocusState private var testFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Set up Bolo").font(.system(size: 26, weight: .bold))
                    Text("Three quick steps. Everything runs on this Mac, and nothing you say is uploaded.")
                        .foregroundStyle(.secondary)
                }

                section("1 · Permissions", subtitle: "Let Bolo hear you and type for you") {
                    PermissionRow(title: "Microphone",
                                  detail: "Only listens while you hold \(model.hotkey.keyCaps.joined(separator: " ")).",
                                  status: model.micStatus) {
                        if model.micStatus == .notAsked {
                            Task { _ = await Permissions.requestMicrophone(); model.refreshPermissions() }
                        } else {
                            Permissions.openMicrophoneSettings()
                        }
                    }
                    PermissionRow(title: "Accessibility",
                                  detail: "Notices the dictation key and types the words into whatever app you're in.",
                                  status: model.accessibilityStatus) {
                        Permissions.promptAccessibility()
                        Permissions.openAccessibilitySettings()
                    }
                    Text("Updates by itself when you flip the switch in System Settings.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if model.hotkey == .fn {
                    section("Globe key", subtitle: "Stop fn from opening emoji or dictation") {
                        Text("In System Settings › Keyboard, set **Press 🌐 key to** › **Do Nothing**. Otherwise macOS also reacts when you tap fn.")
                            .fixedSize(horizontal: false, vertical: true)
                        Button("Open Keyboard Settings") { Permissions.openKeyboardSettings() }
                            .buttonStyle(.glass)
                    }
                }

                section("2 · Speech model", subtitle: "Turns your voice into text, on this Mac") {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Apple Speech · \(model.accent.label)").fontWeight(.semibold)
                            Text("Built into macOS 26. No download.").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        StatusBadge(text: model.appleReady ? "Ready" : model.appleStatus, ok: model.appleReady)
                    }
                    Divider()
                    ParakeetRow()
                }

                section("3 · Try it", subtitle: "Hold \(model.hotkey.keyCaps.joined(separator: " ")) and say “hello”") {
                    Text("Click in the box, hold the key, speak, and let go. Your words land here.")
                        .foregroundStyle(.secondary)
                    TextEditor(text: $testText)
                        .focused($testFocused)
                        .font(.system(size: 15))
                        .frame(height: 90)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(.background.opacity(0.6), in: .rect(cornerRadius: 10))
                    if !model.hotkeyActive {
                        Text("The key starts working once Accessibility is allowed.")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                HStack {
                    Text("You can change the key and models later in Settings.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Done") {
                        model.finishOnboarding()
                        NSApp.keyWindow?.close()
                    }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(28)
            .padding(.top, 12)
        }
        .frame(minWidth: 560, minHeight: 600)
    }

    private func section<Content: View>(_ title: String, subtitle: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                Text(subtitle).font(.system(size: 16, weight: .semibold))
            }
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
    }
}

struct PermissionRow: View {
    let title: String
    let detail: String
    let status: Permissions.Status
    let action: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(title).fontWeight(.semibold)
                    StatusBadge(text: status.label, ok: status == .granted)
                }
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if status != .granted {
                Button(status == .notAsked && title == "Microphone" ? "Allow" : "Open System Settings", action: action)
                    .buttonStyle(.glassProminent)
            }
        }
    }
}

struct StatusBadge: View {
    let text: String
    let ok: Bool

    var body: some View {
        Text(text)
            .font(.caption)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .glassEffect(.regular.tint((ok ? Color.green : Color.orange).opacity(0.3)), in: .capsule)
    }
}

/// Parakeet download / status, shared by onboarding and Settings.
struct ParakeetRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Parakeet v2 · English").fontWeight(.semibold)
                    Text("Faster and more accurate for English. ~480 MB download, then offline.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if model.parakeetReady {
                    StatusBadge(text: model.englishEngine == .parakeet ? "In use" : "Installed", ok: true)
                } else if model.parakeetProgress == nil {
                    Button("Download") { model.loadParakeet() }
                        .buttonStyle(.glass)
                }
            }
            if let progress = model.parakeetProgress {
                ProgressView(value: progress) {
                    Text(model.parakeetStatus).font(.caption)
                }
            } else if model.parakeetStatus.hasPrefix("Download failed") {
                Text(model.parakeetStatus).font(.caption).foregroundStyle(.red)
            }
        }
    }
}
