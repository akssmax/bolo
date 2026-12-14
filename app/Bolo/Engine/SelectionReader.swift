import AppKit
import ApplicationServices
import Carbon.HIToolbox

/// Reads the text selected in the frontmost app, for command mode.
/// First through Accessibility (instant, clipboard untouched); if the app doesn't expose its
/// selection that way (many web views and Electron apps), by pressing ⌘C and then putting the
/// user's clipboard back.
@MainActor
enum SelectionReader {
    /// The selection via Accessibility only. Nil if there's none or the app doesn't say.
    static func accessibilitySelection() -> String? {
        guard AXIsProcessTrusted(), let element = Inserter.focusedElement() else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextAttribute as CFString, &value) == .success,
              let text = value as? String, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return nil }
        return text
    }

    /// The selection, trying Accessibility and then ⌘C. Nil when nothing is selected.
    static func read() async -> String? {
        if let text = accessibilitySelection() { return text }
        guard AXIsProcessTrusted(), !IsSecureEventInputEnabled() else { return nil }

        let pasteboard = NSPasteboard.general
        let saved = Inserter.snapshot(pasteboard)
        let before = pasteboard.changeCount
        Inserter.postCommand("c", fallback: CGKeyCode(kVK_ANSI_C))
        // Most apps answer within a frame or two; give slow ones up to ~400 ms.
        for _ in 0..<16 where pasteboard.changeCount == before {
            try? await Task.sleep(for: .milliseconds(25))
        }
        guard pasteboard.changeCount != before else { return nil } // nothing selected: ⌘C did nothing
        let text = pasteboard.string(forType: .string)
        Inserter.restore(saved, to: pasteboard)
        guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return text
    }
}
