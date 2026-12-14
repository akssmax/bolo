import XCTest
#if canImport(BoloDictionary)
@testable import BoloDictionary
#else
@testable import Bolo
#endif

final class DictionaryLearnerTests: XCTestCase {
    private func learned(_ inserted: String, _ edited: String) -> [String] {
        CorrectionLearner.proposals(original: inserted, edited: edited).map { "\($0.heard)→\($0.corrected)" }
    }

    // MARK: True corrections

    func testLearnsMisspelling() {
        XCTAssertEqual(learned("Deploy the Kubernets config to staging.", "Deploy the Kubernetes config to staging."),
                       ["Kubernets→Kubernetes"])
    }

    func testLearnsTwoWordsHeardForOne() {
        XCTAssertEqual(learned("Restart the cooper netties cluster.", "Restart the Kubernetes cluster."),
                       ["cooper netties→Kubernetes"])
    }

    func testLearnsThreeWordsHeardForOne() {
        XCTAssertEqual(learned("Built with swift you eye today", "Built with SwiftUI today"), ["swift you eye→SwiftUI"])
    }

    func testLearnsHinglishWordFromCommonEnglishWord() {
        XCTAssertEqual(learned("das lack rupees ka deal hai", "das lakh rupees ka deal hai"), ["lack→lakh"])
    }

    func testLearnsName() {
        XCTAssertEqual(learned("Hi Akshey, the invoice is attached.", "Hi Akshay, the invoice is attached."), ["Akshey→Akshay"])
    }

    func testLearnsCasingOnly() {
        XCTAssertEqual(learned("I love swiftui and zerodha", "I love SwiftUI and Zerodha"), ["swiftui→SwiftUI", "zerodha→Zerodha"])
    }

    func testLearnsJoinedWords() {
        XCTAssertEqual(learned("open my zero dha account", "open my Zerodha account"), ["zero dha→Zerodha"])
    }

    func testProposalBecomesLearnedEntry() {
        let p = CorrectionLearner.Proposal(heard: "Kubernets", corrected: "Kubernetes")
        XCTAssertEqual(p.entry.phrase, "Kubernetes")
        XCTAssertEqual(p.entry.soundsLike, ["kubernets"])
        XCTAssertEqual(p.entry.source, .learned)
        XCTAssertEqual(CorrectionLearner.Proposal(heard: "swiftui", corrected: "SwiftUI").entry.soundsLike, [])
    }

    // MARK: Not corrections

    func testIgnoresRewrite() {
        XCTAssertEqual(learned("Let's meet tomorrow at noon in the office", "Can we do Friday instead, maybe over lunch"), [])
    }

    func testIgnoresNumberChange() {
        XCTAssertEqual(learned("Let's meet at 3 pm", "Let's meet at 4 pm"), [])
        XCTAssertEqual(learned("costs two lakh", "costs three lakh"), [])
    }

    func testIgnoresSwapsBetweenEverydayWords() {
        XCTAssertEqual(learned("I think there car is outside", "I think their car is outside"), [])
        XCTAssertEqual(learned("It was a big win for us", "It was a huge win for us"), [])
        XCTAssertEqual(learned("send it then", "send it than"), [])
    }

    func testIgnoresAdditionsAndDeletions() {
        XCTAssertEqual(learned("Ship it", "Ship it today please"), [])
        XCTAssertEqual(learned("This is really really good", "This is really good"), [])
        XCTAssertEqual(learned("Call Akshay now", "Call now"), [])
    }

    func testIgnoresGrammarEdits() {
        XCTAssertEqual(learned("Restart the Parakeet server", "Restart the Parakeets server"), [])
        XCTAssertEqual(learned("deploy the server", "deploy the servers"), [])
        XCTAssertEqual(learned("he deploy it", "he deployed it"), [])
    }

    func testIgnoresUnrelatedNameSwap() {
        XCTAssertEqual(learned("Email Priya about it", "Email Rahul about it"), [])
        XCTAssertEqual(learned("Book a call with Zerodha", "Book a call with Groww"), [])
    }

    func testIgnoresPunctuationAndSentenceCase() {
        XCTAssertEqual(learned("ship it on friday", "Ship it on Friday."), [])
    }

    func testIgnoresManySmallChanges() {
        XCTAssertEqual(learned("one alpha two bravo three charlie four delta", "one alfa two brava three charly four deltah"), [])
    }

    // MARK: Inside a larger field

    func testFindsCorrectionInsideTheField() {
        let inserted = "Deploy the Kubernets config to staging."
        let before = "Notes for Monday\n- check the logs\n- " + inserted + "\n- lunch with Sam"
        let after = before.replacingOccurrences(of: "Kubernets", with: "Kubernetes")
        let p = CorrectionLearner.proposals(inserted: inserted, before: before, after: after)
        XCTAssertEqual(p, [.init(heard: "Kubernets", corrected: "Kubernetes")])
    }

    func testIgnoresEditsOutsideWhatBoloTyped() {
        let inserted = "Deploy the config."
        let before = "Hi Akshey,\n" + inserted
        let after = "Hi Akshay,\n" + inserted
        XCTAssertEqual(CorrectionLearner.proposals(inserted: inserted, before: before, after: after), [])
    }

    func testCorrectionPlusTypingMore() {
        let inserted = "Deploy the Kubernets config."
        let after = "Deploy the Kubernetes config. Then check the dashboards and tell Sam."
        XCTAssertEqual(CorrectionLearner.proposals(inserted: inserted, before: inserted, after: after),
                       [.init(heard: "Kubernets", corrected: "Kubernetes")])
    }

