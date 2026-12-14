import XCTest
@testable import Bolo

final class StyleSpellingTests: XCTestCase {
    private func uk(_ s: String) -> String {
        StyleRules.apply(s, style: .casual, category: .document, variant: .uk)
    }

    private func us(_ s: String) -> String {
        StyleRules.apply(s, style: .casual, category: .document, variant: .us)
    }

    func testListIsLargeAndClean() {
        XCTAssertGreaterThan(SpellingVariants.usToUK.count, 300)
        for (us, uk) in [("color", "colour"), ("organize", "organise"), ("center", "centre"), ("analyze", "analyse"),
                         ("traveled", "travelled"), ("behavior", "behaviour"), ("defense", "defence"), ("gray", "grey"),
                         ("catalog", "catalogue"), ("jewelry", "jewellery"), ("fulfill", "fulfil"), ("aluminum", "aluminium")] {
            XCTAssertEqual(SpellingVariants.usToUK[us], uk, us)
            XCTAssertEqual(SpellingVariants.ukToUS[uk], us, uk)
        }
        // Words whose spelling depends on meaning aren't in the list.
        for ambiguous in ["program", "check", "tire", "meter", "practice", "license", "story", "draft", "curb", "among", "learned"] {
            XCTAssertNil(SpellingVariants.usToUK[ambiguous], ambiguous)
        }
        XCTAssertTrue(SpellingVariants.licenseNotice.contains("Kevin Atkinson"))
        XCTAssertTrue(SpellingVariants.licenseNotice.contains("Geoff Kuenning"))
    }

    func testUSToUK() {
        XCTAssertEqual(uk("We'll organize the color review at the center."), "We'll organise the colour review at the centre.")
        XCTAssertEqual(uk("She traveled to analyze the behavior of gray whales."), "She travelled to analyse the behaviour of grey whales.")
    }

    func testUKToUS() {
        XCTAssertEqual(us("We'll organise the colour review at the centre."), "We'll organize the color review at the center.")
    }

    func testCaseIsPreserved() {
        XCTAssertEqual(uk("Color matters"), "Colour matters")
        XCTAssertEqual(uk("COLOR MATTERS"), "COLOUR MATTERS")
        XCTAssertEqual(uk("The color's tone"), "The colour's tone")
        // Mixed case is a name or identifier.
        XCTAssertEqual(uk("CoLoR"), "CoLoR")
        // Short all-caps words are probably acronyms.
        XCTAssertEqual(SpellingVariants.convert("GRAY", to: .uk), "GREY")
    }

    func testWholeWordsOnly() {
        XCTAssertEqual(uk("Colorado has colorful centers"), "Colorado has colourful centres")
        XCTAssertEqual(uk("A well-organized, color-coded plan"), "A well-organised, colour-coded plan")
    }

    func testNoChangesInsideURLsCodeOrIdentifiers() {
        let cases = [
            "Open https://example.com/color/center?theme=gray now",
            "Email color@center.com about it",
            "Set backgroundColor and color_picker in color.swift",
            "Run make --color and check ~/projects/color/center",
            "Use `color: gray` in the CSS",
            "Ping @color in #color-team",
            "See www.color.com/organize for details",
        ]
        for s in cases {
            let out = uk(s)
            // Only the plain words outside code may change; every protected span stays byte-identical.
            for span in ["https://example.com/color/center?theme=gray", "color@center.com", "backgroundColor", "color_picker",
                         "color.swift", "--color", "~/projects/color/center", "`color: gray`", "@color", "#color-team",
                         "www.color.com/organize"] where s.contains(span) {
                XCTAssertTrue(out.contains(span), "\(span) changed in: \(out)")
            }
        }
        XCTAssertEqual(uk("Set backgroundColor to gray"), "Set backgroundColor to grey")
    }

    func testHinglishUntouched() {
        XCTAssertEqual(SpellingVariants.convert("kal color theek hai", to: .uk), "kal colour theek hai")
        for word in ["hai", "kal", "yaar", "theek", "nahi"] {
            XCTAssertEqual(SpellingVariants.convert(word, to: .uk), word)
            XCTAssertEqual(SpellingVariants.convert(word, to: .us), word)
        }
    }

    func testIndianUsesBritishSpelling() {
        XCTAssertEqual(SpellingVariants.convert("organize the color", to: .india), "organise the colour")
    }
}
