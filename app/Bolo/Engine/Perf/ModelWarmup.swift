import Foundation
import FoundationModels

/// Gets models ready before they're needed, so the wait after the key goes up is only the work itself.
enum ModelWarmup {
    /// Loads Apple's on-device language model and the cleanup instructions while the user is
    /// still speaking (called on key down), so the polish after key up doesn't pay for the load.
    /// Cheap when the model is already resident; a no-op when Apple Intelligence is off.
    static func prewarmCleanup() {
        guard AICleaner.isAvailable else { return }
        LanguageModelSession(instructions: AICleaner.instructions).prewarm()
    }
}

extension ParakeetTranscriber {
    /// Runs one short silent clip through the model right after it loads. The first inference
    /// on a freshly loaded Core ML model pays one-off set-up on the Neural Engine; this moves
    /// that cost from the user's first dictation to launch.
    func warmUp() async {
        guard isReady else { return }
        do {
            try await begin()
            append([Float](repeating: 0, count: 16_000))
            _ = try await finish()
        } catch {
            cancel()
        }
    }
}
