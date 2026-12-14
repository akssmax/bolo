import AppKit
import ApplicationServices
import Carbon.HIToolbox

/// What a text field held at one moment, plus a way to read it again later.
struct FieldSnapshot {
    /// The app that owns the field.
    let pid: pid_t
    let text: String
    /// Selection or caret, in UTF-16 units, if the app exposes it.
    let selection: NSRange?
    /// Reads the same field's text again (nil once it's gone, turned secure, or unreadable).
    let reread: @MainActor () -> String?
}

/// Reads the focused text field. A protocol so the learner can be tested without Accessibility.
@MainActor
protocol FocusedTextReading {
    func focusedField() -> FieldSnapshot?
}

/// Accessibility (AXUIElement) helpers for the focused text field. Needs the Accessibility
/// permission Bolo already asks for. Password fields and secure input always read as nil.
/// Only reads; never changes the field.
@MainActor
struct FocusedTextReader: FocusedTextReading {
    /// Fields longer than this aren't read (huge documents make diffs slow and say little).
    static let maxLength = 200_000

    func focusedField() -> FieldSnapshot? {
        guard let element = Self.focusedElement(), let text = Self.value(of: element) else { return nil }
        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success else { return nil }
        return FieldSnapshot(pid: pid, text: text, selection: Self.selectedRange(of: element),
                             reread: { Self.value(of: element) })
    }

    /// The system-wide focused element, or nil (no permission, no focus, timeout).
    static func focusedElement() -> AXUIElement? {
        guard AXIsProcessTrusted() else { return nil }
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.2)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        let element = value as! AXUIElement
        AXUIElementSetMessagingTimeout(element, 0.2)
        return element
    }

    /// True for password fields, and whenever secure keyboard entry is on.
    static func isSecure(_ element: AXUIElement) -> Bool {
        if IsSecureEventInputEnabled() { return true }
        if string(element, kAXSubroleAttribute) == (kAXSecureTextFieldSubrole as String) { return true }
        if string(element, kAXRoleAttribute) == "AXSecureTextField" { return true }
        return false
    }

    /// The field's whole text, or nil when it's secure, not text, too long or unreadable.
    static func value(of element: AXUIElement) -> String? {
        guard !isSecure(element) else { return nil }
        var count: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXNumberOfCharactersAttribute as CFString, &count) == .success,
           let n = count as? Int, n > maxLength {
            return nil
        }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &value) == .success,
              let string = value as? String, string.utf16.count <= maxLength else { return nil }
        return string
    }

    /// Selected range (or caret, with length 0) in UTF-16 units.
    static func selectedRange(of element: AXUIElement) -> NSRange? {
        var raw: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &raw) == .success,
              let raw, CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        var range = CFRange()
        guard AXValueGetValue(raw as! AXValue, .cfRange, &range), range.location >= 0, range.length >= 0 else { return nil }
        return NSRange(location: range.location, length: range.length)
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value as? String
    }
}
