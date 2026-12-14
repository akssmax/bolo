import AppKit
import SwiftData
import SwiftUI

@main
struct BoloApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel.shared

    var body: some Scene {
        MenuBarExtra {
            MenuView()
                .environment(model)
                .modelContainer(model.container)
        } label: {
            MenuBarIcon(phase: model.phase)
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated { AppModel.shared.launch() }
    }
}

struct MenuBarIcon: View {
    let phase: AppModel.Phase

    var body: some View {
        switch phase {
        case .recording: Image(systemName: "waveform.circle.fill")
        case .transcribing: Image(systemName: "ellipsis.circle")
        default: Image(systemName: "waveform")
        }
    }
}

/// Opens the onboarding and settings windows. A menu-bar-only app has no window of its
/// own, so these are plain AppKit windows hosting SwiftUI.
@MainActor
final class WindowManager {
    static let shared = WindowManager()
    private var windows: [String: NSWindow] = [:]

    func showOnboarding() {
        show(id: "onboarding", title: "Set up Bolo", size: NSSize(width: 620, height: 720)) {
            OnboardingView()
        }
    }

    func showSettings() {
        show(id: "settings", title: "Bolo Settings", size: NSSize(width: 760, height: 560)) {
            SettingsView()
        }
    }

    private func show<V: View>(id: String, title: String, size: NSSize, @ViewBuilder content: () -> V) {
        NSApp.activate()
        if let existing = windows[id] {
            existing.makeKeyAndOrderFront(nil)
            return
        }
        let model = AppModel.shared
        let root = content()
            .environment(model)
            .modelContainer(model.container)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = title
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(rootView: root)
        window.setContentSize(size)
        window.center()
        window.makeKeyAndOrderFront(nil)
        windows[id] = window
    }
}
