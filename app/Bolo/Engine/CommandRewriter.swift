import Foundation
import FoundationModels

/// Command mode's editor: applies a spoken instruction ("make this shorter", "more formal",
/// "fix the grammar", "turn into bullet points") to selected text with Apple's on-device
/// Foundation Models. Nothing leaves the Mac.
///
/// English only for now: in the cleanup benchmark the on-device model translated Hinglish into
/// English instead of editing it, so Hinglish selections are refused up front.
enum CommandRewriter {
    enum Failure: LocalizedError, Equatable {
        case hinglish
        case unavailable(String)
        case refused
        case empty

        var errorDescription: String? {
            switch self {
            case .hinglish: "Command mode works in English only for now"
            case .unavailable(let why): why
            case .refused: "Apple Intelligence declined to edit this text"
            case .empty: "Couldn't rewrite that, try saying it another way"
            }
        }
    }

    static let instructions = """
    You are a careful writing assistant. The user has selected some text and asked for a \
    change. Carry out the request on that text. The result must clearly reflect the request: \
    shorter really is shorter, formal really is formal, bullet points really are a list.
    Keep names, numbers, dates and facts, and keep the text's language.
    Give only the changed text, with nothing before or after it.
    """

    /// Adds a hint for common requests the small model tends to under-do.
    static func prompt(text: String, instruction: String) -> String {
        let lower = instruction.lowercased()
        var hint = ""
        if lower.contains("bullet") || lower.contains("list") {
            hint = "\nWrite one short bullet per idea, each line starting with \"- \"."
        } else if lower.contains("short") || lower.contains("concise") || lower.contains("trim") {
            hint = "\nAim for about half as many words."
        } else if lower.contains("grammar") || lower.contains("spelling") || lower.contains("typo") {
            hint = "\nFix only mistakes; change nothing else."
        }
        return """
        Request: \(instruction)\(hint)

        Selected text:
        \"\"\"
        \(text)
        \"\"\"
        """
    }

    /// Whether the on-device model can run here, or why not.
    static var availabilityProblem: String? {
        switch SystemLanguageModel.default.availability {
        case .available: nil
        case .unavailable(.appleIntelligenceNotEnabled): "Turn on Apple Intelligence to use command mode"
        case .unavailable(.modelNotReady): "Apple Intelligence is still downloading, try again soon"
        case .unavailable(.deviceNotEligible): "Command mode needs a Mac with Apple Intelligence"
        case .unavailable: "Apple Intelligence isn't available right now"
        }
    }

    /// - Parameter variation: sample more freely, for "Try again".
    static func rewrite(_ text: String, instruction: String, variation: Bool = false) async throws -> String {
        if LanguageGuess.isHinglish(text) || LanguageGuess.isHinglish(instruction) { throw Failure.hinglish }
        if let problem = availabilityProblem { throw Failure.unavailable(problem) }

        let session = LanguageModelSession(instructions: instructions)
        let prompt = prompt(text: text, instruction: instruction)
        let options = variation
            ? GenerationOptions(sampling: .random(probabilityThreshold: 0.9), temperature: 0.9)
            : GenerationOptions(temperature: 0.2)
        let output: String
        do {
            output = try await session.respond(to: prompt, options: options).content
        } catch let error as LanguageModelSession.GenerationError {
            if case .guardrailViolation = error { throw Failure.refused }
            if case .refusal = error { throw Failure.refused }
            throw Failure.unavailable(error.localizedDescription)
        }
        let cleaned = tidy(output, original: text)
        guard !cleaned.isEmpty else { throw Failure.empty }
        return cleaned
    }

    /// Strips what models add around the answer: a "Here's…:" lead-in and wrapping quotes.
    /// Keeps a trailing newline if the selection had one, so Replace doesn't join lines.
    static func tidy(_ output: String, original: String) -> String {
        var s = output.trimmingCharacters(in: .whitespacesAndNewlines)
        if let firstBreak = s.firstIndex(of: "\n") {
            let firstLine = s[..<firstBreak].lowercased()
            if firstLine.hasSuffix(":"), firstLine.hasPrefix("here") || firstLine.hasPrefix("sure") || firstLine.contains("rewritten") {
                s = String(s[s.index(after: firstBreak)...]).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        if s.hasPrefix("\"\"\"") && s.hasSuffix("\"\"\"") && s.count > 6 {
            s = String(s.dropFirst(3).dropLast(3)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        for (open, close) in [("\"", "\""), ("“", "”"), ("'", "'")] where s.count > 1 && s.hasPrefix(open) && s.hasSuffix(close) {
            let inner = String(s.dropFirst().dropLast())
            if !inner.contains(open) && !inner.contains(close) { s = inner }
        }
        if original.hasSuffix("\n") && !s.hasSuffix("\n") { s += "\n" }
        return s
    }

    /// Words, as the card counts them.
    static func wordCount(_ text: String) -> Int {
        text.split { $0.isWhitespace || $0.isNewline }.filter { $0.contains { $0.isLetter || $0.isNumber } }.count
    }
}
