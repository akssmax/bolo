import AppKit
import SwiftUI

/// The floating recording pill near the bottom centre of the screen. A non-activating panel,
/// so the app you're dictating into keeps focus and the caret.
@MainActor
final class PillController {
    private let panel: PillPanel
    private static let size = NSSize(width: 480, height: 96)

    init(model: AppModel) {
        panel = PillPanel(contentRect: NSRect(origin: .zero, size: Self.size),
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
        let host = NSHostingView(rootView: PillView().environment(model))
        host.frame = NSRect(origin: .zero, size: Self.size)
        panel.contentView = host
    }

    func show() {
        let screen = NSScreen.main ?? NSScreen.screens.first
        if let frame = screen?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: frame.midX - Self.size.width / 2, y: frame.minY + 28))
        }
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
    }
}

final class PillPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

struct PillView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            switch model.phase {
            case .recording(let handsFree):
                recording(handsFree: handsFree)
            case .transcribing:
                status(icon: nil, text: "Typing…")
            case .message(let text):
                status(icon: "doc.on.clipboard", text: text)
            case .idle:
                Color.clear.frame(width: 1, height: 1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, 8)
        .animation(.snappy(duration: 0.2), value: model.phase)
    }

    private func recording(handsFree: Bool) -> some View {
        HStack(spacing: 14) {
            Circle()
                .fill(Color.red)
                .frame(width: 10, height: 10)
                .background(Circle().fill(Color.red.opacity(0.25)).frame(width: 20, height: 20))
                .accessibilityLabel("Recording")
            if model.liveSettled.isEmpty && model.liveVolatile.isEmpty {
                LevelMeter(levels: model.levels)
                    .frame(height: 34)
            } else {
                LevelMeter(levels: Array(model.levels.suffix(7)))
                    .frame(width: 46, height: 30)
                LiveTicker(settled: model.liveSettled, volatile: model.liveVolatile)
            }
            VStack(alignment: .trailing, spacing: 0) {
                if let start = model.recordingStarted {
                    Text(timerInterval: start...Date.distantFuture, countsDown: false)
                        .font(.system(size: 14).monospacedDigit())
                        .foregroundStyle(.primary.opacity(0.9))
                        .frame(width: 44, alignment: .trailing)
                }
                if handsFree {
                    Text("hands-free")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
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
            Button {
                model.stopRecording()
            } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: 15, weight: .bold))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Stop and insert")
        }
        .padding(.leading, 22)
        .padding(.trailing, 10)
        .frame(width: 460, height: 64)
        .glassEffect(.regular, in: .capsule)
    }

    private func status(icon: String?, text: String) -> some View {
        HStack(spacing: 10) {
            if let icon {
                Image(systemName: icon)
            } else {
                ProgressView().controlSize(.small)
            }
            Text(text)
                .font(.system(size: 14, weight: .medium))
                .lineLimit(1)
        }
        .padding(.horizontal, 22)
        .frame(height: 48)
        .glassEffect(.regular, in: .capsule)
    }
}

struct LevelMeter: View {
    let levels: [Float]

    var body: some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(levels.indices, id: \.self) { i in
                Capsule()
                    .fill(.primary)
                    .frame(width: 4, height: 4 + CGFloat(levels[i]) * 30)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.linear(duration: 0.08), value: levels)
        .accessibilityHidden(true)
    }
}

/// Option A: the words you're saying, on one line inside the pill. Newest words sit on the
/// right; older ones slide off the left under a fade. Words still being worked out are dimmed.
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
        Text(text)
            .font(.system(size: 14.5))
            .lineLimit(1)
            .fixedSize()
            .frame(maxWidth: .infinity, alignment: .trailing)
            .clipped()
            .mask(
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.22)],
                               startPoint: .leading, endPoint: .trailing)
            )
            .animation(.easeOut(duration: 0.12), value: settled + volatile)
            .accessibilityLabel(settled + " " + volatile)
    }
}
