import Foundation
import Synchronization

/// Fixes misrecognised words after speech recognition, using the personal dictionary.
///
/// Three kinds of match, over windows of 1–3 words, strongest first:
/// 1. **Sounds like**: the words equal one of an entry's `soundsLike` ("cooper netties" → "Kubernetes").
/// 2. **Spelling/casing**: the words equal the phrase ignoring case, spaces and hyphens
///    ("swiftui" → "SwiftUI", "fluid audio" → "FluidAudio", "zero dha" → "Zerodha").
/// 3. **Fuzzy**: close in edit distance and in sound ("Kubernets" → "Kubernetes", "Akshey" → "Akshay").
///
/// Conservative by design: a common English or Hinglish word is never changed by kinds 2 and 3,
/// fuzzy matches need words of at least 4 letters, a matching phonetic key and a high edit
/// similarity, and function words ("the", "in", "you") are never replaced on their own. Text is
/// never transliterated: Hinglish stays in Roman script.
///
/// Pure and thread-safe. Compiling the entries is cached, so calling `apply` on every dictation
/// costs well under 2 ms for 100 words and 500 entries.
enum DictionaryApplier {
    struct Options: Sendable, Equatable {
        /// Turn off kind 3 (fuzzy matching).
        var fuzzy = true
        /// Shortest single word, in letters, that fuzzy matching may change.
        var minFuzzyWordLength = 4
        /// Shortest phrase, in letters, that fuzzy matching may produce.
        var minFuzzyPhraseLength = 5
        /// Edit similarity (0…1) a fuzzy match needs when the phonetic keys are equal.
        var fuzzySimilarityWithSameSound = 0.7
        /// Edit similarity a fuzzy match needs when the phonetic keys only nearly match.
        var fuzzySimilarity = 0.8
        /// Fuzzy matching may produce starter-pack words. Off for Hinglish, where many Roman-script
        /// Hindi words aren't in any word list and a near-miss to a product name is likelier.
        var fuzzyPackEntries = true
        static let `default` = Options()
    }

    struct Replacement: Sendable, Equatable {
        enum Kind: String, Sendable { case soundsLike, spelling, fuzzy }
        /// The words that were replaced, as they were in the input.
        var original: String
        var replacement: String
        var entryID: UUID
        var kind: Kind
    }

    /// Returns `text` with dictionary fixes applied.
    ///
    /// - Parameter isKnownWord: Optional real-word check (e.g. `SystemLexicon.shared.isKnownWord`).
    ///   Asked only before a fuzzy change; a known word is never fuzzily replaced.
    static func apply(_ text: String, entries: [DictionaryEntry], options: Options = .default,
                      isKnownWord: ((String) -> Bool)? = nil) -> String {
        applyDetailed(text, entries: entries, options: options, isKnownWord: isKnownWord).text
    }

    /// Like `apply`, and also says what changed (for use counts and debugging).
    static func applyDetailed(_ text: String, entries: [DictionaryEntry], options: Options = .default,
                              isKnownWord: ((String) -> Bool)? = nil) -> (text: String, replacements: [Replacement]) {
        guard !entries.isEmpty, !text.isEmpty else { return (text, []) }
        return compiled(for: entries).apply(text, options: options, isKnownWord: isKnownWord)
    }

    // MARK: - Compiled dictionary (cached)

    private static let cache = Mutex<(fingerprint: Int, compiled: Compiled)?>(nil)

    static func compiled(for entries: [DictionaryEntry]) -> Compiled {
        var hasher = Hasher()
        hasher.combine(entries.count)
        for e in entries {
            hasher.combine(e.id)
            hasher.combine(e.phrase)
            hasher.combine(e.soundsLike)
            hasher.combine(e.source)
            hasher.combine(e.phraseOnly)
        }
        let fingerprint = hasher.finalize()
        if let hit = cache.withLock({ $0 }), hit.fingerprint == fingerprint { return hit.compiled }
        let compiled = Compiled(entries: entries)
        cache.withLock { $0 = (fingerprint, compiled) }
        return compiled
    }

    /// Lookup tables built once per dictionary version.
    final class Compiled: Sendable {
        struct FuzzyTarget: Sendable {
            let entry: Int
            let letters: [UInt32]
            let sound: [UInt32]
            /// Bit per letter a–z present, for a cheap lower bound on edit distance.
            let letterMask: UInt32
            let soundMask: UInt64
        }

