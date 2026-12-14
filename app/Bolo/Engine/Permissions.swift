import AppKit
import AVFoundation
import ApplicationServices

/// Microphone and Accessibility status, and shortcuts to the right System Settings panes.
enum Permissions {
    enum Status: Equatable {
        case granted, denied, notAsked

        var label: String {
            switch self {
            case .granted: "Allowed"
            case .denied: "Not allowed"
            case .notAsked: "Waiting"
            }
        }
    }

    static var microphone: Status {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: .granted
        case .notDetermined: .notAsked
        default: .denied
        }
    }

    static var accessibility: Status {
        AXIsProcessTrusted() ? .granted : .notAsked
    }

    static var allGranted: Bool { microphone == .granted && accessibility == .granted }

    static func requestMicrophone() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .audio)
    }

    /// Adds Bolo to the Accessibility list and shows the system prompt.
    static func promptAccessibility() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    static func openMicrophoneSettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")
    }

    static func openAccessibilitySettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    static func openKeyboardSettings() {
        open("x-apple.systempreferences:com.apple.Keyboard-Settings.extension")
    }

    private static func open(_ string: String) {
        if let url = URL(string: string) { NSWorkspace.shared.open(url) }
    }
}
