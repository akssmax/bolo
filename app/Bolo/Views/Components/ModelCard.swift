import SwiftUI

/// A speech or cleanup model (mockup: Settings-Models.dc.html), as a Form row:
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
    /// Draw its own rounded box (outside a Form, e.g. onboarding). In a Form it's a plain row.
    var boxed = false
    @ViewBuilder var action: Action
    @ViewBuilder var footer: Footer

    /// Below this width the size, speed and button move under the description.
    private static var stackBelow: CGFloat { 520 }
    @State private var width: CGFloat = 600

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if width < Self.stackBelow {
                HStack(alignment: .top, spacing: 12) { tile; info }
                HStack(spacing: 14) {
                    meta
                    Spacer(minLength: 0)
                    action
                }
                .padding(.leading, 44)
            } else {
                HStack(spacing: 12) {
                    tile
                    info
                    meta
                    action.frame(minWidth: 64, alignment: .trailing)
                }
            }
            footer
        }
        .padding(.vertical, boxed ? 12 : 4)
        .padding(.horizontal, boxed ? 14 : 0)
        .background {
            if boxed { RoundedRectangle(cornerRadius: 12).fill(.background.secondary) }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var tile: some View {
        IconTile(icon, tint: highlighted ? .boloAccent : .gray, size: 32)
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(name).fontWeight(.semibold)
                ForEach(pills, id: \.0) { StatusPill($0.0, tone: $0.1) }
            }
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var meta: some View {
        if let size {
            Text(size)
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
                .fixedSize()
        }
        if let speed {
            SpeedBars(level: speed.0, label: speed.1)
        }
    }
}

extension ModelCard where Footer == EmptyView {
    init(name: String, detail: String, icon: String, pills: [(String, StatusPill.Tone)] = [], size: String? = nil,
         speed: (Int, String)? = nil, highlighted: Bool = false, boxed: Bool = false, @ViewBuilder action: () -> Action) {
        self.init(name: name, detail: detail, icon: icon, pills: pills, size: size, speed: speed,
                  highlighted: highlighted, boxed: boxed, action: action, footer: { EmptyView() })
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
                  highlighted: inUse,
                  boxed: !showsUse) {
            if showsUse, model.parakeetReady, model.englishEngine != .apple {
                Button("Use") { model.englishEngine = .apple }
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
                         highlighted: inUse,
                         boxed: !showsManage) {
            if model.parakeetReady {
                if showsManage {
                    HStack(spacing: 6) {
                        if model.englishEngine == .parakeet {
                        StatusPill("In use", tone: .info)
                    } else {
                            Button("Use") { model.englishEngine = .parakeet }
                        }
                        Button("Delete", role: .destructive) { model.deleteParakeet() }
                    }
                } else {
                    StatusPill("Installed", tone: .good)
                }
            } else if model.parakeetProgress == nil {
                Button("Download") { model.loadParakeet() }
                    .buttonStyle(.borderedProminent)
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