        /// One bit per distinct scalar (folded into 32/64 bits). Each edit changes at most two
        /// bits, so `popcount(a ^ b) / 2` never exceeds the edit distance.
        static func mask32(_ s: [UInt32]) -> UInt32 { s.reduce(0) { $0 | (1 << ($1 % 32)) } }
        static func mask64(_ s: [UInt32]) -> UInt64 { s.reduce(0) { $0 | (1 << UInt64($1 % 64)) } }

        let ids: [UUID]
        let phrases: [String]
        /// Entries whose phrase alone never changes text (`DictionaryEntry.phraseOnly`).
        let phraseOnly: [Bool]
        /// Entries from a starter pack.
        let isPack: [Bool]
        /// soundsLike, by word key ("cooper netties") and joined key ("coopernetties").
        let soundsLike: [String: Int]
        /// Phrases, by word key and joined key.
        let spelling: [String: Int]
        /// Fuzzy targets bucketed by the first sound of their phonetic key.
        let fuzzy: [UInt32: [FuzzyTarget]]

        init(entries: [DictionaryEntry]) {
            ids = entries.map(\.id)
            phrases = entries.map(\.phrase)
            phraseOnly = entries.map(\.phraseOnly)
            isPack = entries.map { $0.source == .pack }
            var soundsLike: [String: Int] = [:]
            var spelling: [String: Int] = [:]
            var fuzzy: [UInt32: [FuzzyTarget]] = [:]
            // Added entries win over learned ones that share a key, and the user's own words win
            // over starter packs; earlier entries win ties.
            func rank(_ source: DictionaryEntry.Source) -> Int {
                switch source { case .added: 0; case .learned: 1; case .pack: 2 }
            }
            let order = entries.indices.sorted { a, b in
                let ra = rank(entries[a].source), rb = rank(entries[b].source)
                if ra != rb { return ra < rb }
                return a < b
            }
            for i in order {
                let entry = entries[i]
                let key = entry.key
                guard !key.isEmpty else { continue }
                let joined = key.replacingOccurrences(of: " ", with: "")
                if spelling[key] == nil { spelling[key] = i }
                if joined.count >= 4, spelling[joined] == nil { spelling[joined] = i }
                for alias in entry.soundsLike {
                    let a = DictionaryEntry.matchKey(alias)
                    guard !a.isEmpty, !CommonWords.functionWords.contains(a) else { continue }
                    if soundsLike[a] == nil { soundsLike[a] = i }
                    let aj = a.replacingOccurrences(of: " ", with: "")
                    if aj.count >= 4, soundsLike[aj] == nil { soundsLike[aj] = i }
                }
                let letters = Array(joined.unicodeScalars.map(\.value))
                if !entry.phraseOnly, letters.count >= DictionaryApplier.Options.default.minFuzzyPhraseLength {
                    let sound = Array(Phonetics.key(joined).unicodeScalars.map(\.value))
                    if let first = sound.first, sound.count >= 2 {
                        fuzzy[first, default: []].append(FuzzyTarget(entry: i, letters: letters, sound: sound,
                                                                      letterMask: Self.mask32(letters), soundMask: Self.mask64(sound)))
                    }
                }
            }
            self.soundsLike = soundsLike
            self.spelling = spelling
            self.fuzzy = fuzzy
        }

        // MARK: Applying

        private struct Word {
            let range: Range<String.Index>
            /// Lowercased letters and digits, apostrophes removed, trailing "'s" removed.
            let key: String
            /// Range of a trailing "'s" kept out of the match, if any.
            let possessive: Range<String.Index>?
            /// The gap before this word is plain spaces or a hyphen, so it can join a window.
            let joinsPrevious: Bool
            let isCommon: Bool
            let isFunction: Bool
        }

        private struct Candidate {
            let start: Int
            let count: Int
            let entry: Int
            let kind: Replacement.Kind?   // nil: already correct, protect these words
            let score: Double
        }

