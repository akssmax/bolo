import XCTest
#if canImport(BoloDictionary)
@testable import BoloDictionary
#else
@testable import Bolo
#endif

final class DictionaryApplierTests: XCTestCase {
    private let real: [DictionaryEntry] = [
        DictionaryEntry(phrase: "Kubernetes", soundsLike: ["cooper netties"]),
        DictionaryEntry(phrase: "SwiftUI", soundsLike: ["swift you eye"], source: .learned),
        DictionaryEntry(phrase: "Parakeet"),
        DictionaryEntry(phrase: "FluidAudio", soundsLike: ["fluid audio"]),
        DictionaryEntry(phrase: "Zerodha", soundsLike: ["zero dha"], source: .learned),
        DictionaryEntry(phrase: "Priya Raghunathan"),
        DictionaryEntry(phrase: "Bengaluru"),
        DictionaryEntry(phrase: "lakh", soundsLike: ["lack"], source: .learned),
        DictionaryEntry(phrase: "Akshay"),
        DictionaryEntry(phrase: "Apple"),
        DictionaryEntry(phrase: "Swift"),
        DictionaryEntry(phrase: "PostgreSQL", soundsLike: ["post gress"]),
        DictionaryEntry(phrase: "Bolo"),
    ]

    /// `real` plus made-up names up to 500 entries, deterministic.
    lazy var big: [DictionaryEntry] = {
        var rng = SeededGenerator(seed: 42)
        let onsets = ["k", "z", "t", "v", "r", "b", "d", "m", "n", "s", "sh", "ch", "pr", "tr", "gr", "dh", "bh", "j"]
        let vowels = ["a", "e", "i", "o", "u", "aa", "ee", "ai"]
        let codas = ["", "n", "r", "l", "sh", "th", "x", "q"]
        var entries = real
        var seen = Set(entries.map(\.key))
        while entries.count < 500 {
            var word = ""
            for _ in 0..<Int.random(in: 2...4, using: &rng) {
                word += onsets.randomElement(using: &rng)! + vowels.randomElement(using: &rng)! + codas.randomElement(using: &rng)!
            }
            word = word.prefix(1).uppercased() + word.dropFirst()
            guard !CommonWords.isCommon(word), seen.insert(word.lowercased()).inserted else { continue }
            entries.append(DictionaryEntry(phrase: word, soundsLike: entries.count % 3 == 0 ? [String(word.lowercased().dropLast())] : []))
        }
        return entries
    }()

    private func fix(_ text: String) -> String { DictionaryApplier.apply(text, entries: real) }

    // MARK: Precision

    static let commonParagraph = """
    Last week our team met to talk about the new plan for the spring. Everyone agreed that the most important \
    thing is to keep the work simple and clear, so we spent the first hour listing what really matters to our \
    customers. Some people wanted to build a large set of new features, while others felt we should fix the \
    problems we already have before adding anything else. After a long discussion, we decided to focus on three \
    goals: make the app faster, make the help pages easier to read, and answer every message within one day. \
    Sarah will lead the work on speed, and she thinks the biggest gains will come from loading less data when \
    the app starts. Tom will rewrite the help pages with shorter sentences and more pictures. I will look after \
    the inbox and share a short report every Friday afternoon. We also talked about money. The budget for the \
    quarter is smaller than last year, so we need to be careful and only spend where it clearly helps. If \
    something goes wrong, we will meet again, look at the numbers together, and change the plan. Nobody expects \
    every idea to work, but we all want to learn quickly from our mistakes. The meeting ended with coffee, cake \
    and a few jokes about the weather, which has been cold, wet and grey for far too long this year. Honestly, \
    I left feeling hopeful about the months ahead and proud of how well the group listens to each other.
    """

    func testCommonEnglishParagraphIsUntouched() {
        let words = Self.commonParagraph.split(whereSeparator: \.isWhitespace).count
        XCTAssertGreaterThanOrEqual(words, 200)
        let (out, replacements) = DictionaryApplier.applyDetailed(Self.commonParagraph, entries: big)
        XCTAssertEqual(replacements, [], "false positives: \(replacements.map { "\($0.original)→\($0.replacement)" })")
        XCTAssertEqual(out, Self.commonParagraph)
    }

