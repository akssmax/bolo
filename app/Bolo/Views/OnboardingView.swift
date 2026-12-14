import SwiftUI

/// First-run setup: permissions, model, try it. Same steps as before, styled after
/// design/project/Onboarding-*.dc.html.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var testText = ""
    @FocusState private var testFocused: Bool

    private var keys: String { model.hotkey.keyCaps.joined(separator: " ") }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    hero

                    step(1, "Permissions", subtitle: "Let Bolo hear you and type for you",
                         done: model.micStatus == .granted && model.accessibilityStatus == .granted) {
                        PermissionRow(title: "Microphone", icon: "mic",
                                      detail: "Only listens while you hold \(keys). Audio is turned into text on this Mac, then thrown away.",
                                      status: model.micStatus) {
                            if model.micStatus == .notAsked {
                                Task { _ = await Permissions.requestMicrophone(); model.refreshPermissions() }
                            } else {
                                Permissions.openMicrophoneSettings()
                            }
                        }
                        Divider()
                        PermissionRow(title: "Accessibility", icon: "accessibility",
                                      detail: "Notices the dictation key and types the words into whatever app you're in.",
                                      status: model.accessibilityStatus) {
                            Permissions.promptAccessibility()
                            Permissions.openAccessibilitySettings()
                        }
                        Text("Updates by itself when you flip the switch in System Settings.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }

                    if model.hotkey == .fn {
                        step(nil, "Globe key", subtitle: "Stop fn from opening emoji or dictation", done: false) {
                            HStack(alignment: .center, spacing: 12) {
                                Text("In System Settings › Keyboard, set **Press 🌐 key to** › **Do Nothing**. Otherwise macOS also reacts when you tap fn.")
                                    .font(.system(size: 13))
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                                Button("Open Keyboard Settings") { Permissions.openKeyboardSettings() }
                                    .buttonStyle(.glass)
                            }
                        }
                    }

                    step(2, "Speech model", subtitle: "Turns your voice into text, on this Mac", done: model.appleReady || model.parakeetReady) {
                        AppleSpeechCard(showsUse: false)
                        ParakeetRow(showsManage: false)
                    }

                    step(3, "Try it", subtitle: "Hold \(keys) and say “hello”", done: false) {
                        Text("Click in the box, hold the key, speak, and let go. Your words land here.")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                        TextEditor(text: $testText)
                            .focused($testFocused)
                            .font(.system(size: 15))
                            .frame(height: 90)
                            .scrollContentBackground(.hidden)
                            .padding(8)
                            .background(.background.opacity(0.55), in: .rect(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(testFocused ? Color.boloAccent : .primary.opacity(0.12)))
                        if !model.hotkeyActive {
                            Label("The key starts working once Accessibility is allowed.", systemImage: "exclamationmark.circle")
                                .font(.system(size: 12))
                                .foregroundStyle(.orange)
                        }
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 36)
                .padding(.bottom, 20)
            }

            HStack {
                Text("You can change the key and models later in Settings.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    model.finishOnboarding()
                    NSApp.keyWindow?.close()
                } label: {
                    Text("Done").padding(.horizontal, 10)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 16)
            .background(.bar.opacity(0.5))
        }
        .background(GlassBackdrop())
        .frame(minWidth: 560, minHeight: 600)
    }

    private var hero: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 72, height: 72)
                .accessibilityHidden(true)
            Text("Speak. Bolo types.")
                .font(.system(size: 28, weight: .bold))
            Text("Three quick steps. Everything runs on this Mac, and nothing you say is uploaded.")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 6) {
                StatusPill("Nothing leaves your Mac", tone: .brand, icon: "lock.fill")
                StatusPill("Works offline", tone: .neutral, icon: "wifi.slash")
                StatusPill("Free and open source", tone: .neutral, icon: "sparkles")
            }
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 8)
    }

    private func step<Content: View>(_ number: Int?, _ title: String, subtitle: String, done: Bool,
                                     @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(done ? Color.green.opacity(0.2) : Color.boloAccent.opacity(0.16))
                    if done {
                        Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.green)
                    } else if let number {
                        Text("\(number)").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.boloAccent)
                    } else {
                        Image(systemName: "globe").font(.system(size: 13, weight: .semibold)).foregroundStyle(.orange)
                    }
                }
                .frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 16, weight: .semibold))
                    Text(subtitle).font(.system(size: 12.5)).foregroundStyle(.secondary)
                }
            }
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 20)
    }
}

struct PermissionRow: View {
    let title: String
    var icon: String = "checkmark.shield"
    let detail: String
    let status: Permissions.Status
    let action: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            IconTile(icon, tint: status == .granted ? .green : .boloAccent, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(title).font(.system(size: 14, weight: .semibold))
                    StatusBadge(text: status.label, ok: status == .granted)
                }
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if status != .granted {
                Button(status == .notAsked && title == "Microphone" ? "Allow" : "Open System Settings", action: action)
                    .buttonStyle(.glassProminent)
            }
        }
    }
}