        func apply(_ text: String, options: Options, isKnownWord: ((String) -> Bool)? = nil) -> (text: String, replacements: [Replacement]) {
            let words = Self.words(in: text)
            guard !words.isEmpty else { return (text, []) }
            var candidates: [Candidate] = []

            for start in words.indices {
                var key = ""
                var joined = ""
                for count in 1...3 {
                    let end = start + count - 1
                    guard end < words.count else { break }
                    let w = words[end]
                    if count > 1 {
                        guard w.joinsPrevious, words[end - 1].possessive == nil else { break }
                        key += " "
                    }
                    key += w.key
                    joined += w.key
                    let window = words[start...end]
                    if let c = match(window: window, start: start, key: key, joined: joined, text: text,
                                     options: options, isKnownWord: isKnownWord) {
                        candidates.append(c)
                    }
                }
            }
            guard !candidates.isEmpty else { return (text, []) }

            // Best first; then earlier; then longer.
            candidates.sort {
                if $0.score != $1.score { return $0.score > $1.score }
                if $0.start != $1.start { return $0.start < $1.start }
                return $0.count > $1.count
            }
            var taken = [Bool](repeating: false, count: words.count)
            var chosen: [Candidate] = []
            for c in candidates {
                let span = c.start..<(c.start + c.count)
                guard !span.contains(where: { taken[$0] }) else { continue }
                for i in span { taken[i] = true }
                if c.kind != nil { chosen.append(c) }
            }
            guard !chosen.isEmpty else { return (text, []) }

            chosen.sort { $0.start > $1.start }   // replace from the end so ranges stay valid
            var out = text
            var replacements: [Replacement] = []
            for c in chosen {
                let first = words[c.start], last = words[c.start + c.count - 1]
                // A trailing "'s" stays: "kubernets's" → "Kubernetes's".
                let range = first.range.lowerBound..<(last.possessive?.lowerBound ?? last.range.upperBound)
                let original = String(text[range])
                var phrase = phrases[c.entry]
                // "Lack of …" at a sentence start → "Lakh …", "Ask cloud" → "Ask Claude": keep a
                // capital the text had when the phrase starts with a plain lowercase word.
                // ("macOS" and "iOS" keep their own casing.)
                let firstWord = phrase.prefix { !$0.isWhitespace }
                if firstWord == firstWord.lowercased(), let f = original.first, f.isUppercase, let p = phrase.first {
                    phrase = p.uppercased() + phrase.dropFirst()
                }
                guard original != phrase else { continue }
                out.replaceSubrange(range, with: phrase)
                replacements.append(Replacement(original: original, replacement: phrase, entryID: ids[c.entry], kind: c.kind!))
            }
            return (out, replacements.reversed())
        }

