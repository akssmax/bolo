import AppKit

/// "Is this a real word?", answered by macOS's own spell checker (on this Mac, no network).
/// The applier asks only when a fuzzy match is about to change a word, so a real word that
/// isn't in `CommonWords` ("dither", "valid audio") is left alone while misrecognitions that
/// aren't words ("Kubernets", "Akshey") are still fixed. Answers are cached.
@MainActor
final class SystemLexicon {
    static let shared = SystemLexicon()

    /// Languages checked; a word known in any of them counts.
    var languages = ["en"]
    private var cache: [String: Bool] = [:]

    func isKnownWord(_ word: String) -> Bool {
        let w = word.lowercased()
        if let hit = cache[w] { return hit }
        let checker = NSSpellChecker.shared
        let known = languages.contains { language in
            checker.checkSpelling(of: w, startingAt: 0, language: language, wrap: false,
                                  inSpellDocumentWithTag: 0, wordCount: nil).location == NSNotFound
        }
        if cache.count > 5_000 { cache.removeAll() }
        cache[w] = known
        return known
    }
}
