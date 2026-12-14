import XCTest
@testable import Bolo

final class StyleRulesTests: XCTestCase {
    private func apply(_ s: String, _ style: Style, _ category: AppCategory, _ variant: EnglishVariant = .us,
                       options: StyleRules.Options = .init()) -> String {
        StyleRules.apply(s, style: style, category: category, variant: variant, options: options)
    }

    // MARK: Formal

    func testFormal() {
        XCTAssertEqual(apply("I'm gonna send it by Friday", .formal, .email), "I'm going to send it by Friday.")
        XCTAssertEqual(apply("Thanks for the update.", .formal, .email), "Thanks for the update.")
        XCTAssertEqual(apply("Wanna grab lunch?", .formal, .email), "Want to grab lunch?")
        XCTAssertEqual(apply("Thanks", .formal, .email), "Thanks")
        XCTAssertEqual(apply("See the doc at bolo.app/docs", .formal, .document), "See the doc at bolo.app/docs.")
    }

    // MARK: Casual

    func testCasualDropsFinalStopInMessagingOnly() {
        XCTAssertEqual(apply("Sounds good, I'll be there at 6.", .casual, .personalMessaging), "Sounds good, I'll be there at 6")
        XCTAssertEqual(apply("Sounds good, I'll be there at 6.", .casual, .workMessaging), "Sounds good, I'll be there at 6")
        XCTAssertEqual(apply("Sounds good, I'll be there at 6.", .casual, .email), "Sounds good, I'll be there at 6.")
        // Keeps contractions, questions, ellipses and internal full stops.
        XCTAssertEqual(apply("Can't make it. Are you free tomorrow?", .casual, .personalMessaging), "Can't make it. Are you free tomorrow?")
        XCTAssertEqual(apply("Well...", .casual, .personalMessaging), "Well...")
        XCTAssertEqual(apply("Bring snacks, drinks etc.", .casual, .personalMessaging), "Bring snacks, drinks etc.")
    }

    // MARK: Very casual

    func testVeryCasual() {
        XCTAssertEqual(apply("Hey, running late. Give me ten minutes.", .veryCasual, .personalMessaging),
                       "hey, running late. give me ten minutes")
        // Names, "I" and acronyms keep their capitals.
        XCTAssertEqual(apply("Priya said hi to Priya's mom. I'm in.", .veryCasual, .personalMessaging),
                       "Priya said hi to Priya's mom. I'm in")
        XCTAssertEqual(apply("NASA launched it.", .veryCasual, .personalMessaging), "NASA launched it")
        // Optional lower-casing, and only in personal messaging.
        XCTAssertEqual(apply("Hey there.", .veryCasual, .personalMessaging, options: .init(lowercaseVeryCasual: false)), "Hey there")
        XCTAssertEqual(apply("Hey there.", .veryCasual, .workMessaging), "Hey there")
    }

    // MARK: Excited

    func testExcitedUsesExclamationsSparingly() {
        XCTAssertEqual(apply("Congrats on the launch. The team did great work.", .excited, .email),
                       "Congrats on the launch! The team did great work.")
        XCTAssertEqual(apply("Happy birthday Rahul", .excited, .personalMessaging), "Happy birthday Rahul!")
        XCTAssertEqual(apply("I'm so excited for Goa. See you Friday.", .excited, .email),
                       "I'm so excited for Goa! See you Friday.")
        // Questions and plain statements stay as they are.
        XCTAssertEqual(apply("Wow, did you see the numbers?", .excited, .email), "Wow, did you see the numbers?")
        XCTAssertEqual(apply("The report is attached.", .excited, .email), "The report is attached.")
        XCTAssertEqual(apply("Wowza is a word.", .excited, .email), "Wowza is a word.")
        // At most two.
        XCTAssertEqual(apply("Wow. Amazing. Congrats. Yay.", .excited, .email), "Wow! Amazing! Congrats. Yay.")
    }

    // MARK: Code

    func testCodeStyle() {
        XCTAssertEqual(apply("Rename userId to accountId in Auth.swift.", .code, .code), "rename userId to accountId in Auth.swift")
        XCTAssertEqual(apply("Git commit dash m fix the colour bug.", .code, .code), "git commit dash m fix the colour bug")
        XCTAssertEqual(apply("Open main.swift.", .code, .code), "open main.swift")
        XCTAssertEqual(apply("I think the bug is in parse_args.", .code, .code), "I think the bug is in parse_args")
        XCTAssertEqual(apply("Run npm test --watch", .code, .code), "run npm test --watch")
        XCTAssertEqual(apply("README.md needs an update.", .code, .code), "README.md needs an update")
    }

    // MARK: Raw

    func testRawLeavesTextAlone() {
        let s = "Summarise this colour report, keep it short. Then list three risks."
        XCTAssertEqual(apply(s, .raw, .ai, .uk), s)
        XCTAssertEqual(apply("  hello.  ", .raw, .ai), "hello.")
    }

    // MARK: Spelling per style

    func testSpellingAppliesOnlyToProseStyles() {
        XCTAssertEqual(apply("We'll organize the color review.", .formal, .email, .uk), "We'll organise the colour review.")
        XCTAssertEqual(apply("We'll organize the color review.", .casual, .personalMessaging, .india), "We'll organise the colour review")
        XCTAssertEqual(apply("set the color in theme.swift", .code, .code, .uk), "set the color in theme.swift")
        XCTAssertEqual(apply("organize the color", .raw, .ai, .uk), "organize the color")
    }

    func testIndianNumberHook() {
        var seen: [String] = []
        let out = StyleRules.apply("The budget is 1500000 and the colour is red.", style: .formal, category: .email, variant: .india,
                                   options: .init(indianNumbers: { s in seen.append(s); return s.replacingOccurrences(of: "1500000", with: "15,00,000") }))
        XCTAssertEqual(out, "The budget is 15,00,000 and the colour is red.")
        XCTAssertEqual(seen.count, 1)
        // Not called for other variants.
        _ = StyleRules.apply("1500000", style: .formal, category: .email, variant: .uk,
                             options: .init(indianNumbers: { _ in XCTFail("hook called for UK"); return "" }))
    }

    func testHinglishWordsAreKept() {
        let s = "Kal milte hain, theek hai? Color wala design bhej do."
        XCTAssertEqual(apply(s, .casual, .personalMessaging, .uk), "Kal milte hain, theek hai? Colour wala design bhej do")
    }

    func testResolvedOverload() {
        let r = ResolvedStyle(style: .casual, category: .personalMessaging, variant: .uk, mode: nil, lowercaseVeryCasual: true)
        XCTAssertEqual(StyleRules.apply("Love the color.", r), "Love the colour")
    }
}
