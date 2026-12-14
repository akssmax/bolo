import AppKit
import Foundation

/// "Bolo heard X, always write Y", typed into the History panel.
struct HistoryCorrection: Equatable, Sendable {
    var heard: String
    var write: String
    /// Also rewrite earlier dictations in History.
    var fixPastDictations: Bool = false
}

/// Learns dictionary words from the user's own fixes, Wispr-style.
///
/// After Bolo pastes text, the learner reads the field again 2, 5 and 10 seconds later (and
/// once more when the next dictation starts). If the user replaced one to three words of what
/// Bolo typed with a word that is close in spelling or sound ("Kubernets" → "Kubernetes",
/// "lack" → "lakh"), it adds a learned entry. Rewrites, deletions, additions, number changes and
/// swaps between ordinary English words ("there" → "their", "big" → "large") are ignored.
///
/// Reads the field through Accessibility only; nothing leaves the Mac.
@MainActor
final class CorrectionLearner {
    /// A word the learner would add.
    struct Proposal: Equatable, Sendable {
        /// What Bolo typed, as typed ("Kubernets").
        var heard: String
        /// What the user changed it to ("Kubernetes").
        var corrected: String

        var entry: DictionaryEntry {
            let same = DictionaryEntry.matchKey(heard) == DictionaryEntry.matchKey(corrected)
            return DictionaryEntry(phrase: corrected, soundsLike: same ? [] : [heard.lowercased()], source: .learned)
        }
    }

    let store: DictionaryStore
    var reader: any FocusedTextReading
    /// Seconds after insertion at which the field is read again.
    var checkTimes: [Double] = [2, 5, 10]
    /// Called with entries just added to the dictionary (e.g. to show "Learned “Kubernetes”").
    var onLearn: (([DictionaryEntry]) -> Void)?
    /// Called with proposals instead of adding them, when set. Use it to ask the user first.
    var onPropose: (([Proposal]) -> Void)?

    private struct Watch {
        let inserted: String
        let pid: pid_t
        let before: String
        let reread: @MainActor () -> String?
        var lastText: String
        var pending: [Proposal] = []
        var committed: Set<String> = []
    }

    private var watch: Watch?
    private var task: Task<Void, Never>?

    /// - Parameter reader: Defaults to the live Accessibility reader.
    init(store: DictionaryStore, reader: (any FocusedTextReading)? = nil) {
        self.store = store
        self.reader = reader ?? FocusedTextReader()
    }

    // MARK: - Watching a dictation

    /// Call right after `Inserter.insert` pasted `text` into `app`. Ends any earlier watch.
    func observeInsertion(text: String, app: NSRunningApplication?) {
        finishWatch()
        guard store.learnFromCorrections, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let field = reader.focusedField() else { return }
        if let app, app.processIdentifier != field.pid { return }      // focus moved elsewhere
        // The field must show what Bolo typed, or there's nothing to compare with.
        guard Self.range(of: text, in: field.text) != nil else { return }
        watch = Watch(inserted: text, pid: field.pid, before: field.text, reread: field.reread, lastText: field.text)
        let times = checkTimes
        task = Task { [weak self] in
            var elapsed = 0.0
            for (n, t) in times.enumerated() {
                try? await Task.sleep(for: .seconds(max(0, t - elapsed)))
                elapsed = t
                guard !Task.isCancelled, let self else { return }
                self.check(final: n == times.count - 1)
            }
            self?.watch = nil
        }
    }

    /// Call when the next dictation starts (before it types): takes a last look and stops.
    func dictationWillStart() {
        finishWatch()
    }

    /// Stops watching without a last look.
    func cancel() {
        task?.cancel()
        task = nil
        watch = nil
    }

    private func finishWatch() {
        task?.cancel()
        task = nil
        if watch != nil { check(final: true) }
        watch = nil
    }

    /// One look at the field. A proposal is acted on once two looks in a row agree, or on the
    /// last look, so a half-typed word ("Kuber…") is never learned.
    private func check(final: Bool) {
        guard var w = watch, store.learnFromCorrections else { return }
        guard let text = w.reread() else { watch = nil; return }
        let proposals = text == w.before ? [] : Self.proposals(inserted: w.inserted, before: w.before, after: text)
        let ready = final ? proposals : proposals.filter { w.pending.contains($0) }
        w.pending = proposals
        w.lastText = text
        let fresh = ready.filter { !w.committed.contains($0.corrected.lowercased()) }
        for p in fresh { w.committed.insert(p.corrected.lowercased()) }
        watch = w
        if !fresh.isEmpty { deliver(fresh) }
    }