    func testEverydayWordsThatMatchEntriesIgnoringCaseStayLowercase() {
        XCTAssertEqual(fix("an apple a day and a swift reply"), "an apple a day and a swift reply")
    }

    func testHinglishStaysRomanAndUntouched() {
        let text = "kal 4 baje milte hain, theek hai? haan bhai, sab sahi hai, chalo phir"
        XCTAssertEqual(DictionaryApplier.apply(text, entries: big), text)
        // Hinglish with a dictionary word in it: only that word changes, still in Roman script.
        XCTAssertEqual(fix("das lack rupees ka deal hai"), "das lakh rupees ka deal hai")
    }

    func testFunctionWordsAreNeverReplacedEvenIfListedAsSoundsLike() {
        let entries = [DictionaryEntry(phrase: "Thea", soundsLike: ["the", "and"])]
        XCTAssertEqual(DictionaryApplier.apply("the cat and the dog", entries: entries), "the cat and the dog")
    }

    @MainActor
    func testRealWordsAreLeftAloneWithTheSystemLexicon() {
        let entries = real + [DictionaryEntry(phrase: "Daithrer")]
        let lexicon = SystemLexicon.shared
        let text = "add dither to the full audio and valid audio, then restart kubernets"
        XCTAssertEqual(DictionaryApplier.apply(text, entries: entries, isKnownWord: { lexicon.isKnownWord($0) }),
                       "add dither to the full audio and valid audio, then restart Kubernetes")
        // What Apple Speech actually wrote for "Kubernetes" in a test clip.
        XCTAssertEqual(DictionaryApplier.apply("Please deploy the Kuber needs config", entries: entries,
                                               isKnownWord: { lexicon.isKnownWord($0) }),
                       "Please deploy the Kubernetes config")
    }

    func testPluralOfADictionaryWordIsLeftAlone() {
        XCTAssertEqual(fix("two parakeets on a branch"), "two parakeets on a branch")
    }

    func testStrayTrailingLetterIsFixed() {
        let entries = [DictionaryEntry(phrase: "Zerodha"), DictionaryEntry(phrase: "Priya"), DictionaryEntry(phrase: "Nova")]
        XCTAssertEqual(DictionaryApplier.apply("Move the Zerodhar dashboard", entries: entries), "Move the Zerodha dashboard")
        // Plurals, possessives, longer names and short words stay.
        XCTAssertEqual(DictionaryApplier.apply("two Zerodhas and Zerodha's app", entries: entries), "two Zerodhas and Zerodha's app")
        XCTAssertEqual(DictionaryApplier.apply("ask Priyanka", entries: entries), "ask Priyanka")
        XCTAssertEqual(DictionaryApplier.apply("ask Novak", entries: entries), "ask Novak")
        XCTAssertEqual(DictionaryApplier.apply("the Zerodhaxyz build", entries: entries), "the Zerodhaxyz build")
    }

    func testNoEntriesNoChange() {
        XCTAssertEqual(DictionaryApplier.apply("deploy the kubernets config", entries: []), "deploy the kubernets config")
    }

    // MARK: Fixes

    func testFixesKnownMisspellingsFuzzily() {
        XCTAssertEqual(fix("Deploy the Kubernets config to staging."), "Deploy the Kubernetes config to staging.")
        XCTAssertEqual(fix("Message Akshey about it"), "Message Akshay about it")
        XCTAssertEqual(fix("ask Priya Raghunathen first"), "ask Priya Raghunathan first")
        XCTAssertEqual(fix("we moved to Bengalooru"), "we moved to Bengaluru")
    }

    func testSoundsLikeExactMatches() {
        XCTAssertEqual(fix("the cooper netties cluster is down"), "the Kubernetes cluster is down")
        XCTAssertEqual(fix("Built with swift you eye."), "Built with SwiftUI.")
        XCTAssertEqual(fix("restore the post-gress backup"), "restore the PostgreSQL backup")
    }

