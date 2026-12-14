import AppKit
import SwiftUI

/// The floating recording pill near the bottom centre of the screen. A non-activating panel,
/// so the app you're dictating into keeps focus and the caret.
///
/// The panel sizes itself to the pill (plus room for the glass shadow) and re-centres at the
/// bottom of the screen whenever the pill changes size, e.g. recording → "Typing…".
@MainActor
final class PillController {
    private let panel: PillPanel
    private let host: PillHostingView<AnyView>

    init(model: AppModel) {
        panel = PillPanel(contentRect: NSRect(x: 0, y: 0, width: 400, height: 120),
                          styleMask: [.borderless, .nonactivatingPanel],
                          backing: .buffered, defer: true)
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = false
        host = PillHostingView(rootView: AnyView(PillView().environment(model).boloTint()))
        host.sizingOptions = [.intrinsicContentSize]
        panel.contentView = host
        host.onSizeChange = { [weak self] in self?.fit() }
    }

    func show() {
        fit()
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
    }

    /// Size the panel to the pill and keep it centred at the bottom of the screen.
    private func fit() {
        let size = host.fittingSize
        guard size.width > 0, size.height > 0,
              let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let frame = screen.visibleFrame
        // The view carries `PillView.shadowInset` of clear margin; the pill's bottom edge
        // sits about 28 pt above the Dock / screen edge.
        let origin = NSPoint(x: (frame.midX - size.width / 2).rounded(),
                             y: frame.minY + 28 - PillView.shadowInset)
        let target = NSRect(origin: origin, size: size)
        if panel.frame != target { panel.setFrame(target, display: true) }
    }
}

final class PillPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Tells the controller when SwiftUI's ideal size changes so the panel can follow it.
final class PillHostingView<Content: View>: NSHostingView<Content> {
    var onSizeChange: (() -> Void)?

    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        DispatchQueue.main.async { [weak self] in self?.onSizeChange?() }
    }
}

struct PillView: View {
    @Environment(AppModel.self) private var model

    /// Clear margin around the pill so the glass shadow isn't clipped by the panel.
    static let shadowInset: CGFloat = 28
    static let height: CGFloat = 64

    /// About 520 pt, but never wider than the screen allows.
    static var maxWidth: CGFloat {
        let screen = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame.width ?? 1440
        return min(520, max(320, screen - 120))
    }

    var body: some View {
        Group {
            switch model.phase {
            case .recording(let handsFree):
                RecordingPill(handsFree: handsFree)
            case .transcribing:
                NoticePill(text: "Cleaning up…", detail: model.language.label, busy: true)
            case .message(let text):
                NoticePill(text: text, icon: "doc.on.clipboard")
            case .idle:
                Color.clear.frame(width: 1, height: 1)
            }
        }
        .shadow(color: .black.opacity(0.28), radius: 18, y: 8)
        .padding(Self.shadowInset)
        .fixedSize()
        .animation(.snappy(duration: 0.2), value: model.phase)
    }
}

/// Listening: red dot, meter (or meter + live words), timer, cancel and stop.
/// A fixed width while recording, so nothing moves as words come and go.
private struct RecordingPill: View {
    @Environment(AppModel.self) private var model
    let handsFree: Bool

    private var hasWords: Bool { !(model.liveSettled.isEmpty && model.liveVolatile.isEmpty) }

