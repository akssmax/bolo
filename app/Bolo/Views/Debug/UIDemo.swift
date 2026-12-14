#if DEBUG
import AppKit
import SwiftUI

/// Debug-only harness for screenshots. Opens a window instead of starting dictation:
///
///     BOLO_UI_DEMO=settings|onboarding|menu  BOLO_APPEARANCE=light|dark  Bolo -settingsSection models
///
/// `menu` shows the menu dropdown in a plain glass panel (the real one needs a click on the
/// status item).
@MainActor
enum UIDemo {
    private static var panel: NSPanel?

    static func runIfRequested() -> Bool {
        let env = ProcessInfo.processInfo.environment
        switch env["BOLO_APPEARANCE"] {
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        default: break
        }
        guard let demo = env["BOLO_UI_DEMO"] else { return false }
        let model = AppModel.shared
        switch demo {
        case "settings": WindowManager.shared.showSettings()
        case "onboarding": WindowManager.shared.showOnboarding()
        case "menu":
            let root = MenuView()
                .environment(model)
                .modelContainer(model.container)
                .glassEffect(.regular, in: .rect(cornerRadius: 22))
                .padding(30)
            let host = NSHostingView(rootView: root)
            let size = host.fittingSize
            let p = NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hasShadow = false
            p.level = .floating
            p.contentView = host
            p.title = "Bolo Menu Demo"
            p.center()
            p.orderFrontRegardless()
            panel = p
        default: return false
        }
        return true
    }
}
#endif
