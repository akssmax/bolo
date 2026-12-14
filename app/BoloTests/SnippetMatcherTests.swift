import XCTest
@testable import Bolo

final class SnippetMatcherTests: XCTestCase {
    private let address = Snippet(cue: "my address", text: "12 MG Road\nBengaluru 560001")
    private let booking = Snippet(cue: "booking link", text: "https://cal.com/akshay/30")
    private let standup = Snippet(cue: "standup template", text: "Yesterday:\nToday:\nBlockers:")
    private let upi = Snippet(cue: "UPI id", text: "akshay@okicici")
    private let signOff = Snippet(cue: "sign off", text: "Thanks,\nAkshay")
    private let slackOnly = Snippet(cue: "deploy checklist", text: "1. Tests green\n2. Tag release", apps: ["com.tinyspeck.slackmacgap"])

    private var all: [Snippet] { [address, booking, standup, upi, signOff, slackOnly] }

    private func match(_ s: String, bundleID: String? = "com.apple.mail") -> SnippetMatch? {
        SnippetMatcher.match(s, in: all, bundleID: bundleID)
    }

    // MARK: Whole utterance

    func testExactCue() {
        XCTAssertEqual(match("booking link")?.snippet.id, booking.id)
        XCTAssertEqual(match("Booking link.")?.kind, .whole)
        XCTAssertEqual(match("Booking link.")?.text(), "https://cal.com/akshay/30")
        XCTAssertEqual(match("UPI ID")?.snippet.id, upi.id)
        XCTAssertEqual(match("Sign off.")?.snippet.id, signOff.id)
    }

    func testToleratesDeterminersFillersAndPunctuation() {
        XCTAssertEqual(match("My booking link.")?.snippet.id, booking.id)
        XCTAssertEqual(match("The booking link!")?.snippet.id, booking.id)
        XCTAssertEqual(match("Address.")?.snippet.id, address.id)
        XCTAssertEqual(match("Um, my address.")?.snippet.id, address.id)
        XCTAssertEqual(match("Okay, booking link please.")?.snippet.id, booking.id)
        XCTAssertEqual(match("Stand-up template")?.snippet.id, standup.id)
        XCTAssertEqual(match("stand up template")?.snippet.id, standup.id)
    }

    func testFuzzyMishearings() {
        XCTAssertEqual(match("My adress.")?.snippet.id, address.id)
        XCTAssertEqual(match("Booking links.")?.snippet.id, booking.id)
        XCTAssertEqual(match("Standup templates")?.snippet.id, standup.id)
        XCTAssertEqual(match("booking link")?.distance, 0)
        XCTAssertEqual(match("Booking lynk")?.distance, 1)
        // Too far off.
        XCTAssertNil(match("My dress."))
        XCTAssertNil(match("Cooking"))
    }

    func testExpansionIsTypedExactly() {
        let lower = Snippet(cue: "shrug", text: "  ¯\\_(ツ)_/¯ no caps, no stop  ")
        let m = SnippetMatcher.match("Shrug.", in: [lower], bundleID: nil)
        XCTAssertEqual(m?.expansion, lower.text)
        XCTAssertEqual(m?.text(cleaningSurroundingsWith: { _ in "SHOULD NOT BE USED" }), lower.text)
    }

    // MARK: Inline

    func testInlineInsert() throws {
        let m = try XCTUnwrap(match("You can book a slot here: insert my booking link"))
        XCTAssertEqual(m.kind, .inline)
        XCTAssertEqual(m.snippet.id, booking.id)
        XCTAssertEqual(m.text(cleaningSurroundingsWith: { TextCleaner.clean($0) }),
                       "You can book a slot here: https://cal.com/akshay/30")
    }

    func testInlinePasteAndStartWith() {
        XCTAssertEqual(match("Paste my UPI id please.")?.text(), "akshay@okicici")
        XCTAssertEqual(match("Paste my UPI id please.")?.kind, .whole)
        XCTAssertEqual(match("Start with my standup template.")?.text(), "Yesterday:\nToday:\nBlockers:")
        let m = match("Hi team, start with my standup template")
        XCTAssertEqual(m?.snippet.id, standup.id)
        XCTAssertEqual(m?.text(cleaningSurroundingsWith: { TextCleaner.clean($0) }), "Hi team,\nYesterday:\nToday:\nBlockers:")
    }

    func testInlineKeepsTheRestOfTheSentence() throws {
        let m = try XCTUnwrap(match("Insert the booking link and then pick any time"))
        XCTAssertEqual(m.text(cleaningSurroundingsWith: { TextCleaner.clean($0) }),
                       "https://cal.com/akshay/30 and then pick any time.")
        let n = try XCTUnwrap(match("Here it is, insert booking link. Talk soon."))
        XCTAssertEqual(n.text(cleaningSurroundingsWith: { TextCleaner.clean($0) }),
                       "Here it is, https://cal.com/akshay/30. Talk soon.")
    }

