import AppKit
import Sparkle

/// Sparkle 2 auto-updates. Bolo isn't sandboxed, so Sparkle installs updates itself (no XPC
/// installer services needed). Updates are checked against SUFeedURL and must be signed with
/// the EdDSA key whose public half is SUPublicEDKey in Info.plist.
/// Automatic checks follow Sparkle's default: it asks on the second launch.
@MainActor
final class Updater: NSObject, SPUStandardUserDriverDelegate {
    static let shared = Updater()

    private var controller: SPUStandardUpdaterController?

    /// Starts the updater. Skipped in unit tests.
    func start() {
        // Headless and self-test launches never check for updates, so they can't show an alert
        // or come to the front.
        guard controller == nil, !Headless.isOn, SelfTest.audioPath == nil else { return }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: self)
    }

    var canCheckForUpdates: Bool { controller?.updater.canCheckForUpdates ?? false }

    func checkForUpdates() {
        NSApp.activate()
        controller?.checkForUpdates(nil)
    }

    // A menu-bar app has no Dock icon, so a scheduled update alert could open behind other
    // windows. Gentle reminders let Sparkle show it without stealing focus at a bad moment.
    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    nonisolated func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        Task { @MainActor in if !Headless.isOn { NSApp.activate() } }
    }
}