    var body: some View {
        HStack(spacing: 12) {
            if handsFree {
                Image(systemName: "lock.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 12)
                    .accessibilityLabel("Hands-free")
            } else {
                RecordingDot()
            }
            if hasWords {
                LevelMeter(levels: Array(model.levels.suffix(7)))
                    .frame(width: 46, height: 30)
                LiveTicker(settled: model.liveSettled, volatile: model.liveVolatile)
            } else {
                LevelMeter(levels: model.levels)
                    .frame(height: 34)
                    .frame(maxWidth: .infinity)
            }
            if let start = model.recordingStarted {
                Text(timerInterval: start...Date.distantFuture, countsDown: false)
                    .font(.system(size: 14, weight: .medium).monospacedDigit())
                    .foregroundStyle(.primary.opacity(0.9))
                    .frame(width: 44, alignment: .trailing)
            }
            Button {
                model.cancelRecording()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Cancel")
            .help("Cancel (Esc)")
            Button {
                model.stopRecording()
            } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 44, height: 44)
            }
            .boloProminentButton()
            .buttonBorderShape(.circle)
            .accessibilityLabel("Stop and insert")
        }
        .padding(.leading, 22)
        .padding(.trailing, 10)
        .frame(width: PillView.maxWidth, height: PillView.height)
        .glassEffect(.regular, in: .capsule)
        .animation(.snappy(duration: 0.25), value: hasWords)
    }
}

private struct RecordingDot: View {
    var body: some View {
        Circle()
            .fill(Color.red)
            .frame(width: 10, height: 10)
            .background(Circle().fill(Color.red.opacity(0.25)).frame(width: 20, height: 20))
            .accessibilityLabel("Recording")
    }
}

/// "Cleaning up…" / "Copied. Press ⌘V" — a smaller pill that hugs its text, up to the max width.
private struct NoticePill: View {
    let text: String
    var detail: String? = nil
    var icon: String? = nil
    var busy = false

    var body: some View {
        HStack(spacing: 10) {
            if busy {
                ThinkingDots()
            } else if let icon {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 26, height: 26)
                    .background(.white.opacity(0.16), in: .rect(cornerRadius: 7))
            }
            Text(text)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
                .truncationMode(.tail)
            if let detail {
                Spacer(minLength: 24)
                Text(detail)
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 22)
        .frame(minWidth: detail == nil ? 0 : 340, maxWidth: PillView.maxWidth, minHeight: 52)
        .fixedSize(horizontal: detail == nil, vertical: true)
        .glassEffect(.regular, in: .capsule)
    }
}

private struct ThinkingDots: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 0.15)) { context in
            let step = Int(context.date.timeIntervalSinceReferenceDate / 0.3) % 3
            HStack(spacing: 4) {
                ForEach(0..<3) { i in
                    Circle()
                        .fill(.primary.opacity(i == step ? 0.95 : 0.4))
                        .frame(width: 6, height: 6)
                }
            }
        }
        .accessibilityLabel("Working")
    }
}

struct LevelMeter: View {
    let levels: [Float]

    var body: some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(levels.indices, id: \.self) { i in
                Capsule()
                    .fill(Color.boloAccent)
                    .frame(width: 4, height: 4 + CGFloat(levels[i]) * 26)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.linear(duration: 0.08), value: levels)
        .accessibilityHidden(true)
    }
}

/// Option A: the words you're saying, on one line inside the pill. Newest words sit on the
/// right; older ones slide off the left under a fade. Words still being worked out are dimmed.
///
/// The text lives in an overlay, so however long it gets it never changes the pill's layout:
/// the ticker takes exactly the space it's given, one line high, and the text is pinned to its
/// trailing edge. Anything past the leading edge is clipped under the gradient mask.
struct LiveTicker: View {
    let settled: String
    let volatile: String

    private var text: AttributedString {
        var a = AttributedString(settled)
        if !volatile.isEmpty {
            var v = AttributedString((settled.isEmpty ? "" : " ") + volatile)
            v.foregroundColor = .secondary
            a += v
        }
        return a
    }

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 22)
            .overlay(alignment: .trailing) {
                Text(text)
                    .font(.system(size: 14.5))
                    .lineLimit(1)
                    .fixedSize()
            }
            .clipped()
            .mask {
                LinearGradient(stops: [.init(color: .clear, location: 0),
                                       .init(color: .black.opacity(0.6), location: 0.12),
                                       .init(color: .black, location: 0.3)],
                               startPoint: .leading, endPoint: .trailing)
            }
            .accessibilityElement()
            .accessibilityLabel(settled + " " + volatile)
    }
}
