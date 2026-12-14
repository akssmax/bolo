import XCTest
@testable import Bolo

/// Feature tests for the rule-based cleanup: backtracking, spoken punctuation, lists, numbers,
/// addresses, levels, variants and Hinglish. Each table row is one case.
final class CleanupTests: XCTestCase {
    private func clean(_ s: String, _ variant: EnglishVariant = .us, level: CleanupLevel = .light) -> String {
        TextCleaner.clean(s, options: .init(level: level, variant: variant))
    }

    private func check(_ cases: [(String, String)], _ variant: EnglishVariant = .us, level: CleanupLevel = .light,
                       file: StaticString = #filePath, line: UInt = #line) {
        for (input, expected) in cases {
            XCTAssertEqual(clean(input, variant, level: level), expected, "input: \(input)", file: file, line: line)
        }
    }

    // MARK: Backtracking

    func testContextualCorrections() {
        check([
            ("coffee at 2 actually 3", "Coffee at 3"),
            ("Coffee at 2. Actually 3.", "Coffee at 3."),
            ("send it to John sorry Sarah", "Send it to Sarah."),
            ("two coffees, make that three", "Three coffees"),
            ("let's meet on Monday no wait Tuesday at 4 pm", "Let's meet on Tuesday at 4 pm."),
            ("we need it by Friday or rather Thursday", "We need it by Thursday."),
            ("the meeting is at 3 pm I mean 4 pm", "The meeting is at 4 pm."),
            ("Meeting with Rahul at 5, sorry, 6", "Meeting with Rahul at 6."),
            ("let's meet at the cafe on Monday, actually at the office on Monday", "Let's meet at the office on Monday."),
            ("we need 3 actually 4 more people", "We need 4 more people."),
            ("book a table for Saturday wait Sunday", "Book a table for Sunday."),
            ("let's go with plan A scratch that plan B", "Let's go with plan B."),
            ("it costs 500 rupees sorry 600 rupees", "It costs ₹600"),
            ("I'll send it to Priya actually I'll do it myself", "I'll do it myself."),
            ("send the file to John actually send it to Sarah", "Send it to Sarah."),
        ])
    }

    /// Apple Speech punctuates as it goes, so a spoken correction arrives as its own sentence.
    func testCorrectionsInPunctuatedTranscripts() {
        check([
            ("Let's move tomorrow's meeting to 3 PM. No, wait. 4 p.m.", "Let's move tomorrow's meeting to 4 p.m."),
            ("Let's meet at 3 pm, no wait, 4 pm.", "Let's meet at 4 pm."),
            ("Send it to John. Sorry, Sarah.", "Send it to Sarah."),
            ("The call is on Monday. No, I meant Tuesday.", "The call is on Tuesday."),
        ])
    }

    func testNonCorrectiveUsesAreKept() {
        check([
            ("I actually enjoyed it", "I actually enjoyed it."),
            ("actually, I think so", "Actually, I think so."),
            ("I'm sorry for the delay", "I'm sorry for the delay."),
            ("sorry I'm late, the train was slow", "Sorry I'm late, the train was slow."),
            ("wait for me at the gate", "Wait for me at the gate."),
            ("can you make that happen by Friday", "Can you make that happen by Friday?"),
            ("no problem at all, see you then", "No problem at all, see you then."),
            ("That's what I mean by fast.", "That's what I mean by fast."),
            ("I tried calling actually it was fine", "I tried calling actually it was fine."),
            ("it costs 3 dollars actually", "It costs $3 actually."),
            ("Is it at 5? No, it's at 6.", "Is it at 5? No, it's at 6."),
        ])
    }

    func testNeverMind() {
        check([
            ("can you send me the file never mind", ""),
            ("Buy milk. Never mind.", ""),
            ("Call Mum tonight. Buy milk. Never mind.", "Call Mum tonight."),
            ("never mind the noise, let's start", "Never mind the noise, let's start."),
            ("order pizza never mind order burgers", "Order burgers"),
        ])
    }

    func testHinglishBacktracking() {
        check([
            ("kal 3 baje matlab 4 baje milte hain", "Kal 4 baje milte hain."),
            ("do baje nahi teen baje aana", "Teen baje aana"),
            ("main nahi aaunga kal", "Main nahi aaunga kal."),
            ("arre nahi, parso chalenge", "Arre nahi, parso chalenge."),
            ("meeting kal rakhte hain arre nahi parso rakhte hain", "Meeting parso rakhte hain."),
            ("iska matlab kya hai", "Iska matlab kya hai."),
        ])
    }