    private func deliver(_ proposals: [Proposal]) {
        if let onPropose {
            onPropose(proposals)
            return
        }
        let added = proposals.compactMap { p in
            try? store.add(phrase: p.corrected, soundsLike: p.entry.soundsLike, source: .learned)
        }
        if !added.isEmpty { onLearn?(added) }
    }

    // MARK: - History "Teach a correction"

    enum TeachError: LocalizedError, Equatable {
        case empty, same, tooCommon
        var errorDescription: String? {
            switch self {
            case .empty: "Fill in both boxes."
            case .same: "Those are the same."
            case .tooCommon: "Bolo can't replace a word that small on its own."
            }
        }
    }

    /// Adds "heard → write" to the dictionary as a learned entry and returns it. Doesn't check
    /// closeness: the user said so explicitly. To also fix past dictations, run
    /// `CorrectionLearner.rewrite(_:heard:write:)` over History.
    @discardableResult
    func learn(from correction: HistoryCorrection) throws -> DictionaryEntry {
        try Self.validate(correction)
        let heard = DictionaryEntry.tidy(correction.heard)
        let same = DictionaryEntry.matchKey(heard) == DictionaryEntry.matchKey(correction.write)
        return try store.add(phrase: correction.write, soundsLike: same ? [] : [heard.lowercased()], source: .learned)
    }

    static func validate(_ correction: HistoryCorrection) throws {
        let heard = DictionaryEntry.matchKey(correction.heard)
        let write = DictionaryEntry.tidy(correction.write)
        guard !heard.isEmpty, !DictionaryEntry.matchKey(write).isEmpty else { throw TeachError.empty }
        guard DictionaryEntry.tidy(correction.heard) != write else { throw TeachError.same }
        guard !CommonWords.functionWords.contains(heard) else { throw TeachError.tooCommon }
    }

