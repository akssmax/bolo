import Foundation

/// Sound-alike helpers for the dictionary. Written for Bolo (no third-party code).
///
/// `key(_:)` is a small Metaphone-style consonant skeleton: it maps spellings that sound the
/// same to the same letters ("ph" → F, soft "c" → S, "ck" → K …), drops vowels after the first
/// sound, and folds voiced/unvoiced pairs (B/P, D/T, G/K, V/F, Z/S) together, because speech
/// engines confuse those most. So "Kubernets", "cooper netties" and "Kubernetes" all give
/// "KPRNTS". It is deliberately coarse; callers always combine it with edit distance.
enum Phonetics {
    /// Phonetic key of a word or phrase (spaces and punctuation ignored).
    static func key(_ text: String) -> String {
        var letters: [Character] = []
        letters.reserveCapacity(text.utf8.count)
        for byte in text.utf8 {
            switch byte {
            case 97...122: letters.append(Character(Unicode.Scalar(byte)))
            case 65...90: letters.append(Character(Unicode.Scalar(byte + 32)))
            default: continue
            }
        }
        return key(letters: letters)
    }

    private static let vowels: Set<Character> = ["a", "e", "i", "o", "u", "y"]

    static func key(letters w: [Character]) -> String {
        guard !w.isEmpty else { return "" }
        var out: [Character] = []
        out.reserveCapacity(w.count)
        func at(_ i: Int) -> Character { i >= 0 && i < w.count ? w[i] : " " }
        func isVowel(_ i: Int) -> Bool { vowels.contains(at(i)) }
        func emit(_ c: Character) { if out.last != c { out.append(c) } }

        var i = 0
        // Silent first letters: knife, gnome, pneumatic, wrap, psych; "x" at the start sounds like S.
        switch (at(0), at(1)) {
        case ("k", "n"), ("g", "n"), ("p", "n"), ("w", "r"), ("p", "s"): i = 1
        case ("x", _): out.append("S"); i = 1
        case ("w", "h"): out.append("W"); i = 2
        default: break
        }
        // A leading vowel sound is kept as "A" so "ok" and "k" differ.
        if i == 0, isVowel(0), at(0) != "y" { out.append("A"); i = 1 }

        while i < w.count {
            let c = w[i]
            if c == at(i - 1), c != "c" { i += 1; continue }    // doubled letters
            switch c {
            case "a", "e", "i", "o", "u":
                break
            case "y":
                // "y" is a consonant only before a vowel at the start of a syllable.
                if isVowel(i + 1), !isVowel(i - 1) { emit("Y") }
            case "b":
                if !(at(i - 1) == "m" && i == w.count - 1) { emit("P") }   // "dumb"
            case "c":
                if at(i + 1) == "h" { emit("X"); i += 1 }                  // church → X
                else if at(i + 1) == "i" && at(i + 2) == "a" { emit("X") } // "-cia"
                else if "eiy".contains(at(i + 1)) { if at(i - 1) != "s" { emit("S") } }
                else if at(i + 1) == "k" || at(i + 1) == "q" { emit("K"); i += 1 }
                else { emit("K") }
            case "d":
                if at(i + 1) == "g", "eiy".contains(at(i + 2)) { emit("J"); i += 1 } // edge
                else { emit("T") }
            case "g":
                if at(i + 1) == "h" {
                    // "gh": hard at the start (ghost), otherwise mostly silent (night, though) or F (tough).
                    if i == 0 { emit("K") } else if at(i + 2) == " " && "ou".contains(at(i - 1)) { emit("F") }
                    i += 1
                } else if at(i + 1) == "n" && (i + 2 == w.count || (at(i + 2) == "e" && at(i + 3) == "d")) {
                    break                                                  // sign, signed
                } else if "eiy".contains(at(i + 1)) { emit("J") }
                else { emit("K") }
            case "h":
                // Only when it starts a syllable before a vowel ("hello"), not "ah", "dha" keeps D.
                if isVowel(i + 1), i == 0 || isVowel(i - 1) { emit("H") }
            case "k":
                emit("K")
            case "p":
                if at(i + 1) == "h" { emit("F"); i += 1 } else { emit("P") }
            case "q":
                emit("K")
            case "s":
                if at(i + 1) == "h" { emit("X"); i += 1 }
                else if at(i + 1) == "c", at(i + 2) == "h" { emit("S"); emit("K"); i += 2 }
                else if at(i + 1) == "i", "oa".contains(at(i + 2)) { emit("X") }
                else { emit("S") }
            case "t":
                if at(i + 1) == "h" { emit("0"); i += 1 }                  // theta
                else if at(i + 1) == "i", "oa".contains(at(i + 2)) { emit("X") } // nation
                else if at(i + 1) == "c", at(i + 2) == "h" { break }       // watch
                else { emit("T") }
            case "v":
                emit("F")
            case "w":
                if isVowel(i + 1) { emit("W") }
            case "x":
                emit("K"); emit("S")
            case "z":
                emit("S")
            case "j":
                emit("J")
            case "f", "l", "m", "n", "r":
                emit(Character(c.uppercased()))
            default:
                break
            }
            i += 1
        }
        return String(out)
    }
}