    func testWithoutBaselineUsesInsertedText() {
        let inserted = "Ask Akshey to review."
        let after = "Earlier stuff here. Ask Akshay to review. And more after."
        XCTAssertEqual(CorrectionLearner.proposals(inserted: inserted, before: nil, after: after),
                       [.init(heard: "Akshey", corrected: "Akshay")])
    }

    func testEditingTheFirstWordNextToOtherText() {
        let inserted = "kubernets is down"
        let after = "Status: Kubernetes is down"
        XCTAssertEqual(CorrectionLearner.proposals(inserted: inserted, before: nil, after: after),
                       [.init(heard: "kubernets", corrected: "Kubernetes")])
    }

    // MARK: Watching a real insertion (fake field)

    @MainActor
    func testWatchLearnsSettledCorrectionNotHalfTypedWord() async throws {
        let store = DictionaryStore(fileURL: tempURL())
        let field = FakeField(text: "Notes: Deploy the Kubernets config.")
        let learner = CorrectionLearner(store: store, reader: FakeReader(field: field))
        learner.checkTimes = [0.05, 0.1, 0.15]
        var learnedPhrases: [String] = []
        learner.onLearn = { learnedPhrases += $0.map(\.phrase) }

        learner.observeInsertion(text: "Deploy the Kubernets config.", app: nil)
        field.text = "Notes: Deploy the Kuber config."            // half-way through retyping
        try await Task.sleep(for: .milliseconds(75))
        field.text = "Notes: Deploy the Kubernetes config."
        try await Task.sleep(for: .milliseconds(150))

        XCTAssertEqual(learnedPhrases, ["Kubernetes"])
        XCTAssertEqual(store.entries.map(\.phrase), ["Kubernetes"])
        XCTAssertEqual(store.entries.first?.soundsLike, ["kubernets"])
        XCTAssertEqual(store.entries.first?.source, .learned)
    }

    @MainActor
    func testWatchDoesNothingWhenLearningIsOff() async throws {
        let store = DictionaryStore(fileURL: tempURL())
        store.learnFromCorrections = false
        let field = FakeField(text: "Deploy the Kubernets config.")
        let learner = CorrectionLearner(store: store, reader: FakeReader(field: field))
        learner.checkTimes = [0.02]
        learner.observeInsertion(text: "Deploy the Kubernets config.", app: nil)
        field.text = "Deploy the Kubernetes config."
        try await Task.sleep(for: .milliseconds(60))
        XCTAssertTrue(store.entries.isEmpty)
    }

    @MainActor
    func testNextDictationTakesALastLook() {
        let store = DictionaryStore(fileURL: tempURL())
        let field = FakeField(text: "Hi Akshey,")
        let learner = CorrectionLearner(store: store, reader: FakeReader(field: field))
        learner.checkTimes = [60]
        learner.observeInsertion(text: "Hi Akshey,", app: nil)
        field.text = "Hi Akshay,"
        learner.dictationWillStart()
        XCTAssertEqual(store.entries.map(\.phrase), ["Akshay"])
    }

    @MainActor
    func testUnreadableOrSecureFieldIsSkipped() {
        let store = DictionaryStore(fileURL: tempURL())
        let learner = CorrectionLearner(store: store, reader: FakeReader(field: nil))
        learner.observeInsertion(text: "hello", app: nil)
        learner.dictationWillStart()
        XCTAssertTrue(store.entries.isEmpty)
    }

    // MARK: History "Teach a correction"

    @MainActor
    func testTeachFromHistory() throws {
        let store = DictionaryStore(fileURL: tempURL())
        let learner = CorrectionLearner(store: store, reader: FakeReader(field: nil))
        let entry = try learner.learn(from: HistoryCorrection(heard: "Kubernets", write: "Kubernetes", fixPastDictations: true))
        XCTAssertEqual(entry.phrase, "Kubernetes")
        XCTAssertEqual(entry.soundsLike, ["kubernets"])
        XCTAssertEqual(entry.source, .learned)
        XCTAssertThrowsError(try learner.learn(from: HistoryCorrection(heard: "the", write: "The")))
        XCTAssertThrowsError(try learner.learn(from: HistoryCorrection(heard: "x", write: "")))
    }

    func testRewritePastDictations() {
        XCTAssertEqual(CorrectionLearner.rewrite("Deploy the kubernets config. Kubernets!", heard: "Kubernets", write: "Kubernetes"),
                       "Deploy the Kubernetes config. Kubernetes!")
        XCTAssertEqual(CorrectionLearner.rewrite("the cooper-netties cluster", heard: "cooper netties", write: "Kubernetes"),
                       "the Kubernetes cluster")
        XCTAssertNil(CorrectionLearner.rewrite("subkubernetsx stays", heard: "kubernets", write: "Kubernetes"))
        XCTAssertEqual(CorrectionLearner.rewrite("cost $5", heard: "$5", write: "five dollars"), "cost five dollars")
    }

    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "bolo-dict-\(UUID().uuidString).json")
    }
}

@MainActor
final class FakeField {
    var text: String?
    init(text: String?) { self.text = text }
}

@MainActor
struct FakeReader: FocusedTextReading {
    let field: FakeField?
    func focusedField() -> FieldSnapshot? {
        guard let field, let text = field.text else { return nil }
        return FieldSnapshot(pid: 1, text: text, selection: nil, reread: { field.text })
    }
}
