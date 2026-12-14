import XCTest
@testable import Bolo

final class StyleCategorizerTests: XCTestCase {
    private func cat(_ id: String?, _ url: String? = nil, title: String? = nil) -> AppCategory {
        AppCategorizer.category(bundleID: id, url: url.flatMap(URL.init(string:)), windowTitle: title)
    }

    func testBundleIDs() {
        XCTAssertEqual(cat("com.apple.mail"), .email)
        XCTAssertEqual(cat("com.microsoft.Outlook"), .email)
        XCTAssertEqual(cat("com.readdle.SparkDesktop"), .email)
        XCTAssertEqual(cat("com.tinyspeck.slackmacgap"), .workMessaging)
        XCTAssertEqual(cat("com.microsoft.teams2"), .workMessaging)
        XCTAssertEqual(cat("com.hnc.Discord"), .workMessaging)
        XCTAssertEqual(cat("net.whatsapp.WhatsApp"), .personalMessaging)
        XCTAssertEqual(cat("com.apple.MobileSMS"), .personalMessaging)
        XCTAssertEqual(cat("ru.keepcoder.Telegram"), .personalMessaging)
        XCTAssertEqual(cat("com.apple.Notes"), .document)
        XCTAssertEqual(cat("com.apple.iWork.Pages"), .document)
        XCTAssertEqual(cat("com.microsoft.Word"), .document)
        XCTAssertEqual(cat("notion.id"), .document)
        XCTAssertEqual(cat("com.openai.chat"), .ai)
        XCTAssertEqual(cat("com.anthropic.claudefordesktop"), .ai)
        XCTAssertEqual(cat("ai.perplexity.mac"), .ai)
        XCTAssertEqual(cat("com.apple.Terminal"), .code)
        XCTAssertEqual(cat("com.googlecode.iterm2"), .code)
        XCTAssertEqual(cat("com.mitchellh.ghostty"), .code)
        XCTAssertEqual(cat("dev.warp.Warp-Stable"), .code)
        XCTAssertEqual(cat("com.microsoft.VSCode"), .code)
        XCTAssertEqual(cat("com.todesktop.230313mzl4w4u92"), .code)
        XCTAssertEqual(cat("com.apple.dt.Xcode"), .code)
        XCTAssertEqual(cat("com.jetbrains.intellij"), .code)
        XCTAssertEqual(cat("com.example.unknown"), .other)
        XCTAssertEqual(cat(nil), .other)
    }

    func testBrowsersUseTheDomain() {
        for browser in ["com.apple.Safari", "com.google.Chrome", "company.thebrowser.Browser", "com.microsoft.edgemac",
                        "org.mozilla.firefox", "com.brave.Browser"] {
            XCTAssertTrue(AppCategorizer.isBrowser(browser))
            XCTAssertEqual(cat(browser, "https://mail.google.com/mail/u/0/#inbox"), .email, browser)
            XCTAssertEqual(cat(browser, "https://web.whatsapp.com/"), .personalMessaging, browser)
            XCTAssertEqual(cat(browser, "https://chatgpt.com/c/123"), .ai, browser)
            XCTAssertEqual(cat(browser, "https://claude.ai/new"), .ai, browser)
            XCTAssertEqual(cat(browser, "https://docs.google.com/document/d/abc/edit"), .document, browser)
            XCTAssertEqual(cat(browser, "https://www.notion.so/team/Page-123"), .document, browser)
            XCTAssertEqual(cat(browser, "https://app.slack.com/client/T1/C2"), .workMessaging, browser)
            XCTAssertEqual(cat(browser, "https://example.com/"), .other, browser)
            XCTAssertEqual(cat(browser), .other, browser)
        }
    }

    func testDomainMatching() {
        XCTAssertEqual(AppCategorizer.category(forHost: "www.perplexity.ai"), .ai)
        XCTAssertEqual(AppCategorizer.category(forHost: "acme.notion.site"), .document)
        XCTAssertEqual(AppCategorizer.category(forHost: "MAIL.GOOGLE.COM."), .email)
        XCTAssertNil(AppCategorizer.category(forHost: "google.com"))
        XCTAssertNil(AppCategorizer.category(forHost: "notclaude.ai"))
        XCTAssertNil(AppCategorizer.category(forHost: "localhost"))
    }

    func testBrowserTitleFallback() {
        XCTAssertEqual(cat("com.google.Chrome", title: "Inbox (3) - me@example.com - Gmail"), .email)
        XCTAssertEqual(cat("company.thebrowser.Browser", title: "(2) WhatsApp"), .personalMessaging)
        XCTAssertEqual(cat("com.apple.Safari", title: "Weekly plan - Google Docs"), .document)
        XCTAssertEqual(cat("com.apple.Safari", title: "Claude Monet - Wikipedia"), .other)
        // A URL wins over the title.
        XCTAssertEqual(cat("com.apple.Safari", "https://chatgpt.com/", title: "Weekly plan - Google Docs"), .ai)
        // Non-browsers ignore both.
        XCTAssertEqual(cat("com.apple.mail", "https://chatgpt.com/", title: "ChatGPT"), .email)
    }

    func testAddressBarText() {
        XCTAssertEqual(AppContextReader.addressBarURL("mail.google.com/mail/u/0")?.host(), "mail.google.com")
        XCTAssertEqual(AppContextReader.addressBarURL("https://claude.ai/new")?.host(), "claude.ai")
        XCTAssertEqual(AppContextReader.addressBarURL("localhost:3000/app")?.host(), "localhost")
        XCTAssertNil(AppContextReader.addressBarURL("weather today"))
        XCTAssertNil(AppContextReader.addressBarURL("swift"))
        XCTAssertNil(AppContextReader.addressBarURL(""))
    }

    func testCategoryDefaults() {
        XCTAssertEqual(AppCategory.ai.defaultStyle, .raw)
        XCTAssertEqual(AppCategory.code.defaultStyle, .code)
        XCTAssertEqual(AppCategory.email.defaultStyle, .formal)
        XCTAssertEqual(AppCategory.personalMessaging.defaultStyle, .casual)
        XCTAssertTrue(AppCategory.workMessaging.isMessaging)
        XCTAssertFalse(AppCategory.email.isMessaging)
    }
}