/// Edit distance helpers.
enum EditDistance {
    /// Levenshtein distance between two strings, compared by Character.
    static func levenshtein(_ a: String, _ b: String) -> Int {
        levenshtein(Array(a), Array(b))
    }

    static func levenshtein<T: Equatable>(_ a: [T], _ b: [T]) -> Int {
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        var current = [Int](repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            current[0] = i
            let ai = a[i - 1]
            for j in 1...b.count {
                let cost = ai == b[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
            }
            swap(&previous, &current)
        }
        return previous[b.count]
    }

    /// Levenshtein distance if it is at most `limit`, else nil. Allocation-free and stops early
    /// once every path is over the limit; this is the applier's hot path.
    static func distance(_ a: [UInt32], _ b: [UInt32], limit: Int) -> Int? {
        let n = a.count, m = b.count
        guard abs(n - m) <= limit, limit >= 0 else { return nil }
        if n == 0 || m == 0 { return max(n, m) }
        return a.withUnsafeBufferPointer { a in
            b.withUnsafeBufferPointer { b in
                withUnsafeTemporaryAllocation(of: Int.self, capacity: 2 * (m + 1)) { buffer -> Int? in
                    var previous = buffer.baseAddress!
                    var current = previous + (m + 1)
                    for j in 0...m { previous[j] = j }
                    for i in 1...n {
                        current[0] = i
                        var rowMin = i
                        let ai = a[i - 1]
                        for j in 1...m {
                            var v = previous[j - 1] + (ai == b[j - 1] ? 0 : 1)
                            let up = previous[j] + 1
                            if up < v { v = up }
                            let left = current[j - 1] + 1
                            if left < v { v = left }
                            current[j] = v
                            if v < rowMin { rowMin = v }
                        }
                        if rowMin > limit { return nil }
                        swap(&previous, &current)
                    }
                    return previous[m] <= limit ? previous[m] : nil
                }
            }
        }
    }

    /// Similarity of two scalar arrays if it is at least `minimum`, else nil.
    static func similarity(_ a: [UInt32], _ b: [UInt32], atLeast minimum: Double) -> Double? {
        let longest = max(a.count, b.count)
        guard longest > 0 else { return 1 }
        let limit = Int((1 - minimum) * Double(longest) + 1e-9)
        guard let d = distance(a, b, limit: limit) else { return nil }
        return 1 - Double(d) / Double(longest)
    }

    /// 1 for equal strings, 0 for nothing in common: `1 - distance / longer length`.
    static func similarity(_ a: String, _ b: String) -> Double {
        similarity(Array(a), Array(b))
    }

    static func similarity<T: Equatable>(_ a: [T], _ b: [T]) -> Double {
        let longest = max(a.count, b.count)
        guard longest > 0 else { return 1 }
        return 1 - Double(levenshtein(a, b)) / Double(longest)
    }
}