    // MARK: Spoken punctuation and commands

    func testSpokenPunctuation() {
        check([
            ("hello comma how are you question mark", "Hello, how are you?"),
            ("I'll be there at five period see you", "I'll be there at five. See you."),
            ("great job exclamation mark", "Great job!"),
            ("three things colon milk eggs bread", "Three things: milk eggs bread."),
            ("he said open quote hello close quote and left", "He said \"hello\" and left."),
            ("the price open bracket before tax close bracket is high", "The price (before tax) is high."),
            ("it was good em dash really good", "It was good—really good."),
            ("this is a well hyphen known issue", "This is a well-known issue."),
            ("this is all caps urgent please read", "This is URGENT please read."),
            ("bolo no space app", "Boloapp"),
            ("thanks smiley face", "Thanks :)"),
            ("Hi there. Period. Bye", "Hi there. Bye"),
            ("first part semicolon second part", "First part; second part."),
        ])
    }

    func testSpokenPunctuationLiteralUses() {
        check([
            ("the trial period ends tomorrow", "The trial period ends tomorrow."),
            ("we spoke for a long period of time", "We spoke for a long period of time."),
            ("this is a period piece", "This is a period piece."),
            ("add a comma after the name", "Add a comma after the name."),
            ("he has colon cancer", "He has colon cancer."),
            ("that's a big question mark over the plan", "That's a big question mark over the plan."),
            ("put a full stop there", "Put a full stop there."),
            ("please type it in all caps", "Please type it in all caps."),
            ("there's no space left in the car", "There's no space left in the car."),
            ("we launched a new line of products", "We launched a new line of products."),
            ("I need to dash to the store", "I need to dash to the store."),
        ])
    }

    func testLineBreaks() {
        check([
            ("dear Sam new paragraph thanks for the update new line best Asha", "Dear Sam\n\nThanks for the update\nBest Asha"),
            ("first draft new line second draft", "First draft\nSecond draft"),
        ])
    }

    // MARK: Lists

    func testSpokenLists() {
        check([
            ("my goals for today are one ship the app two fix the login bug three write the docs",
             "My goals for today are:\n1. Ship the app\n2. Fix the login bug\n3. Write the docs"),
            ("first we test the build second we ship it third we celebrate",
             "1. We test the build\n2. We ship it\n3. We celebrate"),
            ("things to buy bullet point milk bullet point eggs bullet point bread",
             "Things to buy:\n- Milk\n- Eggs\n- Bread"),
            ("aaj ke kaam pehla email bhejna doosra report banana teesra call karna",
             "Aaj ke kaam:\n1. Email bhejna\n2. Report banana\n3. Call karna"),
            ("number one fix the bug number two write tests", "1. Fix the bug\n2. Write tests"),
            ("we have three options: one, go now; two, wait; three, cancel.",
             "We have three options:\n1. Go now\n2. Wait\n3. Cancel"),
            ("the agenda is first the budget and second hiring. Then we break for lunch.",
             "The agenda is:\n1. The budget\n2. Hiring\n\nThen we break for lunch."),
        ])
    }

    func testListFalsePositives() {
        check([
            ("I have one dog and two cats", "I have one dog and two cats."),
            ("one dog two cats and three fish", "One dog two cats and three fish."),
            ("my first time was great and my second was better", "My first time was great and my second was better."),
            ("I need one or two days", "I need one or two days."),
            ("at first I thought it was fine", "At first I thought it was fine."),
            ("I came second in the race and first in the quiz", "I came second in the race and first in the quiz."),
            ("the first and second items are fine", "The first and second items are fine."),
            ("one more thing, the build is red", "One more thing, the build is red."),
        ])
    }

    // MARK: Numbers, money, times, dates, phones

    func testInverseNormalisation() {
        check([
            ("meet at four pm tomorrow", "Meet at 4 pm tomorrow."),
            ("call me at four thirty pm", "Call me at 4:30 pm."),
            ("at seven forty five p m we leave", "At 7:45 pm we leave."),
            ("it's twenty five percent off", "It's 25% off"),
            ("we sold one hundred and twenty units", "We sold 120 units."),
            ("version three point five is out", "Version 3.5 is out."),
            ("it was in nineteen ninety nine", "It was in 1999."),
            ("in twenty twenty six we grew", "In 2026 we grew."),
            ("we grew in two thousand and five", "We grew in 2005."),
            ("the twenty first century", "The 21st century"),
            ("I have two kids and twenty three cats", "I have two kids and 23 cats."),
            ("page five of the doc", "Page 5 of the doc."),
            ("between five and ten minutes", "Between 5 and 10 minutes."),
            ("we're up 40 percent", "We're up 40%"),
            ("pay five dollars and fifty cents", "Pay $5.50"),
            ("the event is on July fourth twenty twenty six", "The event is on July 4, 2026."),
            ("one of them is here", "One of them is here."),
            ("I'll be back in a second", "I'll be back in a second."),
        ])
    }

