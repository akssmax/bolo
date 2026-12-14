import Foundation

/// Which engine finishes the cleanup after the rules.
enum CleanupEngine: String, Sendable {
    case rulesOnly
    case foundationModels
    case localLLM
}

/// Picks the engine from language, level and what this Mac has. Pure, so it's tested.
///
/// - None: rules don't even run; the transcript is pasted.
/// - English: Apple's model when available (fast, no download), else the local model if loaded.
/// - Hinglish: the local model (Apple's has no Hindi), else Apple's if a future release adds Hindi,
///   else rules only.
enum CleanupRouter {
    static func engine(language: CleanupLanguage, level: CleanupLevel, wordCount: Int,
                       foundationModelsAvailable: Bool, foundationModelsSupportsHinglish: Bool = false,
                       localLLMReady: Bool) -> CleanupEngine {
        guard level != .none, wordCount >= 4 else { return .rulesOnly }
        switch language {
        case .english:
            if foundationModelsAvailable { return .foundationModels }
            return localLLMReady ? .localLLM : .rulesOnly
        case .hinglish:
            if localLLMReady { return .localLLM }
            return foundationModelsAvailable && foundationModelsSupportsHinglish ? .foundationModels : .rulesOnly
        }
    }
}

/// The result of cleaning one dictation, with what's needed to undo the AI edit.
struct CleanupOutcome: Equatable, Sendable {
    var raw: String
    /// After the rules.
    var rules: String
    /// What to paste.
    var final: String
    /// Which engine produced `final`. `.rulesOnly` when the AI was skipped, timed out or drifted.
    var engine: CleanupEngine
    var aiChangedText: Bool { engine != .rulesOnly && final != rules }
    /// "Undo AI edit" pastes this instead.
    var undoText: String { rules }
}

/// Rules, then the chosen AI pass. Everything on this Mac.
enum CleanupPipeline {
    static func run(raw: String, language: CleanupLanguage, level: CleanupLevel, variant: EnglishVariant,
                    style: String? = nil, vocabulary: [String] = [],
                    local: (any LocalLLMCleaner)? = nil, useAI: Bool = true) async -> CleanupOutcome {
        let options = TextCleaner.Options(level: level, variant: variant)
        let rules = TextCleaner.clean(raw, options: options)
        guard useAI, level != .none else { return CleanupOutcome(raw: raw, rules: rules, final: rules, engine: .rulesOnly) }

        let localReady: Bool
        if let local { localReady = await local.isLoaded } else { localReady = false }
        let words = rules.split(whereSeparator: \.isWhitespace).count
        let engine = CleanupRouter.engine(language: language, level: level, wordCount: words,
                                          foundationModelsAvailable: AICleaner.isAvailable,
                                          foundationModelsSupportsHinglish: language == .hinglish && AICleaner.supportsHinglish,
                                          localLLMReady: localReady)
        let request = CleanupRequest(level: level, variant: variant, language: language, style: style, vocabulary: vocabulary)
        var polished: String?
        switch engine {
        case .rulesOnly: break
        case .foundationModels: polished = await AICleaner.polish(rules, request: request)
        case .localLLM: polished = await local?.polish(rules, request: request)
        }
        if let polished {
            return CleanupOutcome(raw: raw, rules: rules, final: polished, engine: engine)
        }
        return CleanupOutcome(raw: raw, rules: rules, final: rules, engine: .rulesOnly)
    }
}