    func testCasingIsRestored() {
        XCTAssertEqual(fix("I like swiftui and kubernetes"), "I like SwiftUI and Kubernetes")
        XCTAssertEqual(fix("ZERODHA statement"), "Zerodha statement")
        XCTAssertEqual(fix("parakeet is fast"), "Parakeet is fast")
        // Lowercase entries keep a sentence's capital.
        XCTAssertEqual(fix("Lack of rupees"), "Lakh of rupees")
    }

    func testMultiWordPhrases() {
        XCTAssertEqual(fix("ping priya raghunathan today"), "ping Priya Raghunathan today")
        XCTAssertEqual(fix("open my zero dha account"), "open my Zerodha account")
        XCTAssertEqual(fix("the fluid audio package"), "the FluidAudio package")
        XCTAssertEqual(fix("swift ui views"), "SwiftUI views")
    }

    func testWindowsDontCrossSentences() {
        XCTAssertEqual(fix("Fluid. Audio is fine"), "Fluid. Audio is fine")
    }

    func testPunctuationAndPossessivesArePreserved() {
        XCTAssertEqual(fix("Kubernets, then lunch."), "Kubernetes, then lunch.")
        XCTAssertEqual(fix("(kubernets)"), "(Kubernetes)")
        XCTAssertEqual(fix("kubernets's scheduler"), "Kubernetes's scheduler")
        XCTAssertEqual(fix("Line one\nkubernets\nline three"), "Line one\nKubernetes\nline three")
    }

    func testAlreadyCorrectTextIsUnchanged() {
        let text = "Kubernetes, SwiftUI, FluidAudio, Zerodha, Priya Raghunathan, 2 lakh, Bengaluru"
        XCTAssertEqual(fix(text), text)
    }

    func testReportsReplacements() {
        let (_, replacements) = DictionaryApplier.applyDetailed("kubernets and swift you eye", entries: real)
        XCTAssertEqual(replacements.map(\.replacement), ["Kubernetes", "SwiftUI"])
        XCTAssertEqual(replacements.map(\.kind), [.fuzzy, .soundsLike])
    }

    // MARK: Phonetics

    func testPhoneticKeys() {
        XCTAssertEqual(Phonetics.key("Kubernetes"), Phonetics.key("Kubernets"))
        XCTAssertEqual(Phonetics.key("Kubernetes"), Phonetics.key("cooper netties"))
        XCTAssertEqual(Phonetics.key("lakh"), Phonetics.key("lack"))
        XCTAssertEqual(Phonetics.key("phone"), Phonetics.key("fone"))
        XCTAssertNotEqual(Phonetics.key("Akshay"), Phonetics.key("Ashley"))
    }

    // MARK: Performance

    func testHundredWordsFiveHundredEntriesUnderTwoMilliseconds() {
        // Worst case: many uncommon words, so most windows reach the fuzzy matcher.
        var rng = SeededGenerator(seed: 7)
        let pool = ["kubernets", "deploy", "zarvex", "the", "cluster", "akshey", "tomorrow", "brindle", "raghunathen",
                    "config", "quillon", "and", "swiftui", "fluid", "audio", "vendrix", "meeting", "parakeets", "lack", "rupees"]
        let text = (0..<100).map { _ in pool.randomElement(using: &rng)! }.joined(separator: " ")
        let entries = big
        _ = DictionaryApplier.apply(text, entries: entries)    // compile once (cached)

        let runs = 50
        let clock = ContinuousClock()
        let elapsed = clock.measure {
            for _ in 0..<runs { _ = DictionaryApplier.apply(text, entries: entries) }
        }
        let perRun = elapsed / runs
        print("DictionaryApplier: \(perRun) per 100 words / 500 entries")
        #if DEBUG
        // Unoptimised builds are several times slower; the 2 ms budget is for the shipping build.
        XCTAssertLessThan(perRun, .milliseconds(8))
        #else
        XCTAssertLessThan(perRun, .milliseconds(2))
        #endif

        let compile = clock.measure { _ = DictionaryApplier.Compiled(entries: entries) }
        print("DictionaryApplier: compiling 500 entries took \(compile)")
    }
}

/// Small deterministic RNG (SplitMix64) so test data is the same on every run.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