    /// `text` with every whole-word, case-insensitive "heard" replaced by "write", or nil if
    /// nothing changed. Words in "heard" may be split by spaces or hyphens in the text.
    nonisolated static func rewrite(_ text: String, heard: String, write: String) -> String? {
        let parts = heard.split(whereSeparator: { $0.isWhitespace || $0 == "-" }).map { NSRegularExpression.escapedPattern(for: String($0)) }
        guard !parts.isEmpty else { return nil }
        let pattern = #"(?<![\p{L}\p{N}])"# + parts.joined(separator: #"[\s\-]+"#) + #"(?![\p{L}\p{N}])"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let template = NSRegularExpression.escapedTemplate(for: DictionaryEntry.tidy(write))
        let out = regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: template)
        return out == text ? nil : out
    }

    // MARK: - Finding corrections (pure)

    /// Corrections the user made to `inserted`, given the whole field before and after.
    /// `before` is the field right after Bolo pasted; nil when only `inserted` is known.
    nonisolated static func proposals(inserted: String, before: String?, after: String) -> [Proposal] {
        guard let before, let insertedRange = range(of: inserted, in: before) else {
            return proposals(original: inserted, edited: after, embedded: true)
        }
        let old = Array(before.utf16), new = Array(after.utf16)
        var prefix = 0
        while prefix < old.count, prefix < new.count, old[prefix] == new[prefix] { prefix += 1 }
        var suffix = 0
        while suffix < old.count - prefix, suffix < new.count - prefix,
              old[old.count - 1 - suffix] == new[new.count - 1 - suffix] { suffix += 1 }
        guard prefix < old.count - suffix || prefix < new.count - suffix else { return [] }

        // Grow the changed span to whole words (the same amount in both, since it's shared).
        func isSpace(_ u: UInt16) -> Bool { u == 32 || u == 10 || u == 9 || u == 13 || u == 0xA0 }
        var start = prefix
        while start > 0, !isSpace(old[start - 1]) { start -= 1 }
        var tail = suffix
        while tail > 0, !isSpace(old[old.count - tail]) { tail -= 1 }

        // Only edits that replace some of what Bolo typed count (pure additions never teach).
        let oldEnd = old.count - tail, newEnd = new.count - tail
        guard start < oldEnd, start < insertedRange.upperBound, oldEnd > insertedRange.lowerBound, newEnd >= start else {
            return []
        }
        let oldRegion = String(decoding: old[start..<oldEnd], as: UTF16.self)
        let newRegion = String(decoding: new[start..<newEnd], as: UTF16.self)
        let insertedWords = WordDiff.words(inserted).count
        return proposals(original: oldRegion, edited: newRegion, embedded: false, contextWords: insertedWords)
    }

    /// Word-level corrections from `original` to `edited`. With `embedded`, `edited` may hold
    /// other text around the original (the rest of the field); only changes between the first
    /// and last words that still line up count.
    nonisolated static func proposals(original: String, edited: String, embedded: Bool = false, contextWords: Int? = nil) -> [Proposal] {
        let old = WordDiff.words(original), new = WordDiff.words(edited)
        guard !old.isEmpty, !new.isEmpty else { return [] }
        var (hunks, equal) = WordDiff.hunks(old: old, new: new)
        if embedded {
            // Surrounding text shows up as additions at the ends; drop those.
            hunks.removeAll { $0.removed.isEmpty }
            guard equal * 2 >= old.count else { return [] }      // couldn't find what Bolo typed
            // At either end of what Bolo typed, the field's other text runs into the change:
            // keep only as many new words as were replaced, on the side next to Bolo's text.
            hunks = hunks.map { h in
                guard h.added.count > h.removed.count else { return h }
                if h.oldStart == 0 {
                    return WordDiff.Hunk(oldStart: 0, removed: h.removed, newStart: h.newStart + h.added.count - h.removed.count,
                                         added: Array(h.added.suffix(h.removed.count)))
                }
                if h.oldStart + h.removed.count == old.count {
                    return WordDiff.Hunk(oldStart: h.oldStart, removed: h.removed, newStart: h.newStart,
                                         added: Array(h.added.prefix(h.removed.count)))
                }
                return h
            }
        }
        // Too much of what Bolo typed was replaced or removed: a rewrite, not a fix.
        // (Words added around it don't count; people keep typing after a dictation.)
        let total = max(contextWords ?? old.count, old.count)
        let touched = hunks.filter { !$0.removed.isEmpty }
        let changed = touched.reduce(0) { $0 + $1.removed.count }
        if touched.count > 3 || (total >= 4 && Double(changed) / Double(total) > 0.5) || (total < 4 && changed > 3) { return [] }
        return hunks.compactMap(evaluate)
    }

    /// Whether one changed run is a spelling fix worth learning.
    nonisolated static func evaluate(_ hunk: WordDiff.Hunk) -> Proposal? {
        guard hunk.isSubstitution, (1...3).contains(hunk.removed.count), (1...3).contains(hunk.added.count) else { return nil }
        let oldCores = hunk.removed.map(\.core), newCores = hunk.added.map(\.core)
        let heard = oldCores.joined(separator: " "), corrected = newCores.joined(separator: " ")
        let oldJoined = hunk.removed.map(\.key).joined(), newJoined = hunk.added.map(\.key).joined()
        guard heard != corrected, !corrected.isEmpty, corrected.count <= DictionaryStore.maxPhraseLength else { return nil }

        // Numbers are meaning, not spelling.
        if (heard + corrected).contains(where: \.isNumber) { return nil }
        // The new words must be something a dictionary is for, not everyday English.
        let newKeys = hunk.added.map(\.key)
        if newKeys.allSatisfy(CommonWords.isCommon) { return nil }
        if hunk.removed.allSatisfy({ CommonWords.functionWords.contains($0.key) }) { return nil }

        // Only casing or spacing changed: "swiftui" → "SwiftUI", "fluid audio" → "FluidAudio".
        if oldJoined == newJoined {
            return newCores.joined().contains(where: \.isUppercase) || hunk.removed.count != hunk.added.count
                ? Proposal(heard: heard, corrected: corrected) : nil
        }
        // Grammar: plurals, possessives, tenses of the same word.
        for suffix in ["s", "es", "'s", "ed", "d", "ing", "ly"] {
            if newJoined == oldJoined + suffix.replacingOccurrences(of: "'", with: "") || oldJoined == newJoined + suffix.replacingOccurrences(of: "'", with: "") {
                return nil
            }
        }
        // Close in spelling or in sound.
        let similarity = EditDistance.similarity(oldJoined, newJoined)
        let oldSound = Phonetics.key(oldJoined), newSound = Phonetics.key(newJoined)
        let soundSimilarity = EditDistance.similarity(oldSound, newSound)
        let close = (oldSound == newSound && oldSound.count >= 2 && similarity >= 0.4)
            || similarity >= 0.65
            || (soundSimilarity >= 0.75 && similarity >= 0.45)
        return close ? Proposal(heard: heard, corrected: corrected) : nil
    }

    /// Where `inserted` sits in `field` (UTF-16 offsets), allowing for the space Bolo may add.
    nonisolated static func range(of inserted: String, in field: String) -> Range<Int>? {
        let needle = inserted.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty, let r = field.range(of: needle, options: .backwards) else { return nil }
        let lower = field.utf16.distance(from: field.startIndex, to: r.lowerBound)
        let upper = field.utf16.distance(from: field.startIndex, to: r.upperBound)
        return lower..<upper
    }
}