    func testIndianNumbersAndRupees() {
        check([
            ("that's two thousand rupees only", "That's ₹2,000 only"),
            ("he earns fifteen lakh a year", "He earns 15 lakh a year."),
            ("he earns fifteen lakh rupees", "He earns ₹15 lakh."),
            ("we raised two point five crore rupees", "We raised ₹2.5 crore."),
            ("the budget is one million five hundred thousand", "The budget is 15,00,000."),
            ("two lakh fifty thousand rupees", "₹2,50,000"),
            ("call me on nine eight seven six five four three two one zero", "Call me on 98765 43210."),
            ("my number is plus nine one nine eight seven six five double four three two one", "My number is +91 98765 44321."),
            ("on the fifth of March twenty twenty six", "On 5th March 2026."),
        ], .india)
    }

    func testWesternGroupingAndVariants() {
        XCTAssertEqual(clean("the budget is one million five hundred thousand"), "The budget is 1,500,000.")
        XCTAssertEqual(clean("call nine eight seven six five four three two one zero"), "Call 987-654-3210")
        XCTAssertEqual(clean("on the fifth of March we launch", .uk), "On 5 March we launch.")
        XCTAssertEqual(clean("on the fifth of March we launch", .us), "On the 5th of March we launch.")
        XCTAssertEqual(clean("it costs twenty pounds", .uk), "It costs £20")
        XCTAssertEqual(clean("it weighs five pounds of flour", .uk), "It weighs five pounds of flour.")
        XCTAssertEqual(clean("it costs twenty pounds", .us), "It costs 20 pounds.")
        XCTAssertEqual(clean("it went up twenty five per cent", .uk), "It went up 25%.")
    }

    func testHinglishNumbersStayAsSaid() {
        check([
            ("four baje milte hain", "4 baje milte hain."),
            ("do baje milte hain", "Do baje milte hain."),
            ("kal subah das baje meeting hai", "Kal subah das baje meeting hai."),
            ("mujhe teen sau rupaye chahiye", "Mujhe teen sau rupaye chahiye."),
            ("mujhe two thousand rupees chahiye", "Mujhe ₹2,000 chahiye"),
        ], .india)
    }

    // MARK: Addresses

    func testAddresses() {
        check([
            ("email me at john dot doe at gmail dot com", "Email me at john.doe@gmail.com"),
            ("go to bolo dot app slash download", "Go to bolo.app/download"),
            ("open the file report dot pdf", "Open the file report.pdf"),
            ("my email is priya underscore s at yahoo dot co dot in", "My email is priya_s@yahoo.co.in"),
            ("visit w w w dot example dot com", "Visit www.example.com"),
            ("mail me at rahul at the rate gmail dot com", "Mail me at rahul@gmail.com"),
            ("john.doe@gmail.com is my email", "john.doe@gmail.com is my email."),
            ("the site is bolo.app / download", "The site is bolo.app/download"),
            ("connect the dots on the map", "Connect the dots on the map."),
        ])
    }

    // MARK: Levels

    func testLevels() {
        let raw = "um so basically I think we should uh ship it on friday you know"
        XCTAssertEqual(clean(raw, level: .none), raw)
        XCTAssertEqual(clean(raw, level: .light), "So basically I think we should ship it on Friday you know.")
        XCTAssertEqual(clean(raw, level: .medium), "So I think we should ship it on Friday.")
        XCTAssertEqual(clean("Basically, the build is kind of broken.", level: .medium), "The build is broken.")
        XCTAssertEqual(clean("What kind of build is it?", level: .medium), "What kind of build is it?")
        XCTAssertEqual(clean("Do you know the answer?", level: .medium), "Do you know the answer?")
    }

    func testOptionsCanTurnFeaturesOff() {
        var o = TextCleaner.Options()
        o.normalizeNumbers = false
        o.formatLists = false
        o.spokenPunctuation = false
        o.formatAddresses = false
        XCTAssertEqual(TextCleaner.clean("it's twenty five percent off comma ok", options: o), "It's twenty five percent off comma ok.")
        XCTAssertEqual(TextCleaner.clean("one ship it two test it three tell them", options: o), "One ship it two test it three tell them.")
        XCTAssertEqual(TextCleaner.clean("mail john at gmail dot com", options: o), "Mail john at gmail dot com.")
    }

