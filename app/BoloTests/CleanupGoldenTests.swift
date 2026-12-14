import XCTest
@testable import Bolo

/// Thirty realistic, messy dictations and what Bolo's rules should paste (Light level, no AI).
/// These are the regression bar for the rule-based cleanup.
final class CleanupGoldenTests: XCTestCase {
    struct Golden {
        var input: String
        var expected: String
        var variant: EnglishVariant
        init(_ input: String, _ expected: String, _ variant: EnglishVariant) {
            self.input = input
            self.expected = expected
            self.variant = variant
        }
    }

    static let cases: [Golden] = [
        Golden("um hey team so uh just a quick update the build is is green and we'll ship on thursday at four pm actually five pm",
               "Hey team so just a quick update the build is green and we'll ship on Thursday at 5 pm.", .us),
        Golden("hi Priya comma can you send me the Q3 deck before the meeting question mark I need to check the numbers",
               "Hi Priya, can you send me the Q3 deck before the meeting? I need to check the numbers.", .us),
        Golden("so the plan for tomorrow is one finish the onboarding screens two fix the login crash and three write the release notes",
               "So the plan for tomorrow is:\n1. Finish the onboarding screens\n2. Fix the login crash\n3. Write the release notes", .us),
        Golden("yaar kal ki meeting cancel ho gayi hai toh hum log friday ko milte hain matlab saturday ko",
               "Yaar kal ki meeting cancel ho gayi hai toh hum log Saturday ko milte hain.", .us),
        Golden("please email the contract to rahul dot sharma at acme dot com by end of day",
               "Please email the contract to rahul.sharma@acme.com by end of day.", .us),
        Golden("uh the total comes to two thousand five hundred rupees including GST",
               "The total comes to ₹2,500 including GST.", .us),
        Golden("we closed the round at fifteen crore rupees and the valuation is one hundred and twenty crore",
               "We closed the round at ₹15 crore and the valuation is 120 crore.", .india),
        Golden("my number is nine eight seven six five four three two one zero call me after six pm",
               "My number is 987-654-3210 call me after 6 pm.", .us),
        Golden("let's meet at the cafe on Monday sorry Tuesday at eleven thirty am",
               "Let's meet at the cafe on Tuesday at 11:30 am.", .us),
        Golden("I think I think we should we should probably move the the launch",
               "I think we should probably move the launch.", .us),
        Golden("okay so first we need to update the docs second we need to tag the release and third we announce it on twitter",
               "1. We need to update the docs\n2. We need to tag the release\n3. We announce it on twitter", .us),
        Golden("can you can you remind me to call mom at seven tonight",
               "Can you remind me to call mom at seven tonight?", .us),
        Golden("the meeting's at three no wait four",
               "The meeting's at four.", .us),
        Golden("Dear Ankit new paragraph thanks for the quick turnaround on the designs period they look great exclamation mark new paragraph best comma Riya",
               "Dear Ankit\n\nThanks for the quick turnaround on the designs. They look great!\n\nBest, Riya", .us),
        Golden("the discount is twenty percent and it ends on the thirty first of December",
               "The discount is 20% and it ends on the 31st of December.", .us),
        Golden("the flat costs two hundred and fifty thousand pounds and the deposit is ten percent",
               "The flat costs £250,000 and the deposit is 10%.", .uk),
        Golden("I need to buy uh bullet point milk bullet point bread bullet point eggs",
               "I need to buy:\n- Milk\n- Bread\n- Eggs", .us),
        Golden("send the file to John actually send it to Sarah",
               "Send it to Sarah.", .us),
        Golden("the download link is bolo dot app slash download and the docs are at docs dot bolo dot app",
               "The download link is bolo.app/download and the docs are at docs.bolo.app", .us),
        Golden("we grew forty two percent year on year in twenty twenty five",
               "We grew 42% year on year in 2025.", .us),
        Golden("bhai mujhe do baje tak report chahiye nahi teen baje tak",
               "Bhai mujhe teen baje tak report chahiye.", .us),
        Golden("so basically um what I'm trying to say is that the API is kind of slow",
               "So basically what I'm trying to say is that the API is kind of slow.", .us),
        Golden("remind me to pay the electricity bill never mind I already paid it",
               "I already paid it.", .us),
        Golden("he said open quote we'll be there by noon close quote but they arrived at two",
               "He said \"we'll be there by noon\" but they arrived at two.", .us),
        Golden("check the file config dot yaml in the root folder",
               "Check the file config.yaml in the root folder.", .us),
        Golden("um I'll be like ten minutes late sorry",
               "I'll be like 10 minutes late sorry.", .us),
        Golden("the meeting is on the fifth of March at two thirty pm",
               "The meeting is on the 5th of March at 2:30 pm.", .us),
        Golden("add these to the list number one apples number two oranges number three bananas",
               "Add these to the list:\n1. Apples\n2. Oranges\n3. Bananas", .us),
        Golden("can we push the deadline to Friday or rather next Monday",
               "Can we push the deadline to next Monday?", .us),
        Golden("the project cost us two point five lakh rupees and took three months",
               "The project cost us ₹2.5 lakh and took three months.", .india),
    ]

    func testGoldenSet() {
        XCTAssertEqual(Self.cases.count, 30)
        for g in Self.cases {
            XCTAssertEqual(TextCleaner.clean(g.input, options: .init(level: .light, variant: g.variant)), g.expected, "input: \(g.input)")
        }
    }

    func testGoldenSetIsUntouchedAtLevelNone() {
        for g in Self.cases {
            XCTAssertEqual(TextCleaner.clean(g.input, options: .init(level: .none, variant: g.variant)), g.input)
        }
    }
}
