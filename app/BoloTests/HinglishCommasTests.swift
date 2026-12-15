import XCTest
@testable import Bolo

@MainActor
final class HinglishCommasTests: XCTestCase {
    private let names: Set<String> = ["America", "Priya", "Delhi"]
    private func fix(_ s: String) -> String { HinglishCommas.fix(s, isName: { self.names.contains($0) }) }

    func testCommaAfterEveryWordIsJoined() {
        XCTAssertEqual(fix("Aap, Kya, Kar, Rei, America, Bata, Engi, Jara."),
                       "Aap kya kar rei America bata engi jara.")
    }

    func testRunInsideALongerSentence() {
        XCTAssertEqual(fix("Kal meeting hai, Priya, Ko, Bolo, Jaldi, Aana. Theek hai."),
                       "Kal meeting hai, Priya ko bolo jaldi aana. Theek hai.")
    }

    func testAcronymsKeepCapitals() {
        XCTAssertEqual(fix("Mujhe, AI, Ka, Kaam, Karna, Hai."), "Mujhe AI ka kaam karna hai.")
    }

    func testRealListsAndNormalSentencesStay() {
        for s in ["Doodh, anda, bread aur chai le aana.",
                  "Hello, this is a test.",
                  "Haan, Priya, theek hai.",
                  "Kal Delhi ja rahe hain, wahan se Agra, phir Jaipur."] {
            XCTAssertEqual(fix(s), s)
        }
    }

    func testSpellerFindsNames() {
        XCTAssertTrue(SpellingNames.isName("America"))
        XCTAssertFalse(SpellingNames.isName("Kya"))
        XCTAssertFalse(SpellingNames.isName("Jara"))
    }
}
