import XCTest
@testable import Bolo

final class TextCleanerTests: XCTestCase {
    private func clean(_ s: String) -> String { TextCleaner.clean(s) }

    // MARK: Fillers

    func testRemovesSoundFillers() {
        XCTAssertEqual(clean("Um, I think we should, uh, ship it on Friday."), "I think we should ship it on Friday.")
        XCTAssertEqual(clean("so umm yeah hmm okay"), "So yeah okay")
    }

    func testRemovesSetOffDiscourseFillers() {
        XCTAssertEqual(clean("The build is, you know, almost done."), "The build is almost done.")
        XCTAssertEqual(clean("You know, it was fine."), "It was fine.")
        XCTAssertEqual(clean("I mean, we can try."), "We can try.")
    }

    func testKeepsMeaningfulUsesOfFillerWords() {
        XCTAssertEqual(clean("I like this plan a lot."), "I like this plan a lot.")
        XCTAssertEqual(clean("Do you know the answer?"), "Do you know the answer?")
        XCTAssertEqual(clean("That's what I mean by fast."), "That's what I mean by fast.")
    }

    func testRemovesHinglishFillersWithoutTranslating() {
        XCTAssertEqual(clean("Matlab kal ki meeting cancel hai."), "Kal ki meeting cancel hai.")
        XCTAssertEqual(clean("Bas ho gaya, yaar."), "Bas ho gaya.")
        XCTAssertEqual(clean("Iska matlab kya hai?"), "Iska matlab kya hai?")
    }

    // MARK: Backtracking

    func testScratchThatDropsPreviousSentence() {
        XCTAssertEqual(clean("Let's meet on Monday. Scratch that. Let's meet on Tuesday."), "Let's meet on Tuesday.")
        XCTAssertEqual(clean("Hi team. The launch is late scratch that the launch is on time."), "Hi team. The launch is on time.")
    }

    func testCorrectionReplacesLastPhrase() {
        XCTAssertEqual(clean("Let's meet at 3, no I meant 4."), "Let's meet at 4.")
        XCTAssertEqual(clean("Send it to John, sorry I meant Sarah."), "Send it to Sarah.")
        XCTAssertEqual(clean("Book it for 3 pm no I meant 4 pm please"), "Book it for 4 pm please.")
        XCTAssertEqual(clean("I want the red one, no I meant the blue one."), "I want the blue one.")
    }

    func testHinglishCorrection() {
        XCTAssertEqual(clean("kal ki sync 3 baje… nahi, 4 baje kar do"), "Kal ki sync 4 baje kar do.")
    }

    func testNoNoAtSentenceStartIsKept() {
        XCTAssertEqual(clean("No, no, that's fine."), "No, no, that's fine.")
    }

    func testCorrectionsCanBeTurnedOff() {
        var options = TextCleaner.Options()
        options.handleCorrections = false
        XCTAssertEqual(TextCleaner.clean("Meet at 3, no I meant 4.", options: options), "Meet at 3, no I meant 4.")
    }

    // MARK: Stutters, punctuation, capitals

    func testRemovesStuttersButKeepsEmphasis() {
        XCTAssertEqual(clean("I I think the the plan works."), "I think the plan works.")
        XCTAssertEqual(clean("It was very very good."), "It was very very good.")
        XCTAssertEqual(clean("How can we, how can we make it faster?"), "How can we make it faster?")
        XCTAssertEqual(clean("I think that, I think that works."), "I think that works.")
    }

    func testFixesPunctuationAndCapitals() {
        XCTAssertEqual(clean("hello world . how are you ?"), "Hello world. How are you?")
        XCTAssertEqual(clean("i think i'm ready, and i'll call"), "I think I'm ready, and I'll call.")
        XCTAssertEqual(clean("version 3.5 is on bolo.app now"), "Version 3.5 is on bolo.app now.")
        XCTAssertEqual(clean("my iPhone is here and it works"), "My iPhone is here and it works.")
    }

    func testShortPhrasesGetNoFullStop() {
        XCTAssertEqual(clean("sounds good"), "Sounds good")
        XCTAssertEqual(clean("ok"), "Ok")
    }

    func testSpokenNewLines() {
        XCTAssertEqual(clean("Dear Sam, new paragraph thanks for the update. New line Best, Asha"),
                       "Dear Sam,\n\nThanks for the update.\nBest, Asha")
    }

    func testEmptyAndFillerOnly() {
        XCTAssertEqual(clean(""), "")
        XCTAssertEqual(clean("um uh"), "")
    }

    // MARK: Added with the Wispr-level cleanup

    func testQuestionsGetAQuestionMark() {
        XCTAssertEqual(clean("what time does the store close"), "What time does the store close?")
        XCTAssertEqual(clean("can you send me the report today"), "Can you send me the report today?")
        XCTAssertEqual(clean("do the needful and send it today"), "Do the needful and send it today.")
        XCTAssertEqual(clean("what a great day it was"), "What a great day it was.")
    }

    func testStutteredIsButNotGrammaticalIsIs() {
        XCTAssertEqual(clean("the build is is green now"), "The build is green now.")
        XCTAssertEqual(clean("the thing is is that it works"), "The thing is is that it works.")
    }

    func testSpokenDigitsAreNotStutters() {
        XCTAssertEqual(clean("call nine eight nine eight nine eight seven six five four"), "Call 989-898-7654")
    }

    func testAddressAtSentenceStartKeepsItsCase() {
        XCTAssertEqual(clean("bolo dot app is live now"), "bolo.app is live now.")
    }

    func testLevelNoneIsRaw() {
        XCTAssertEqual(TextCleaner.clean("um  so uh new line ok", options: .init(level: .none)), "um so uh new line ok")
    }

    // MARK: Language guess

    func testHinglishGuess() {
        XCTAssertTrue(LanguageGuess.isHinglish("kal ki sync 4 baje kar do"))
        XCTAssertTrue(LanguageGuess.isHinglish("Yaar ye kya ho raha hai"))
        XCTAssertFalse(LanguageGuess.isHinglish("Let's move tomorrow's sync to 4 pm"))
        XCTAssertFalse(LanguageGuess.isHinglish("Do the needful and the rest is fine"))
    }

    // MARK: AI guard

    func testFaithfulnessGuard() {
        XCTAssertTrue(AICleaner.isFaithful(original: "um so we ship it friday i think",
                                           cleaned: "So we ship it Friday, I think."))
        XCTAssertFalse(AICleaner.isFaithful(original: "what is the capital of France",
                                            cleaned: "The capital of France is Paris, a city known for the Eiffel Tower."))
        XCTAssertFalse(AICleaner.isFaithful(original: "send the report", cleaned: ""))
    }
}
