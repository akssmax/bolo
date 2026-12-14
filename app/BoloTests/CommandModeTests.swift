import XCTest
@testable import Bolo

final class CommandModeTests: XCTestCase {
    func testTidyStripsLeadInAndQuotes() {
        XCTAssertEqual(CommandRewriter.tidy("Here's the rewritten text:\n\"Short and sweet.\"", original: "x"), "Short and sweet.")
        XCTAssertEqual(CommandRewriter.tidy("“Following up.”", original: "x"), "Following up.")
        XCTAssertEqual(CommandRewriter.tidy("- one\n- two", original: "a\n"), "- one\n- two\n")
        // Quotes inside the answer are left alone.
        XCTAssertEqual(CommandRewriter.tidy("\"Yes\" she said \"no\"", original: "x"), "\"Yes\" she said \"no\"")
    }

    func testWordCount() {
        XCTAssertEqual(CommandRewriter.wordCount("I wanted to quickly follow up — on this."), 8)
        XCTAssertEqual(CommandRewriter.wordCount("- one\n- two"), 2)
    }

    func testInstructionTidy() {
        XCTAssertEqual(CommandMode.tidyInstruction(" Make this shorter. "), "make this shorter")
        XCTAssertEqual(CommandMode.tidyInstruction("UK spelling!"), "UK spelling")
    }

    @MainActor
    func testHinglishIsRefused() async {
        do {
            _ = try await CommandRewriter.rewrite("kal meeting hai, tum aa rahe ho na", instruction: "make this shorter")
            XCTFail("expected a refusal")
        } catch {
            XCTAssertEqual(error as? CommandRewriter.Failure, .hinglish)
        }
    }

    func testRewriteOnDevice() async throws {
        if let problem = CommandRewriter.availabilityProblem { throw XCTSkip(problem) }
        let before = "I wanted to quickly follow up on what we discussed in yesterday's meeting about the launch timeline, because I think there might be a few things that we should probably revisit before we commit to the final date."
        let start = Date()
        let shorter = try await CommandRewriter.rewrite(before, instruction: "make this shorter")
        let bullets = try await CommandRewriter.rewrite("We need milk, eggs and bread, and also call the plumber.", instruction: "turn into bullet points")
        print("Command shorter (\(Int(Date().timeIntervalSince(start) * 1000)) ms): \(shorter)")
        print("Command bullets: \(bullets.debugDescription)")
        let formal = try await CommandRewriter.rewrite("hey can u send me the deck before tmrw, thx", instruction: "more formal")
        let grammar = try await CommandRewriter.rewrite("Me and him goes to the office every days.", instruction: "fix the grammar")
        print("Command formal: \(formal)")
        print("Command grammar: \(grammar)")
        XCTAssertLessThan(CommandRewriter.wordCount(shorter), CommandRewriter.wordCount(before))
        XCTAssertTrue(bullets.contains("- ") || bullets.contains("• "), bullets)
    }
}
