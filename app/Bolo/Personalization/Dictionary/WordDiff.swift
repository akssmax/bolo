import Foundation

/// Word-level diff for the correction learner. Uses the standard library's
/// `BidirectionalCollection.difference(from:)` (a Myers diff), so no third-party code.
enum WordDiff {
    struct Word: Equatable, Sendable {
        /// As written, e.g. "Kubernets," with its punctuation.
        let surface: String
        /// Punctuation trimmed, case kept: "Kubernets". What the diff compares.
        let core: String
        /// Lowercased letters and digits only: "kubernets".
        let key: String
    }

    /// A run of changed words between two runs of equal words.
    struct Hunk: Equatable, Sendable {
        /// Index of the first removed word in the old text (or where insertion happens).
        let oldStart: Int
        let removed: [Word]
        let newStart: Int
        let added: [Word]
        var isSubstitution: Bool { !removed.isEmpty && !added.isEmpty }
    }

    static func words(_ text: String) -> [Word] {
        text.split(whereSeparator: \.isWhitespace).compactMap { piece in
            let surface = String(piece)
            let core = surface.trimmingCharacters(in: .punctuationCharacters.union(.symbols))
            let key = DictionaryEntry.matchKey(core).replacingOccurrences(of: " ", with: "")
            guard !key.isEmpty else { return nil }
            return Word(surface: surface, core: core, key: key)
        }
    }

    /// The changes that turn `old` into `new`, and how many words stayed equal.
    static func hunks(old: [Word], new: [Word]) -> (hunks: [Hunk], equal: Int) {
        let diff = new.map(\.core).difference(from: old.map(\.core))
        var removed = Set<Int>(), inserted = Set<Int>()
        for change in diff {
            switch change {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }
        var hunks: [Hunk] = []
        var equal = 0
        var i = 0, j = 0
        while i < old.count || j < new.count {
            if (i < old.count && removed.contains(i)) || (j < new.count && inserted.contains(j)) {
                let oldStart = i, newStart = j
                while i < old.count, removed.contains(i) { i += 1 }
                while j < new.count, inserted.contains(j) { j += 1 }
                hunks.append(Hunk(oldStart: oldStart, removed: Array(old[oldStart..<i]),
                                  newStart: newStart, added: Array(new[newStart..<j])))
            } else {
                equal += 1
                i += 1
                j += 1
            }
        }
        return (hunks, equal)
    }
}