    // MARK: Paragraphs

    func testParagraphBreakAtTopicShift() {
        let raw = "The launch went well and the numbers look strong across every region we track. Sales are up and support tickets are down compared to last month. The team did a great job on the release notes too. Anyway, about the offsite next week, we still need a venue and a date that works for everyone."
        let out = clean(raw)
        XCTAssertTrue(out.contains("too.\n\nAnyway,"), out)
        XCTAssertEqual(clean("Anyway, short note."), "Anyway, short note.")
    }

    // MARK: Router and outcome

    func testRouter() {
        XCTAssertEqual(CleanupRouter.engine(language: .english, level: .light, wordCount: 10, foundationModelsAvailable: true, localLLMReady: true), .foundationModels)
        XCTAssertEqual(CleanupRouter.engine(language: .english, level: .light, wordCount: 10, foundationModelsAvailable: false, localLLMReady: true), .localLLM)
        XCTAssertEqual(CleanupRouter.engine(language: .english, level: .medium, wordCount: 10, foundationModelsAvailable: false, localLLMReady: false), .rulesOnly)
        XCTAssertEqual(CleanupRouter.engine(language: .hinglish, level: .light, wordCount: 10, foundationModelsAvailable: true, localLLMReady: true), .localLLM)
        XCTAssertEqual(CleanupRouter.engine(language: .hinglish, level: .light, wordCount: 10, foundationModelsAvailable: true, localLLMReady: false), .rulesOnly)
        XCTAssertEqual(CleanupRouter.engine(language: .hinglish, level: .light, wordCount: 10, foundationModelsAvailable: true, foundationModelsSupportsHinglish: true, localLLMReady: false), .foundationModels)
        XCTAssertEqual(CleanupRouter.engine(language: .english, level: .none, wordCount: 10, foundationModelsAvailable: true, localLLMReady: true), .rulesOnly)
        XCTAssertEqual(CleanupRouter.engine(language: .english, level: .light, wordCount: 2, foundationModelsAvailable: true, localLLMReady: true), .rulesOnly)
    }

    func testPipelineWithoutAIKeepsRulesAndUndo() async {
        let outcome = await CleanupPipeline.run(raw: "um meet at four pm", language: .english, level: .light, variant: .us, useAI: false)
        XCTAssertEqual(outcome.final, "Meet at 4 pm.")
        XCTAssertEqual(outcome.engine, .rulesOnly)
        XCTAssertEqual(outcome.undoText, "Meet at 4 pm.")
        XCTAssertFalse(outcome.aiChangedText)
    }

    // MARK: Faithfulness and prompts

    func testFaithfulnessLevels() {
        let original = "So I just wanted to say that I think the new design is basically really good and I think we should go ahead with it."
        let concise = "I think the new design is really good, and we should go ahead with it."
        XCTAssertFalse(AICleaner.isFaithful(original: original, cleaned: concise, level: .light))
        XCTAssertTrue(AICleaner.isFaithful(original: original, cleaned: concise, level: .medium))
        // New facts, numbers or names are refused even at Medium.
        XCTAssertFalse(AICleaner.isFaithful(original: original, cleaned: "Sarah thinks the new design is great and we should ship it Monday.", level: .medium))
        XCTAssertFalse(AICleaner.isFaithful(original: "meet at 4 pm with the team today", cleaned: "Meet at 5 pm with the team today.", level: .light))
        // Lost addresses, list items or a question that became an answer.
        XCTAssertFalse(AICleaner.isFaithful(original: "Email john.doe@gmail.com about the launch today.", cleaned: "Email John about the launch today."))
        XCTAssertFalse(AICleaner.isFaithful(original: "Today:\n1. Ship the app\n2. Fix bugs", cleaned: "Today: ship the app and fix bugs."))
        XCTAssertFalse(AICleaner.isFaithful(original: "Can you tell me what time it is?", cleaned: "It is time for you to tell me."))
        // Vocabulary words may be fixed in.
        XCTAssertTrue(AICleaner.isFaithful(original: "ask the cubernetes team to check it today", cleaned: "Ask the Kubernetes team to check it today.", vocabulary: ["Kubernetes"]))
    }

