import SwiftUI

/// A speech or cleanup model, as a glass card (mockup: Settings-Models.dc.html):
/// icon tile, name with status pills, one-line description, size, speed and an action.
struct ModelCard<Action: View, Footer: View>: View {
    let name: String
    let detail: String
    let icon: String
    var pills: [(String, StatusPill.Tone)] = []
    var size: String?
    /// 1–5 bars, with a word under them ("Fastest").
    var speed: (Int, String)?
    var highlighted = false
    @ViewBuilder var action: Action
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                IconTile(icon, tint: highlighted ? .boloAccent : .primary, size: 36)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(name).font(.system(size: 14.5, weight: .semibold))
                        ForEach(pills, id: \.0) { StatusPill($0.0, tone: $0.1) }
                    }
                    Text(detail)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let size {
                    Text(size)
                        .font(.system(size: 13, weight: .medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 56, alignment: .trailing)
                }
                if let speed {
                    SpeedBars(level: speed.0, label: speed.1)
                }
                action
                    .frame(minWidth: 72, alignment: .trailing)
            }
            footer
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .glassCard(tint: highlighted ? Color.boloAccent.opacity(0.08) : nil)
        .overlay {
            if highlighted {
                RoundedRectangle(cornerRadius: 14).strokeBorder(Color.boloAccent.opacity(0.45), lineWidth: 1)
            }
        }
    }
}

extension ModelCard where Footer == EmptyView {
    init(name: String, detail: String, icon: String, pills: [(String, StatusPill.Tone)] = [], size: String? = nil,
         speed: (Int, String)? = nil, highlighted: Bool = false, @ViewBuilder action: () -> Action) {
        self.init(name: name, detail: detail, icon: icon, pills: pills, size: size, speed: speed,
                  highlighted: highlighted, action: action, footer: { EmptyView() })
    }
}

struct SpeedBars: View {
    let level: Int
    let label: String

    var body: some View {
        VStack(alignment: .trailing, spacing: 3) {
            HStack(spacing: 3) {
                ForEach(0..<5) { i in
                    Capsule()
                        .fill(i < level ? AnyShapeStyle(.primary) : AnyShapeStyle(.primary.opacity(0.2)))
                        .frame(width: 13, height: 4)
                }
            }
            Text(label).font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .accessibilityElement()
        .accessibilityLabel("Speed: \(label)")
    }
}

/// Apple Speech, built into macOS. "Use" switches English dictation to it.
struct AppleSpeechCard: View {
    @Environment(AppModel.self) private var model
    var showsUse = true

    var body: some View {
        let inUse = model.englishEngine == .apple || !model.parakeetReady
        ModelCard(name: "Apple Speech",
                  detail: "\(model.accent.label). Built into macOS 26. No download.",
                  icon: "mic",
                  pills: [("Built in", .neutral), model.appleReady ? ("Ready", .good) : (model.appleStatus, .warning)],
                  size: "System",
                  speed: (4, "Very fast"),
                  highlighted: showsUse && inUse && model.parakeetReady) {
            if showsUse, model.parakeetReady, model.englishEngine != .apple {
                Button("Use") { model.englishEngine = .apple }
                    .buttonStyle(.glass)
            } else if showsUse, model.parakeetReady {
                StatusPill("In use", tone: .info)
            }
        }
    }
}

/// Parakeet download / status, shared by onboarding and Settings.
struct ParakeetRow: View {
    @Environment(AppModel.self) private var model
    var showsManage = true

    var body: some View {
        let inUse = model.parakeetReady && model.englishEngine == .parakeet
        var pills: [(String, StatusPill.Tone)] = [("English", .neutral)]
        if model.parakeetReady { pills.insert(("Installed", .good), at: 0) }
        return ModelCard(name: "Parakeet v2",
                         detail: "Faster and more accurate for English. ~480 MB download, then offline.",
                         icon: "square.3.layers.3d",
                         pills: pills,
                         size: "480 MB",
                         speed: (5, "Fastest"),
                         highlighted: inUse && showsManage) {
            if model.parakeetReady {
                if showsManage {
                    HStack(spacing: 6) {
                        if model.englishEngine != .parakeet {
                            Button("Use") { model.englishEngine = .parakeet }
                                .buttonStyle(.glass)
                        }
                        Button("Delete", role: .destructive) { model.deleteParakeet() }
                            .buttonStyle(.glass)
                    }
                } else {
                    StatusPill("Installed", tone: .good)
                }
            } else if model.parakeetProgress == nil {
                Button("Download") { model.loadParakeet() }
                    .buttonStyle(.glassProminent)
            }
        } footer: {
            if let progress = model.parakeetProgress {
                ProgressView(value: progress) {
                    Text(model.parakeetStatus).font(.caption).foregroundStyle(.secondary)
                }
                .tint(.boloAccent)
            } else if model.parakeetStatus.hasPrefix("Download failed") {
                Text(model.parakeetStatus).font(.caption).foregroundStyle(.red)
            }
        }
    }
}