        private func match(window: ArraySlice<Word>, start: Int, key: String, joined: String,
                           text: String, options: Options, isKnownWord: ((String) -> Bool)?) -> Candidate? {
            let count = window.count
            let single = count == 1
            let first = window.first!, last = window.last!

            // 1. Sounds like (exact). Function words alone never match (guarded when compiling).
            if let e = soundsLike[key] ?? (count > 1 || joined.count >= 4 ? soundsLike[joined] : nil) {
                return Candidate(start: start, count: count, entry: e, kind: .soundsLike, score: 3 + Double(count) * 0.01)
            }

            // 2. Spelling and casing.
            if let e = spelling[key] ?? spelling[joined] {
                let surface = String(text[first.range.lowerBound..<(last.possessive?.lowerBound ?? last.range.upperBound)])
                if surface == phrases[e] {
                    // Already right: protect these words from weaker matches.
                    return Candidate(start: start, count: count, entry: e, kind: nil, score: 2.5 + Double(count) * 0.01)
                }
                if single, first.isCommon || phraseOnly[e] { return nil }
                if !single, window.allSatisfy(\.isFunction) { return nil }
                return Candidate(start: start, count: count, entry: e, kind: .spelling, score: 2 + Double(count) * 0.01)
            }

            // 3. Fuzzy.
            guard options.fuzzy else { return nil }
            if single {
                guard !first.isCommon, first.key.count >= options.minFuzzyWordLength else { return nil }
            } else {
                guard !first.isFunction, !last.isFunction, window.contains(where: { !$0.isCommon }),
                      window.allSatisfy({ $0.key.count >= 2 }) else { return nil }
            }
            guard joined.count >= options.minFuzzyPhraseLength,
                  joined.unicodeScalars.allSatisfy({ $0.isASCII }) else { return nil }
            let sound = Array(Phonetics.key(joined).unicodeScalars.map(\.value))
            guard let firstSound = sound.first, sound.count >= 2, let bucket = fuzzy[firstSound] else { return nil }
            let letters = Array(joined.unicodeScalars.map(\.value))
            let letterMask = Self.mask32(letters), soundMask = Self.mask64(sound)

            var best: (entry: Int, score: Double)?
            for target in bucket {
                if !options.fuzzyPackEntries, isPack[target.entry] { continue }
                let longer = max(letters.count, target.letters.count)
                let lengthGap = abs(letters.count - target.letters.count)
                guard Double(lengthGap) <= max(2, Double(longer) * 0.35) else { continue }
                // A dictionary word with letters after it: plurals and possessives are left alone
                // ("Parakeets"), and so are longer words ("Priyanka" for "Priya"). One stray
                // trailing letter on a longer word is a mishearing ("Zerodhar" for "Zerodha").
                if letters.count > target.letters.count, letters.starts(with: target.letters) {
                    let extra = letters[target.letters.count...]
                    let plural = extra.elementsEqual("s".unicodeScalars.map(\.value))
                        || extra.elementsEqual("es".unicodeScalars.map(\.value))
                    guard !plural, extra.count == 1, target.letters.count >= 6 else { continue }
                }
                let sameSound = soundMask == target.soundMask && sound == target.sound
                var needed = sameSound ? options.fuzzySimilarityWithSameSound : options.fuzzySimilarity
                if !single, !sameSound { needed = max(needed, 0.85) }
                // Cheap bounds before the full edit distance.
                guard 1 - Double(lengthGap) / Double(longer) >= needed else { continue }
                let letterLimit = Int((1 - needed) * Double(longer) + 1e-9)
                guard (letterMask ^ target.letterMask).nonzeroBitCount <= 2 * letterLimit else { continue }
                // Sounds must nearly match (short keys: cheap), then the spelling must be close.
                if !sameSound {
                    guard sound.count >= 3 else { continue }
                    let soundLimit = Int(0.4 * Double(max(sound.count, target.sound.count)) + 1e-9)
                    guard (soundMask ^ target.soundMask).nonzeroBitCount <= 2 * soundLimit,
                          EditDistance.distance(sound, target.sound, limit: soundLimit) != nil else { continue }
                }
                guard let similarity = EditDistance.similarity(letters, target.letters, atLeast: needed) else { continue }
                let score = 1 + similarity * 0.5 + (sameSound ? 0.2 : 0)
                if best == nil || score > best!.score { best = (target.entry, score) }
            }
            guard let best else { return nil }
            // Real words stay: one known word, or a run made only of known/common words.
            if let isKnownWord, window.allSatisfy({ $0.isCommon || isKnownWord($0.key) }) { return nil }
            return Candidate(start: start, count: count, entry: best.entry, kind: .fuzzy, score: best.score - Double(count - 1) * 0.05)
        }

        // MARK: Tokenising

        private static func isWordCharacter(_ c: Character) -> Bool { c.isLetter || c.isNumber }

        private static func words(in text: String) -> [Word] {
            var result: [Word] = []
            var i = text.startIndex
            var gapStart = text.startIndex
            while i < text.endIndex {
                guard isWordCharacter(text[i]) else { i = text.index(after: i); continue }
                let start = i
                var end = i
                // A word: letters/digits, with inner apostrophes ("don't", "Priya's").
                while end < text.endIndex {
                    let c = text[end]
                    if isWordCharacter(c) { end = text.index(after: end); continue }
                    if c == "'" || c == "’" {
                        let next = text.index(after: end)
                        if next < text.endIndex, text[next].isLetter { end = next; continue }
                    }
                    break
                }
                let gap = text[gapStart..<start]
                let joins = !result.isEmpty && !gap.isEmpty && gap.count <= 3 &&
                    gap.allSatisfy { $0 == " " || $0 == "-" || $0 == "\u{00A0}" }
                let surface = text[start..<end]
                var possessive: Range<String.Index>?
                var core = Substring(surface)
                let lower = surface.lowercased()
                if lower.count > 3, lower.hasSuffix("'s") || lower.hasSuffix("’s") {
                    let cut = text.index(end, offsetBy: -2)
                    possessive = cut..<end
                    core = text[start..<cut]
                }
                let key = String(core.lowercased().filter { $0 != "'" && $0 != "’" })
                result.append(Word(range: start..<end, key: key, possessive: possessive, joinsPrevious: joins,
                                   isCommon: CommonWords.isCommon(key) || key.allSatisfy(\.isNumber),
                                   isFunction: CommonWords.functionWords.contains(key)))
                i = end
                gapStart = end
            }
            return result
        }
    }
}