    func testPromptsCarryLevelStyleVocabularyAndHinglishRules() {
        let light = CleanupPrompt.instructions(for: CleanupRequest(level: .light, variant: .uk))
        XCTAssertTrue(light.contains("Do not reword"))
        XCTAssertTrue(light.contains("British English"))
        let medium = CleanupPrompt.instructions(for: CleanupRequest(level: .medium, style: "casual, for Slack", vocabulary: ["Bolo", "Qwen"]))
        XCTAssertTrue(medium.contains("more concise"))
        XCTAssertTrue(medium.contains("casual, for Slack"))
        XCTAssertTrue(medium.contains("Bolo, Qwen"))
        let hinglish = CleanupPrompt.instructions(for: CleanupRequest(language: .hinglish))
        XCTAssertTrue(hinglish.contains("Never translate"))
        XCTAssertTrue(hinglish.contains("Devanagari"))
        XCTAssertTrue(hinglish.contains("kal ki meeting"))
    }

    func testAnswerExtractionAndHinglishGuard() {
        XCTAssertEqual(CleanupPrompt.extractAnswer("<think>\n\n</think>\n\nCleaned: Hello there."), "Hello there.")
        XCTAssertEqual(CleanupPrompt.extractAnswer("\"Hi.\"\nDictated: more"), "Hi.")
        XCTAssertTrue(LocalLLMGuards.staysRoman(original: "kal ki meeting cancel hai yaar", cleaned: "Kal ki meeting cancel hai, yaar."))
        XCTAssertFalse(LocalLLMGuards.staysRoman(original: "kal ki meeting cancel hai yaar", cleaned: "Tomorrow's meeting is cancelled, friend."))
        XCTAssertFalse(LocalLLMGuards.staysRoman(original: "kal ki meeting cancel hai yaar", cleaned: "कल की मीटिंग कैंसल है यार।"))
    }

    func testAdaptiveTimeout() {
        XCTAssertEqual(CleanupPrompt.timeout(forWords: 10, level: .light), .milliseconds(2500))
        XCTAssertGreaterThan(CleanupPrompt.timeout(forWords: 150, level: .light), CleanupPrompt.timeout(forWords: 50, level: .light))
        XCTAssertGreaterThan(CleanupPrompt.timeout(forWords: 150, level: .medium), CleanupPrompt.timeout(forWords: 150, level: .light))
        XCTAssertEqual(CleanupPrompt.timeout(forWords: 5000, level: .medium), .seconds(12))
    }

    // MARK: Number parser

    func testNumberWordParser() {
        func value(_ s: String) -> String? {
            let keys = s.split(separator: " ").map(String.init)
            return NumberWords.parse(keys, from: 0, breaks: keys.map { _ in false }).map { p in
                p.plain + (p.keptScale.map { " " + $0 } ?? "") + (p.isOrdinal ? "th" : "")
            }
        }
        XCTAssertEqual(value("twenty-five"), "25")
        XCTAssertEqual(value("one hundred and five"), "105")
        XCTAssertEqual(value("two thousand twenty six"), "2026")
        XCTAssertEqual(value("fifteen lakh"), "15 lakh")
        XCTAssertEqual(value("5 thousand"), "5000")
        XCTAssertEqual(value("2.5 million"), "2.5 million")
        XCTAssertEqual(value("three point one four"), "3.14")
        XCTAssertEqual(value("twenty first"), "21th")
        XCTAssertEqual(value("one two"), "1")
        XCTAssertNil(value("and five"))
        XCTAssertEqual(NumberWords.grouped(1_500_000, indian: true), "15,00,000")
        XCTAssertEqual(NumberWords.grouped(1_500_000, indian: false), "1,500,000")
        XCTAssertEqual(NumberWords.grouped(12_34_56_789, indian: true), "12,34,56,789")
    }

    // MARK: Speed

    func testRulesAreFastFor150Words() {
        let sentence = "um so I think we should uh move the sync to thursday at four pm actually five pm and email john dot doe at gmail dot com about the twenty five percent discount. "
        let text = String(repeating: sentence, count: 5) // ~150 words
        XCTAssertGreaterThanOrEqual(text.split(separator: " ").count, 140)
        _ = clean(text) // warm the regex caches
        let start = ContinuousClock.now
        let runs = 20
        for _ in 0..<runs { _ = clean(text, .india) }
        let perRun = (ContinuousClock.now - start) / runs
        print("rules cleanup: \(perRun) per ~150 words")
        XCTAssertLessThan(perRun, .milliseconds(5), "took \(perRun) per 150 words")
    }
}
