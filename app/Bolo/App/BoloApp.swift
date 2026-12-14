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
                .boloTint()
        } label: {
            MenuBarIcon(phase: model.phase)
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated {
            if let path = SelfTest.audioPath {
                Task { await SelfTest.run(path) }
                return
            }
            #if DEBUG
            if AppModel.shared.runPillDemoIfRequested() || UIDemo.runIfRequested() { return }
            #endif
            AppModel.shared.launch()
        }
    }
}

/// The "Wave to caret" mark from brand/menubar, as a template image so it tints with the
/// menu bar. A filled pill while recording (hold or hands-free); same 22×18 pt canvas, so the
/// status item never changes width.
struct MenuBarIcon: View {
    let phase: AppModel.Phase

    var body: some View {
        switch phase {
        case .recording, .transcribing:
            Image("MenuBarIconActive").accessibilityLabel("Bolo, listening")
        default:
            Image("MenuBarIcon").accessibilityLabel("Bolo")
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
        show(id: "onboarding", title: "Set up Bolo", size: NSSize(width: 660, height: 780)) {
            OnboardingView()
        }
    }

    func showSettings() {
        show(id: "settings", title: "Bolo Settings", size: NSSize(width: 860, height: 640)) {
            SettingsView()
        }
    }

    private func show<V: View>(id: String, title: String, size: NSSize, @ViewBuilder content: () -> V) {
        // Headless runs (performance measurement, CI) never open windows or take focus.
        if Headless.isOn { return }
        NSApp.activate()
        if let existing = windows[id] {
            existing.makeKeyAndOrderFront(nil)
            return
        }
        let model = AppModel.shared
        let root = content()
            .environment(model)
            .modelContainer(model.container)
            .boloTint()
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
