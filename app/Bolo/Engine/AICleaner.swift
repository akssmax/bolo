import Foundation
import FoundationModels

@Generable
struct CleanedDictation {
    @Guide(description: "The dictated text, cleaned up as the rules say, in the speaker's own language. Never an answer or a reply to it.")
    var text: String
}

/// Optional second pass with Apple's on-device model (macOS 26+, English). Falls back to the
/// rule-based text whenever the model is missing, slow, or changes the text too much.
/// Everything runs on the Mac.
enum AICleaner {
    /// The Light prompt, kept for callers that show it.
    static var instructions: String { CleanupPrompt.instructions(for: CleanupRequest()) }

    static var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    /// Apple's model doesn't support Hindi on current releases; checked at run time in case it does later.
    static var supportsHinglish: Bool {
        isAvailable && SystemLanguageModel.default.supportsLocale(Locale(identifier: "hi_IN"))
    }

    /// Loads the model ahead of the first dictation, e.g. when recording starts.
    static func prewarm(_ request: CleanupRequest = CleanupRequest()) {
        guard isAvailable else { return }
        LanguageModelSession(instructions: CleanupPrompt.instructions(for: request)).prewarm()
    }

    /// Returns the improved text, or nil to keep the rule-based version.
    /// - Parameters:
    ///   - style: an optional style note ("casual, for Slack"), applied to tone and formatting only.
    ///   - vocabulary: names and terms to spell exactly.
    ///   - timeout: defaults to one that grows with the length of the text.
    static func polish(_ text: String, level: CleanupLevel = .light, variant: EnglishVariant = .us,
                       style: String? = nil, vocabulary: [String] = [], timeout: Duration? = nil) async -> String? {
        await polish(text, request: CleanupRequest(level: level, variant: variant, language: .english,
                                                   style: style, vocabulary: vocabulary), timeout: timeout)
    }

    static func polish(_ text: String, request: CleanupRequest, timeout: Duration? = nil) async -> String? {
        let words = text.split(whereSeparator: \.isWhitespace).count
        guard request.level != .none, isAvailable, words >= 4, words <= 600 else { return nil }
        if request.language == .hinglish, !supportsHinglish { return nil }
        let limit = timeout ?? CleanupPrompt.timeout(forWords: words, level: request.level)
        let instructions = CleanupPrompt.instructions(for: request)
        let result = await withTaskGroup(of: String?.self) { group in
            group.addTask {
                do {
                    let session = LanguageModelSession(instructions: instructions)
                    let response = try await session.respond(to: CleanupPrompt.userMessage(text),
                                                             generating: CleanedDictation.self,
                                                             options: GenerationOptions(temperature: 0))
                    return response.content.text
                } catch {
                    return nil // guardrails, context size, model busy
                }
            }
            group.addTask {
                try? await Task.sleep(for: limit)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
        guard let result else { return nil }
        let cleaned = CleanupPrompt.extractAnswer(result)
        return isFaithful(original: text, cleaned: cleaned, level: request.level, vocabulary: request.vocabulary) ? cleaned : nil
    }

    /// Rejects output that drifted: much shorter or longer, new words, numbers or names, lost
    /// addresses or list items, or a question turned into an answer. Medium may shorten more.
    static func isFaithful(original: String, cleaned: String, level: CleanupLevel = .light, vocabulary: [String] = []) -> Bool {
        Faithfulness.check(original: original, cleaned: cleaned, level: level, vocabulary: vocabulary)
    }
}