    func testInlineFuzzyOnlyWithStrongTriggers() {
        XCTAssertEqual(match("insert my adress")?.snippet.id, address.id)
        // "start with" needs the cue said exactly.
        XCTAssertNil(match("We should start with my adress"))
    }

    func testInlineCueMustEndThePhrase() {
        XCTAssertNil(match("Let's start with my address verification."))
        XCTAssertNil(match("Insert booking link details into the sheet."))
    }

    // MARK: No false positives

    func testNoFalsePositivesInNormalSentences() {
        let sentences = [
            "What is my address on file?",
            "Can you send me the booking link?",
            "I'll update the standup template tomorrow.",
            "My UPI id changed last week.",
            "Please sign off on the budget by Friday.",
            "We need to insert a new row in the table.",
            "Paste the logs into the ticket.",
            "Let's start with the agenda.",
            "The address is wrong on the invoice.",
            "Booking a link between the two systems is hard.",
            "Did you sign off yet?",
            "I'll end with a quick summary.",
            "The template for the standup is in Notion.",
            "Insert coin to continue.",
            "Kal milte hain, theek hai?",
            "Send me your address and I'll ship it.",
            "My address changed when I moved to Pune.",
            "Hey, are we still on for lunch?",
            "The booking was confirmed this morning.",
            "Please paste it in the channel.",
            "Start with the easy bugs first.",
            "I signed off the release notes.",
            "Our UPI payments failed twice today.",
            "Can we drop in on the design review?",
            "Type out the minutes and share them.",
            "The link is broken.",
            "Standing up the new template service took a day.",
            "Yesterday I worked on the onboarding flow.",
            "Thanks for the quick turnaround.",
            "Remind me to book the flight.",
        ]
        XCTAssertEqual(sentences.count, 30)
        for s in sentences {
            XCTAssertNil(match(s), "Unexpected snippet for: \(s)")
        }
    }

    // MARK: Scope

    func testScopedToApps() {
        XCTAssertEqual(match("Deploy checklist", bundleID: "com.tinyspeck.slackmacgap")?.snippet.id, slackOnly.id)
        XCTAssertNil(match("Deploy checklist", bundleID: "com.apple.mail"))
        XCTAssertNil(match("Deploy checklist", bundleID: nil))
        XCTAssertEqual(match("booking link", bundleID: nil)?.snippet.id, booking.id)
        XCTAssertTrue(slackOnly.applies(to: "COM.tinyspeck.slackmacgap"))
    }

    func testPrefersExactOverFuzzy() {
        let links = Snippet(cue: "booking links", text: "B")
        let m = SnippetMatcher.match("booking link", in: [links, booking], bundleID: nil)
        XCTAssertEqual(m?.snippet.id, booking.id)
    }

    // MARK: Tokens

    func testDynamicTokens() throws {
        var cal = Calendar(identifier: .gregorian)
        let tz = TimeZone(identifier: "Asia/Kolkata")!
        cal.timeZone = tz
        let now = try XCTUnwrap(cal.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 10, minute: 44)))
        let india = Locale(identifier: "en_IN")
        XCTAssertEqual(SnippetTokens.fill("{date}", now: now, locale: india, timeZone: tz), "15 December 2026")
        XCTAssertEqual(SnippetTokens.fill("{day}", now: now, locale: india, timeZone: tz), "Tuesday")
        XCTAssertEqual(SnippetTokens.fill("{date}", now: now, locale: Locale(identifier: "en_US"), timeZone: tz), "December 15, 2026")
        XCTAssertTrue(SnippetTokens.fill("{time}", now: now, locale: india, timeZone: tz).contains("10:44"))
        XCTAssertEqual(SnippetTokens.fill("Report for { Day }, {name}", now: now, locale: india, timeZone: tz), "Report for Tuesday, {name}")

        let note = Snippet(cue: "daily note", text: "Notes for {day}, {date}")
        let m = SnippetMatcher.match("Daily note", in: [note], bundleID: nil, now: now, locale: india, timeZone: tz)
        XCTAssertEqual(m?.expansion, "Notes for Tuesday, 15 December 2026")
    }

    // MARK: Helpers

    func testKeyAndEditDistance() {
        XCTAssertEqual(SnippetMatcher.key("The Stand-up Template!"), "standuptemplate")
        XCTAssertEqual(SnippetMatcher.key("my"), "my")
        XCTAssertEqual(SnippetMatcher.key("booking link two"), "bookinglink2")
        XCTAssertEqual(SnippetMatcher.editDistance("kitten", "sitting"), 3)
        XCTAssertEqual(SnippetMatcher.editDistance("", "abc"), 3)
    }
}
