import AppKit
import SwiftUI

/// What the command-mode card shows (design: Command-Mode.dc.html).
@MainActor
@Observable
final class CommandCardModel {
    enum State: Equatable {
        case working
        case ready
        case failed(String)
    }

    var instruction = ""
    var before = ""
    var after = ""
    var state: State = .working

    var onReplace: () -> Void = {}
    var onCopy: () -> Void = {}
    var onTryAgain: () -> Void = {}
    var onClose: () -> Void = {}
}

/// A glass card at the top right of the screen with the selection before and after the edit.
/// It floats without taking focus, so the app you're editing keeps its selection and
/// Replace pastes straight over it.
@MainActor
final class CommandCardController {
    let model = CommandCardModel()
    private let panel: CommandCardPanel
    private let host: CommandCardHostingView<AnyView>

    init() {
        panel = CommandCardPanel(contentRect: NSRect(x: 0, y: 0, width: 380, height: 240),
                                 styleMask: [.borderless, .nonactivatingPanel],
                                 backing: .buffered, defer: true)
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        host = CommandCardHostingView(rootView: AnyView(CommandModeCard().environment(model).boloTint()))
        host.sizingOptions = [.intrinsicContentSize]
        panel.contentView = host
        host.onSizeChange = { [weak self] in self?.fit() }
    }

    var isVisible: Bool { panel.isVisible }

    func show() {
        fit()
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
    }

    /// Top right of the screen the user is working on, clear of the menu bar.
    private func fit() {
        let size = host.fittingSize
        let mouse = NSEvent.mouseLocation
        guard size.width > 0, size.height > 0,
              let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main
        else { return }
        let frame = screen.visibleFrame
        let inset = CommandModeCard.shadowInset
        let origin = NSPoint(x: frame.maxX - size.width - 16 + inset,
                             y: frame.maxY - size.height - 12 + inset)
        let target = NSRect(origin: origin, size: size)
        if panel.frame != target { panel.setFrame(target, display: true) }
    }
}

final class CommandCardPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class CommandCardHostingView<Content: View>: NSHostingView<Content> {
    var onSizeChange: (() -> Void)?

    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        DispatchQueue.main.async { [weak self] in self?.onSizeChange?() }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

struct CommandModeCard: View {
    @Environment(CommandCardModel.self) private var model

    /// Clear margin around the card so the glass shadow isn't clipped by the panel.
    static let shadowInset: CGFloat = 18
    private static let width: CGFloat = 360

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            section(title: "Before", text: model.before, emphasised: false)
            Divider().opacity(0.6)
            after
            if model.state == .ready {
                buttons
                Text("Also try: “more formal”, “fix the grammar”, “turn into bullet points”.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(width: Self.width, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
        // The panel never becomes key (so the edited app keeps its selection); draw the
        // buttons as active anyway, or they'd look disabled.
        .environment(\.controlActiveState, .key)
        .padding(Self.shadowInset)
        .animation(.easeOut(duration: 0.18), value: model.state)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "wand.and.sparkles")
                .font(.system(size: 14, weight: .semibold))
                .frame(width: 28, height: 28)
                .glassEffect(.regular, in: .rect(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 1) {
                Text("Command").font(.headline)
                Text("“\(model.instruction)”")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Button {
                model.onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("Close")
            .accessibilityLabel("Close")
        }
    }

    @ViewBuilder
    private var after: some View {
        switch model.state {
        case .working:
            VStack(alignment: .leading, spacing: 6) {
                label("After")
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Rewriting on this Mac…")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        case .ready:
            section(title: "After", text: model.after, emphasised: true)
        case .failed(let message):
            VStack(alignment: .leading, spacing: 8) {
                label("After")
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Button("Try again") { model.onTryAgain() }
                    .buttonStyle(.glass)
                    .controlSize(.small)
            }
        }
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            Button("Replace") { model.onReplace() }
                .buttonStyle(.glassProminent)
            Button("Copy") { model.onCopy() }
                .buttonStyle(.glass)
            Button("Try again") { model.onTryAgain() }
                .buttonStyle(.glass)
        }
        .controlSize(.small)
    }

    private func section(title: String, text: String, emphasised: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            label("\(title) · \(CommandRewriter.wordCount(text)) words")
            ScrollView {
                Text(text)
                    .font(emphasised ? .callout.weight(.semibold) : .callout)
                    .foregroundStyle(emphasised ? .primary : .secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(maxHeight: emphasised ? 220 : 120)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func label(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption2.weight(.semibold))
            .tracking(0.6)
            .foregroundStyle(.secondary)
    }
}
