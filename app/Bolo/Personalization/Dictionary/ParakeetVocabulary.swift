import FluidAudio
import Foundation

/// Dictionary boosting for Parakeet v2 through FluidAudio 0.18.7's CTC vocabulary rescoring.
///
/// What FluidAudio 0.18.7 offers (read from its sources):
/// - `AsrManager.setCustomVocabulary(_:)`: decode-time biasing, but only for v3-family models;
///   Parakeet **v2 ignores it** (FluidAudio logs "Custom vocabulary needs a v3-family model").
/// - `VocabularyBoostingSession`: runs a separate Parakeet CTC 110M encoder over the same audio
///   and swaps a transcript word for a dictionary term only when the CTC model hears the term
///   better ("Separate CTC Encoder", works with v2). It needs that encoder on disk: ~97.5 MB,
///   downloaded once from Hugging Face by `CtcModels.download()` (like Parakeet itself),
///   then offline. ~+64 MB memory while loaded. `CustomVocabularyTerm.aliases` are stored but
///   not used for matching, so "sounds like" stays with `DictionaryApplier`.
///
/// This helper never downloads on its own: call `downloadModel` only from a user action
/// (e.g. a "Use dictionary with Parakeet (98 MB)" button in Models settings).
@MainActor
final class ParakeetVocabulary {
    private var session: VocabularyBoostingSession?
    private var models: CtcModels?
    private var configuredTerms: [String] = []

    /// Where FluidAudio keeps the CTC encoder.
    static var modelDirectory: URL { CtcModels.defaultCacheDirectory(for: .ctc110m) }

    /// The CTC encoder is on disk, so boosting works offline.
    static var isModelDownloaded: Bool { CtcModels.modelsExist(at: modelDirectory) }

    var isConfigured: Bool { session != nil }

    /// Downloads the CTC encoder (~97.5 MB) from Hugging Face. Network: call only when the user asks.
    static func downloadModel(progress: (@Sendable (Double) -> Void)? = nil) async throws {
        try await CtcModels.download(variant: .ctc110m) { p in progress?(p.fractionCompleted) }
    }

    /// Builds (or rebuilds when the words changed) the boosting session from dictionary hints,
    /// e.g. `DictionaryStore.shared.vocabularyHints(for: .parakeet)`. Does nothing, offline,
    /// if the CTC encoder isn't downloaded. An empty list turns boosting off.
    func configure(hints: [String]) async throws {
        guard hints != configuredTerms || session == nil else { return }
        guard !hints.isEmpty, Self.isModelDownloaded else {
            session = nil
            configuredTerms = []
            return
        }
        let models: CtcModels
        if let loaded = self.models {
            models = loaded
        } else {
            models = try await CtcModels.load(from: Self.modelDirectory, variant: .ctc110m)
            self.models = models
        }
        let vocabulary = CustomVocabularyContext(terms: hints.map { CustomVocabularyTerm(text: $0) })
        // Dictation settings from FluidAudio's own guidance (#967): a wrong swap costs more than a
        // miss, so cbw 0 and similarity 0.7.
        session = try await VocabularyBoostingSession(
            vocabulary: vocabulary, ctcModels: models,
            thresholds: .init(cbw: 0, minSimilarity: 0.7))
        configuredTerms = hints
    }

    /// Frees the CTC encoder (~64 MB).
    func unload() {
        session = nil
        models = nil
        configuredTerms = []
    }

    /// The transcript with dictionary terms the audio supports swapped in, or `result.text`
    /// unchanged when boosting is off or finds nothing. `audio` is the exact 16 kHz buffer that
    /// was transcribed (including Bolo's padding), so token timings line up.
    func rescore(_ result: ASRResult, audio: [Float]) async -> String {
        guard let session, let timings = result.tokenTimings, !timings.isEmpty else { return result.text }
        guard session.hasCTCRescoringCandidates(text: result.text, tokenTimings: timings) else { return result.text }
        guard let output = await session.rescore(text: result.text, tokenTimings: timings, audioSamples: audio),
              output.wasModified else { return result.text }
        return output.text
    }
}
