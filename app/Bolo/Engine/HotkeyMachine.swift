import Foundation

/// What the user can pick as the dictation key.
enum HotkeyChoice: String, CaseIterable, Identifiable, Codable {
    case fn
    case rightOption
    case rightCommand
    case controlOption

    var id: String { rawValue }

    var label: String {
        switch self {
        case .fn: "fn / 🌐"
        case .rightOption: "Right ⌥ Option"
        case .rightCommand: "Right ⌘ Command"
        case .controlOption: "⌃ Control + ⌥ Option"
        }
    }

    /// Short key caps for the menu, e.g. ["fn"] or ["⌃", "⌥"].
    var keyCaps: [String] {
        switch self {
        case .fn: ["fn"]
        case .rightOption: ["right ⌥"]
        case .rightCommand: ["right ⌘"]
        case .controlOption: ["⌃", "⌥"]
        }
    }
}

/// Turns raw key transitions into dictation actions. Pure logic, no timers, unit-tested.
///
/// - Hold the key: record while held, insert on release.
/// - Double-tap the key: hands-free; tap once more to stop.
/// - Key + Space while holding: switch to hands-free, so you can let go.
/// - Any other key while holding (e.g. fn+arrow): it was a shortcut, so cancel quietly.
/// - Esc during hands-free: cancel.
struct HotkeyMachine {
    enum Input: Equatable {
        case down(TimeInterval)
        case up(TimeInterval)
        case space
        case otherKey
        case escape
    }

    enum Action: Equatable {
        case none
        /// Start recording in hold mode.
        case start
        /// Start recording in hands-free mode.
        case startHandsFree
        /// Already recording; keep going after the key is released.
        case lockHandsFree
        /// Stop and insert the text.
        case stop
        /// Stop and throw the audio away.
        case cancel
        /// A short tap: throw away, and wait to see if a second tap follows.
        case discardTap
    }

    enum State: Equatable {
        case idle
        case holding(since: TimeInterval)
        /// Key + Space switched to hands-free while the key is still down.
        case holdingLocked
        /// Released after a short tap; a second press soon after means hands-free.
        case afterTap(at: TimeInterval)
        case handsFree
        /// Key went down to stop hands-free; ignore until it comes up.
        case stopping
        /// The key was used for another shortcut; ignore until it comes up.
        case suppressed
    }

    /// A press shorter than this is a tap, not a hold.
    var tapMaxDuration: TimeInterval = 0.25
    /// Two taps closer than this are a double-tap.
    var doubleTapWindow: TimeInterval = 0.40

    private(set) var state: State = .idle

    /// Whether the key is down as far as the machine knows.
    var isRecording: Bool {
        switch state {
        case .holding, .holdingLocked, .handsFree: true
        default: false
        }
    }

    var isHandsFree: Bool {
        state == .handsFree || state == .holdingLocked
    }

    mutating func handle(_ input: Input) -> Action {
        switch (state, input) {
        case (.idle, .down(let t)):
            state = .holding(since: t)
            return .start

        case (.afterTap(let at), .down(let t)):
            if t - at <= doubleTapWindow {
                state = .handsFree
                return .startHandsFree
            }
            state = .holding(since: t)
            return .start

        case (.holding(let since), .up(let t)):
            if t - since < tapMaxDuration {
                state = .afterTap(at: t)
                return .discardTap
            }
            state = .idle
            return .stop

        case (.holding, .space):
            state = .holdingLocked
            return .lockHandsFree

        case (.holding, .otherKey), (.holding, .escape):
            state = .suppressed
            return .cancel

        case (.holdingLocked, .up):
            state = .handsFree
            return .none

        case (.holdingLocked, .escape):
            state = .suppressed
            return .cancel

        case (.handsFree, .down):
            state = .stopping
            return .stop

        case (.handsFree, .escape):
            state = .idle
            return .cancel

        case (.stopping, .up), (.suppressed, .up):
            state = .idle
            return .none

        case (.afterTap, .up):
            state = .idle
            return .none

        default:
            return .none
        }
    }

    /// The UI stopped or cancelled the recording (Done/Cancel buttons, errors).
    mutating func reset() {
        switch state {
        case .holding, .holdingLocked, .stopping:
            state = .suppressed // the key is still down
        case .afterTap:
            // A discarded short tap: AppModel cancels the throwaway recording and calls
            // reset(). Keep waiting for the second tap, or double-tap could never start.
            break
        default:
            state = .idle
        }
    }
}
