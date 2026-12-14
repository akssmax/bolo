import AppKit

/// Command mode: select text, hold the dictation key with Control (fn + Ctrl by default) and
/// say an edit. Bolo reads the selection, rewrites it on-device and shows the result in a
/// card with Replace, Copy and Try again. Replace pastes over the selection, which is still
/// selected because the card never takes focus.
@MainActor
final class CommandMode {
    private let card = CommandCardController()
    private let inserter: Inserter
    /// Shows a short message in the pill (e.g. why Replace only copied).
    private let notify: (String) -> Void

    private var selection = ""
    private var instruction = ""
    private var target: NSRunningApplication?
    private var work: Task<Void, Never>?

    init(inserter: Inserter, notify: @escaping (String) -> Void) {
        self.inserter = inserter
        self.notify = notify
        let model = card.model
        model.onReplace = { [weak self] in self?.replace() }
        model.onCopy = { [weak self] in self?.copy() }
        model.onTryAgain = { [weak self] in self?.rewrite(variation: true) }
        model.onClose = { [weak self] in self?.close() }
    }

    /// Takes the spoken instruction once dictation stops. Returns a message for the pill when
    /// command mode can't start (nothing selected, Hinglish, no Apple Intelligence); nil when
    /// the card is showing.
    func run(instruction raw: String, target: NSRunningApplication?) async -> String? {
        let instruction = Self.tidyInstruction(raw)
        guard !instruction.isEmpty else { return "Didn't catch the edit" }
        guard let selection = await SelectionReader.read() else {
            return "Select some text first, then hold fn + Ctrl and say an edit"
        }
        if LanguageGuess.isHinglish(selection) || LanguageGuess.isHinglish(instruction) {
            return CommandRewriter.Failure.hinglish.errorDescription
        }
        if let problem = CommandRewriter.availabilityProblem { return problem }

        self.selection = selection
        self.instruction = instruction
        self.target = target
        card.model.instruction = instruction
        card.model.before = selection
        card.model.after = ""
        rewrite(variation: false)
        card.show()
        return nil
    }

    /// Hides the card, e.g. when a new dictation starts.
    func close() {
        work?.cancel()
        work = nil
        card.hide()
    }

    private func rewrite(variation: Bool) {
        work?.cancel()
        card.model.state = .working
        let selection = selection, instruction = instruction
        work = Task { [weak self] in
            do {
                let after = try await CommandRewriter.rewrite(selection, instruction: instruction, variation: variation)
                guard !Task.isCancelled, let self else { return }
                self.card.model.after = after
                self.card.model.state = .ready
            } catch {
                guard !Task.isCancelled, let self else { return }
                self.card.model.state = .failed(error.localizedDescription)
            }
        }
    }

    private func replace() {
        let text = card.model.after
        guard !text.isEmpty else { return }
        card.hide()
        let target = target
        Task {
            // Clicking the card doesn't take focus, but make sure the edited app is in front.
            if let target, target != NSWorkspace.shared.frontmostApplication {
                target.activate()
                try? await Task.sleep(for: .milliseconds(150))
            }
            let outcome = await inserter.insert(text, smartSpacing: false)
            if let message = outcome.message { notify(message) }
        }
    }

    private func copy() {
        inserter.copy(card.model.after)
        card.hide()
        notify("Copied")
    }

    /// "Make this shorter." → "make this shorter"
    nonisolated static func tidyInstruction(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while let last = s.last, ".!,;".contains(last) { s.removeLast() }
        if let first = s.first, s.dropFirst().first?.isLowercase ?? true {
            s = first.lowercased() + s.dropFirst()
        }
        return s
    }

    #if DEBUG
    /// Debug-only: `BOLO_COMMAND_DEMO=ready|working|failed|live` shows the card with the design's
    /// sample text, without the hotkey or a selection. "live" runs the real rewrite.
    func runDemoIfRequested() -> Bool {
        guard let demo = ProcessInfo.processInfo.environment["BOLO_COMMAND_DEMO"] else { return false }
        if demo == "e2e" {
            // Real path against the frontmost app: read selection, rewrite, Replace.
            Task {
                let target = NSWorkspace.shared.frontmostApplication
                let read = await SelectionReader.read()
                print("E2E frontmost: \(target?.localizedName ?? "?") AX: \(SelectionReader.accessibilitySelection() != nil)")
                print("E2E selection: \(read ?? "nil")")
                if let message = await run(instruction: "Make this shorter.", target: target) { print("E2E message: \(message)"); exit(1) }
                while card.model.state == .working { try? await Task.sleep(for: .milliseconds(100)) }
                print("E2E after: \(card.model.after)")
                replace()
                try? await Task.sleep(for: .seconds(1))
                exit(0)
            }
            return true
        }
        selection = "I wanted to quickly follow up on what we discussed in yesterday's meeting about the launch timeline, because I think there might be a few things that we should probably revisit before we commit to the final date."
        instruction = "make this shorter"
        card.model.instruction = instruction
        card.model.before = selection
        switch demo {
        case "working": card.model.state = .working
        case "failed": card.model.state = .failed(CommandRewriter.Failure.refused.errorDescription ?? "")
        case "live": rewrite(variation: false)
        default:
            card.model.after = "Following up on yesterday's launch timeline: a few things need revisiting before we lock the date."
            card.model.state = .ready
        }
        card.show()
        return true
    }
    #endif
}
