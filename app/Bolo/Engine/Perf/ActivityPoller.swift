import AppKit

/// Runs a once-a-second refresh only while someone could see it: while one of Bolo's windows
/// (the menu panel, Settings, onboarding) is key, or while `needsPolling` says so (a permission
/// is still missing, so the onboarding and hotkey can react as soon as it's granted).
/// At idle with everything granted there is no timer at all.
@MainActor
final class ActivityPoller {
    private var timer: Timer?
    private var observers: [NSObjectProtocol] = []
    private let tick: @MainActor () -> Void
    private let needsPolling: @MainActor () -> Bool

    init(needsPolling: @escaping @MainActor () -> Bool, tick: @escaping @MainActor () -> Void) {
        self.needsPolling = needsPolling
        self.tick = tick
    }

    func start() {
        let center = NotificationCenter.default
        for name in [NSWindow.didBecomeKeyNotification, NSApplication.didBecomeActiveNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.tick() // fresh numbers the moment the menu or a window opens
                    self?.update()
                }
            })
        }
        for name in [NSWindow.didResignKeyNotification, NSWindow.willCloseNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                // The next key window (if any) is set after this notification; look once it settles.
                DispatchQueue.main.async { MainActor.assumeIsolated { self?.update() } }
            })
        }
        update()
    }

    /// Starts or stops the timer to match whether anything needs it.
    func update() {
        // Headless measurement runs can't be granted permissions; they stand in for a set-up Mac.
        let wanted = (needsPolling() && !Headless.isOn) || NSApp.keyWindow != nil
        if wanted, timer == nil {
            let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.tick()
                    self?.update()
                }
            }
            timer.tolerance = 0.25 // lets macOS batch the wakeup with others
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        } else if !wanted, let timer {
            timer.invalidate()
            self.timer = nil
        }
    }

    var isRunning: Bool { timer != nil }
}
