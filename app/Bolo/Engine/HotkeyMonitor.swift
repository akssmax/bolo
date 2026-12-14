import AppKit
import CoreGraphics

/// Watches the keyboard with a CGEventTap on its own thread and reports transitions of the
/// dictation key. Every event is passed straight through, untouched and unbuffered; the one
/// exception is Space pressed *while the dictation key is held* (the hands-free chord), which
/// is ours and so is not typed into the app.
///
/// Two more chords are ours and swallowed: ⌃⌘V (paste the last dictation again) and Control
/// held together with the dictation key, which turns that dictation into a command-mode edit.
///
/// Needs Accessibility permission. `start()` returns false until it's granted.
final class HotkeyMonitor: @unchecked Sendable {
    enum Event {
        case down, up, space, otherKey, escape
        /// ⌃⌘V: paste the last dictation again.
        case pasteLast
    }

    /// Delivered on the main thread.
    var onEvent: (@MainActor (Event) -> Void)?

    private let lock = NSLock()
    private var _choice: HotkeyChoice = .fn
    /// Read on the tap thread: whether to report other key presses (only while dictating).
    private var _listening = false
    private var triggerDown = false
    private var swallowedSpace = false
    private var _controlWithTrigger = false
    private var _pasteKeyCode: Int64 = 9 // kVK_ANSI_V; set from the current layout
    private var swallowedPaste = false

    private var tap: CFMachPort?
    private var thread: Thread?
    private var runLoop: CFRunLoop?

    var choice: HotkeyChoice {
        get { lock.withLock { _choice } }
        set { lock.withLock { _choice = newValue; triggerDown = false } }
    }

    /// Set while a dictation is running, so Esc and other keys are reported.
    var listening: Bool {
        get { lock.withLock { _listening } }
        set { lock.withLock { _listening = newValue } }
    }

    /// Whether Control was held at any moment while the dictation key was down (command mode).
    /// Reset each time the key goes down.
    var controlWithTrigger: Bool { lock.withLock { _controlWithTrigger } }

    /// The key code that types "v" on the current layout, for ⌃⌘V.
    var pasteKeyCode: Int64 {
        get { lock.withLock { _pasteKeyCode } }
        set { lock.withLock { _pasteKeyCode = newValue } }
    }

    var isRunning: Bool { tap != nil }

    @discardableResult
    func start() -> Bool {
        if tap != nil { return true }
        guard AXIsProcessTrusted() else { return false }
        let mask: CGEventMask = (1 << CGEventType.flagsChanged.rawValue)
            | (1 << CGEventType.keyDown.rawValue)
            | (1 << CGEventType.keyUp.rawValue)
        let info = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap,
                                          place: .headInsertEventTap,
                                          options: .defaultTap,
                                          eventsOfInterest: mask,
                                          callback: hotkeyTapCallback,
                                          userInfo: info) else { return false }
        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        let ready = DispatchSemaphore(value: 0)
        let thread = Thread { [weak self] in
            let rl = CFRunLoopGetCurrent()
            self?.runLoop = rl
            CFRunLoopAddSource(rl, source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            ready.signal()
            CFRunLoopRun()
        }
        thread.name = "Bolo hotkey tap"
        thread.qualityOfService = .userInteractive
        thread.start()
        ready.wait()
        self.thread = thread
        return true
    }

    func stop() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let runLoop { CFRunLoopStop(runLoop) }
        tap = nil
        runLoop = nil
        thread = nil
    }

    /// Runs on the tap thread. Must be quick: returns the event (or nil to swallow it).
    fileprivate func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }

        var report: Event?
        var swallow = false
        lock.withLock {
            switch type {
            case .flagsChanged:
                let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
                let down = Self.isTriggerDown(choice: _choice, flags: event.flags, keyCode: keyCode, wasDown: triggerDown)
                if down != triggerDown {
                    triggerDown = down
                    report = down ? .down : .up
                    if down { _controlWithTrigger = false }
                }
                // Control is part of the Control-Option trigger itself, so no command chord there.
                if triggerDown, _choice != .controlOption, event.flags.contains(.maskControl) {
                    _controlWithTrigger = true
                }
            case .keyDown:
                let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
                let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
                let flags = event.flags
                if keyCode == _pasteKeyCode, flags.contains(.maskControl), flags.contains(.maskCommand),
                   !flags.contains(.maskAlternate), !flags.contains(.maskShift), !triggerDown {
                    swallow = true
                    swallowedPaste = true
                    if !isRepeat { report = .pasteLast }
                } else if keyCode == 49, triggerDown { // Space while holding the key: hands-free chord
                    swallow = true
                    swallowedSpace = true
                    if !isRepeat { report = .space }
                } else if triggerDown || _listening {
                    if !isRepeat { report = keyCode == 53 ? .escape : .otherKey }
                }
            case .keyUp:
                let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
                if keyCode == 49, swallowedSpace {
                    swallow = true
                    swallowedSpace = false
                } else if keyCode == _pasteKeyCode, swallowedPaste {
                    swallow = true
                    swallowedPaste = false
                }
            default:
                break
            }
        }
        if let report, let onEvent {
            DispatchQueue.main.async { MainActor.assumeIsolated { onEvent(report) } }
        }
        return swallow ? nil : Unmanaged.passUnretained(event)
    }

    // Device-specific modifier bits (IOKit NX_DEVICE…KEYMASK).
    private static let rightOptionBit: UInt64 = 0x40
    private static let rightCommandBit: UInt64 = 0x10

    /// Whether the chosen key is down after this flagsChanged event.
    static func isTriggerDown(choice: HotkeyChoice, flags: CGEventFlags, keyCode: Int64, wasDown: Bool) -> Bool {
        switch choice {
        case .fn:
            // keyCode 63 is the fn/Globe key itself; other modifier changes keep its state.
            if keyCode == 63 { return flags.contains(.maskSecondaryFn) }
            return wasDown && flags.contains(.maskSecondaryFn)
        case .rightOption:
            return flags.contains(.maskAlternate) && (flags.rawValue & rightOptionBit) != 0
        case .rightCommand:
            return flags.contains(.maskCommand) && (flags.rawValue & rightCommandBit) != 0
        case .controlOption:
            return flags.contains(.maskControl) && flags.contains(.maskAlternate)
                && !flags.contains(.maskCommand) && !flags.contains(.maskShift)
        }
    }
}

private func hotkeyTapCallback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent, userInfo: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(userInfo).takeUnretainedValue()
    return monitor.handle(type: type, event: event)
}
