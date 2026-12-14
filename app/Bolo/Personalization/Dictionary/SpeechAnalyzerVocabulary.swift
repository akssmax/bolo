import Foundation
import Speech

/// Passing dictionary words to Apple's SpeechAnalyzer (macOS 26).
///
/// The API is `AnalysisContext.contextualStrings[.general] = [words]`, set with
/// `SpeechAnalyzer.setContext(_:)` before `start(…)` (or the `analysisContext:` init argument).
///
/// Measured on this Mac (macOS 27.2 SDK, en-US, `say` audio, same clip with and without context):
/// - `SpeechTranscriber` (what `AppleSpeechTranscriber` uses today) **ignores** contextual
///   strings: output identical ("Zarata", "fluid audio", "Bengaluru").
/// - `DictationTranscriber` **uses** them: "Zara" → "Zerodha", "fluid audio" → "FluidAudio",
///   "Bengala" → "Bengaluru", "parakeet" → "Parakeet". Words far from what was heard
///   ("Cuban needs" for Kubernetes) are not rescued; `DictionaryApplier` handles those.
///   Use the `.longDictation` preset: `.shortDictation` returned no final text in this test.
/// - A custom language model (`SFCustomLanguageModelData` with phrase counts →
///   `SFSpeechLanguageModel.prepareCustomLanguageModel` → `.customizedLanguage(modelConfiguration:)`)
///   made no difference in the same test, so it isn't used.
///
/// So to get engine-level hints, `AppleSpeechTranscriber` builds its module with
/// `makeModule(locale:)` when the dictionary has words, and calls `apply(_:to:)` on each analyser.
enum SpeechAnalyzerVocabulary {
    /// Apple doesn't document a limit; keep the list short and relevant.
    static let maxStrings = 100

    /// An analysis context carrying `hints` as general contextual strings.
    static func context(for hints: [String]) -> AnalysisContext {
        let context = AnalysisContext()
        let strings = Array(hints.prefix(maxStrings))
        if !strings.isEmpty { context.contextualStrings[.general] = strings }
        return context
    }

    /// Sets the hints on an analyser. Call after creating it and before `start(inputSequence:)`.
    static func apply(_ hints: [String], to analyzer: SpeechAnalyzer) async throws {
        guard !hints.isEmpty else { return }
        try await analyzer.setContext(context(for: hints))
    }

    /// A transcriber module that honours contextual strings, configured like Bolo's current
    /// `SpeechTranscriber(locale:transcriptionOptions: [], …)` plus punctuation (Dictation
    /// leaves punctuation out unless asked). Needs its own asset: run
    /// `AssetInventory.assetInstallationRequest(supporting: [module])` in `prepare` as today.
    static func makeModule(locale: Locale) -> DictationTranscriber {
        DictationTranscriber(locale: locale, contentHints: [],
                             transcriptionOptions: [.punctuation],
                             reportingOptions: [], attributeOptions: [])
    }

    /// The final text of a `DictationTranscriber`, collected like `AppleSpeechTranscriber` does
    /// for `SpeechTranscriber`.
    static func collectFinalText(of module: DictationTranscriber) async throws -> String {
        var pieces: [String] = []
        for try await result in module.results where result.isFinal {
            pieces.append(String(result.text.characters))
        }
        return pieces.joined(separator: " ")
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
