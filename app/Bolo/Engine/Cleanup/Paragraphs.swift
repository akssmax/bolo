import Foundation

/// Paragraph breaks at topic shifts in long dictations. Rules can't read topics, so this keys on
/// spoken transitions ("Also, …", "Anyway, …", "On another note, …") once the current paragraph
/// already has some length. The Medium AI pass can do better; this keeps rules-only output readable.
enum Paragraphs {
    static let transitions = [
        "anyway", "anyways", "also", "moving on", "on another note", "on a different note", "on a separate note",
        "separately", "by the way", "next", "in other news", "other than that", "apart from that", "one more thing",
        "another thing", "lastly", "finally", "secondly", "besides that", "aside from that", "ps", "p.s.",
        "regarding", "as for", "coming to", "about the", "waise", "aur haan", "ek aur baat", "baaki",
    ]
    static let minimumWordsBefore = 30

    static func breakAtTopicShifts(_ s: String) -> String {
        guard s.split(whereSeparator: \.isWhitespace).count >= 50 else { return s }
        var out = ""
        var paragraphWords = 0
        var paragraphSentences = 0
        for sentence in sentences(s) {
            let trimmed = sentence.trimmingCharacters(in: .whitespaces)
            let lower = trimmed.lowercased()
            let opensWithTransition = transitions.contains { t in
                lower.hasPrefix(t) && lower.dropFirst(t.count).first.map { !$0.isLetter } ?? false
            }
            if opensWithTransition, paragraphWords >= minimumWordsBefore, paragraphSentences >= 2, !out.hasSuffix("\n") {
                while out.last == " " { out.removeLast() }
                out += "\n\n"
                paragraphWords = 0
                paragraphSentences = 0
                out += trimmed
            } else {
                out += sentence
            }
            if sentence.contains("\n") { paragraphWords = 0; paragraphSentences = 0 }
            paragraphWords += trimmed.split(whereSeparator: \.isWhitespace).count
            paragraphSentences += 1
        }
        return out
    }

    /// Splits after ". ", "! ", "? " and newlines, keeping all characters.
    static func sentences(_ s: String) -> [String] {
        var result: [String] = []
        var current = ""
        var chars = s.makeIterator()
        var pendingBreak = false
        while let c = chars.next() {
            if pendingBreak, c == " " || c == "\n" {
                current.append(c)
                if c == "\n" { continue }
                result.append(current); current = ""; pendingBreak = false
                continue
            }
            if pendingBreak { pendingBreak = false }
            current.append(c)
            if ".!?".contains(c) { pendingBreak = true }
            if c == "\n" { result.append(current); current = "" }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }
}

/// Medium-level rule tightening: drops hedges and verbal tics that add no meaning. The AI pass
/// does the real rewording; this keeps the rules-only path honest about the level.
enum Concision {
    static func tighten(_ s: String) -> String {
        var s = s
        // Sentence adverbs set off by commas or opening a sentence.
        let tics = #"basically|literally|honestly|frankly|obviously|essentially|actually|totally|seriously"#
        s = TextCleaner.replace(s, #",[ \t]*(?:\#(tics))[ \t]*,"#, with: ",")
        s = TextCleaner.replace(s, #"(?:(?<=^)|(?<=[.!?\n][ \t])|(?<=[.!?\n]))(?:\#(tics)),?[ \t]+"#, with: "")
        s = TextCleaner.replace(s, #"[ \t]+(?:basically|literally)(?=[ \t])"#, with: "")
        // "you know" as a tic, not "do you know" / "you know what".
        s = TextCleaner.replace(s, #"(?<!\b(?:do|did|don't|if|as|what|how|would|could|should|now|you|i)[ \t])\byou know\b(?![ \t]+(?:what|that|how|why|who|where|when|the|a|an|him|her|them|it|me|us|about|if)\b)[,]?"#, with: "")
        // Hedges: "kind of", "sort of" when not "what kind of" / "a sort of".
        s = TextCleaner.replace(s, #"(?<!\b(?:what|this|that|a|the|some|any|which|all|every|no|one|same|another|its|his|her|their|our|my|your)[ \t])\b(?:kind|sort) of[ \t]+(?!(?:a|an|the|thing|things|person|people)\b)"#, with: "")
        s = TextCleaner.replace(s, #"\bI (?:just )?wanted to (?:say|mention|let you know) (?:that )?"#, with: "")
        return s
    }
}
