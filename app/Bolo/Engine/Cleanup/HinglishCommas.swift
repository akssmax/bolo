import AppKit

/// Undoes the comma after every word that Apple's en-IN recogniser adds to Hindi it doesn't know.
///
/// It hears "aap kya kar rahe ho, America ka bata do zara" as a string of one-word phrases and
/// punctuates each: "Aap, Kya, Kar, Rei, America, Bata, Engi, Jara." This joins such a run back
/// into one phrase and lowercases its words, keeping capitals for names ("America", "Priya") and
/// acronyms ("AI"). A real list ("Doodh, anda, bread aur chai") is left alone: Apple only
/// capitalises every piece when it has split words this way.
enum HinglishCommas {
    /// Pieces of at most this many words count as split-off words.
    static let shortPiece = 2
    /// A run needs this many capitalised short pieces in a row.
    static let minimumRun = 3

    static func fix(_ text: String, isName: (String) -> Bool = SpellingNames.isName) -> String {
        sentences(of: text).map { fixSentence($0, isName: isName) }.joined()
    }

    private static func fixSentence(_ sentence: String, isName: (String) -> Bool) -> String {
        let pieces = sentence.components(separatedBy: ",")
        guard pieces.count >= minimumRun else { return sentence }
        func isSplitWord(_ piece: String) -> Bool {
            let words = piece.split(separator: " ")
            guard (1...shortPiece).contains(words.count), let first = words[0].first(where: \.isLetter) else { return false }
            return first.isUppercase
        }
        var out: [String] = []
        var i = 0
        while i < pieces.count {
            var j = i
            while j < pieces.count, isSplitWord(pieces[j]) { j += 1 }
            if j - i >= minimumRun {
                let words = pieces[i..<j].flatMap { $0.split(separator: " ").map(String.init) }
                let atStart = i == 0
                let joined = words.enumerated().map { index, word in
                    atStart && index == 0 ? word : lowered(word, isName: isName)
                }.joined(separator: " ")
                let lead = pieces[i].prefix(while: { $0 == " " || $0 == "\n" })
                out.append(lead + joined)
                i = j
            } else {
                out.append(pieces[i])
                i += 1
            }
        }
        return out.joined(separator: ",")
    }

    private static func lowered(_ word: String, isName: (String) -> Bool) -> String {
        let letters = word.filter(\.isLetter)
        if letters == "I" || (letters.count > 1 && letters == letters.uppercased()) { return word }
        if isName(letters) { return word }
        return word.lowercased()
    }

    /// Splits after ". ", "? ", "! " and new lines, keeping every character.
    private static func sentences(of text: String) -> [String] {
        var result: [String] = []
        var current = ""
        var previous: Character?
        for c in text {
            if let p = previous, ".?!".contains(p), c == " " || c == "\n" {
                result.append(current)
                current = ""
            } else if c == "\n", !current.isEmpty {
                result.append(current)
                current = ""
            }
            current.append(c)
            previous = c
        }
        if !current.isEmpty { result.append(current) }
        return result
    }
}

/// Whether a word is a name, by asking the system speller: it accepts "America" and "Priya"
/// only with a capital letter. Runs on the main thread, where NSSpellChecker is safe.
enum SpellingNames {
    static func isName(_ word: String) -> Bool {
        guard word.count > 1 else { return false }
        if Thread.isMainThread { return check(word) }
        return DispatchQueue.main.sync { check(word) }
    }

    private static func check(_ word: String) -> Bool {
        accepted(word) && !accepted(word.lowercased())
    }

    private static func accepted(_ word: String) -> Bool {
        NSSpellChecker.shared.checkSpelling(of: word, startingAt: 0, language: "en", wrap: false,
                                            inSpellDocumentWithTag: 0, wordCount: nil).location == NSNotFound
    }
}
