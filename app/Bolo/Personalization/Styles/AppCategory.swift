import Foundation

/// What kind of app the text is going into. Decides the default style.
enum AppCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    /// ChatGPT, Claude, Perplexity: text goes in as said, punctuation only.
    case ai
    case email
    case workMessaging
    case personalMessaging
    case document
    /// Terminals, editors, coding CLIs: plain text, no capitals or final full stop.
    case code
    case other

    var id: String { rawValue }

    var label: String {
        switch self {
        case .ai: "AI"
        case .email: "Email"
        case .workMessaging: "Work messages"
        case .personalMessaging: "Personal messages"
        case .document: "Documents"
        case .code: "Code"
        case .other: "Other"
        }
    }

    var systemImage: String {
        switch self {
        case .ai: "sparkles"
        case .email: "envelope"
        case .workMessaging: "bubble.left.and.text.bubble.right"
        case .personalMessaging: "message"
        case .document: "doc.text"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .other: "square.grid.2x2"
        }
    }

    var isMessaging: Bool { self == .workMessaging || self == .personalMessaging }

    /// The style a category starts with before the user changes anything.
    var defaultStyle: Style {
        switch self {
        case .ai: .raw
        case .code: .code
        case .email, .document, .other: .formal
        case .workMessaging, .personalMessaging: .casual
        }
    }
}

/// Maps the frontmost app (and, for browsers, the page's domain) to an `AppCategory`.
/// Pure lookups; reading the browser's URL is `AppContextReader`'s job.
enum AppCategorizer {
    static let bundleIDs: [String: AppCategory] = [
        // Email
        "com.apple.mail": .email,
        "com.microsoft.Outlook": .email,
        "com.readdle.smartemail-Mac": .email,
        "com.readdle.SparkDesktop": .email,
        "com.superhuman.electron": .email,
        "com.mimestream.Mimestream": .email,
        "it.bloop.airmail2": .email,
        "com.freron.MailMate": .email,
        "org.mozilla.thunderbird": .email,
        "io.canarymail.mac": .email,
        "com.hey.app.desktop": .email,
        // Work messaging
        "com.tinyspeck.slackmacgap": .workMessaging,
        "com.microsoft.teams2": .workMessaging,
        "com.microsoft.teams": .workMessaging,
        "com.hnc.Discord": .workMessaging,
        "com.mattermost.desktop": .workMessaging,
        "us.zoom.xos": .workMessaging,
        "com.google.Chat": .workMessaging,
        "im.riot.app": .workMessaging,
        // Personal messaging
        "net.whatsapp.WhatsApp": .personalMessaging,
        "desktop.WhatsApp": .personalMessaging,
        "com.apple.MobileSMS": .personalMessaging,
        "ru.keepcoder.Telegram": .personalMessaging,
        "org.telegram.desktop": .personalMessaging,
        "com.facebook.archon": .personalMessaging,
        "com.facebook.archon.developerID": .personalMessaging,
        "org.whispersystems.signal-desktop": .personalMessaging,
        "com.viber.osx": .personalMessaging,
        "jp.naver.line.mac": .personalMessaging,
        // Documents
        "com.apple.Notes": .document,
        "com.apple.iWork.Pages": .document,
        "com.apple.iWork.Keynote": .document,
        "com.microsoft.Word": .document,
        "com.microsoft.Powerpoint": .document,
        "notion.id": .document,
        "com.apple.TextEdit": .document,
        "md.obsidian": .document,
        "net.shinyfrog.bear": .document,
        "com.ulyssesapp.mac": .document,
        "com.lukilabs.lukiapp": .document,
        "pro.writer.mac": .document,
        "com.apple.freeform": .document,
        // AI
        "com.openai.chat": .ai,
        "com.anthropic.claudefordesktop": .ai,
        "ai.perplexity.mac": .ai,
        "ai.perplexity.comet": .ai,
        "com.google.GeminiMacOS": .ai,
        // Code
        "com.apple.Terminal": .code,
        "com.googlecode.iterm2": .code,
        "com.mitchellh.ghostty": .code,
        "dev.warp.Warp-Stable": .code,
        "dev.warp.Warp": .code,
        "com.microsoft.VSCode": .code,
        "com.microsoft.VSCodeInsiders": .code,
        "com.todesktop.230313mzl4w4u92": .code, // Cursor
        "com.exafunction.windsurf": .code,
        "com.apple.dt.Xcode": .code,
        "dev.zed.Zed": .code,
        "com.sublimetext.4": .code,
        "com.panic.Nova": .code,
        "net.kovidgoyal.kitty": .code,
        "org.alacritty": .code,
        "com.github.wez.wezterm": .code,
        "co.zeit.hyper": .code,
    ]

    /// Bundle ID prefixes for app families (every JetBrains IDE, for example).
    static let bundlePrefixes: [(String, AppCategory)] = [
        ("com.jetbrains.", .code),
        ("com.google.android.studio", .code),
    ]

    static let browsers: Set<String> = [
        "com.apple.Safari", "com.apple.SafariTechnologyPreview",
        "com.google.Chrome", "com.google.Chrome.beta", "com.google.Chrome.dev", "com.google.Chrome.canary",
        "company.thebrowser.Browser", // Arc
        "company.thebrowser.dia",
        "com.microsoft.edgemac", "com.microsoft.edgemac.Beta", "com.microsoft.edgemac.Dev",
        "org.mozilla.firefox", "org.mozilla.firefoxdeveloperedition", "org.mozilla.nightly",
        "com.brave.Browser", "com.brave.Browser.beta",
        "com.operasoftware.Opera", "com.vivaldi.Vivaldi", "app.zen-browser.zen", "com.kagi.kagimacOS",
        "org.chromium.Chromium", "com.openai.atlas",
    ]

    /// Site domains. A host matches its own entry or any parent ("www.notion.so" → "notion.so").
    static let domains: [String: AppCategory] = [
        // Email
        "mail.google.com": .email,
        "outlook.live.com": .email,
        "outlook.office.com": .email,
        "outlook.office365.com": .email,
        "mail.yahoo.com": .email,
        "app.fastmail.com": .email,
        "mail.proton.me": .email,
        "app.hey.com": .email,
        "mail.zoho.com": .email,
        "mail.zoho.in": .email,
        // Personal messaging
        "web.whatsapp.com": .personalMessaging,
        "web.telegram.org": .personalMessaging,
        "messenger.com": .personalMessaging,
        "messages.google.com": .personalMessaging,
        // Work messaging
        "app.slack.com": .workMessaging,
        "teams.microsoft.com": .workMessaging,
        "teams.live.com": .workMessaging,
        "chat.google.com": .workMessaging,
        "discord.com": .workMessaging,
        // AI
        "chatgpt.com": .ai,
        "chat.openai.com": .ai,
        "claude.ai": .ai,
        "perplexity.ai": .ai,
        "gemini.google.com": .ai,
        "aistudio.google.com": .ai,
        "copilot.microsoft.com": .ai,
        "chat.deepseek.com": .ai,
        "grok.com": .ai,
        "chat.mistral.ai": .ai,
        "poe.com": .ai,
        "meta.ai": .ai,
        // Documents
        "docs.google.com": .document,
        "notion.so": .document,
        "notion.site": .document,
        "coda.io": .document,
        "quip.com": .document,
        "paper.dropbox.com": .document,
        "word.cloud.microsoft": .document,
        "onedrive.live.com": .document,
        "dropbox.com": .other,
        // Code
        "vscode.dev": .code,
        "github.dev": .code,
        "codesandbox.io": .code,
        "replit.com": .code,
        "stackblitz.com": .code,
        "colab.research.google.com": .code,
        "shell.cloud.google.com": .code,
    ]

    /// Page-title hints for when a browser won't give its URL ("Inbox (3) - me@gmail.com - Gmail").
    static let titleHints: [(String, AppCategory)] = [
        (" - Gmail", .email), (" - Outlook", .email),
        ("WhatsApp", .personalMessaging), ("Telegram Web", .personalMessaging),
        ("| Slack", .workMessaging), (" - Slack", .workMessaging), ("Microsoft Teams", .workMessaging),
        ("ChatGPT", .ai), (" - Claude", .ai), (" - Perplexity", .ai), (" - Gemini", .ai),
        (" - Google Docs", .document), ("| Notion", .document), (" - Notion", .document),
    ]

    static func isBrowser(_ bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return browsers.contains(bundleID)
    }

    /// The category for an app, using the page's URL (or, failing that, its title) for browsers.
    static func category(bundleID: String?, url: URL? = nil, windowTitle: String? = nil) -> AppCategory {
        guard let bundleID else { return .other }
        if isBrowser(bundleID) {
            if let url, let c = category(forURL: url) { return c }
            if let windowTitle, let c = category(forTitle: windowTitle) { return c }
            return .other
        }
        if let c = bundleIDs[bundleID] { return c }
        if let c = bundleIDs.first(where: { $0.key.caseInsensitiveCompare(bundleID) == .orderedSame })?.value { return c }
        if let (_, c) = bundlePrefixes.first(where: { bundleID.hasPrefix($0.0) }) { return c }
        return .other
    }

    /// Category for a web page, or nil if the site isn't known.
    static func category(forURL url: URL) -> AppCategory? {
        guard let host = url.host(percentEncoded: false) ?? URL(string: "https://" + url.absoluteString)?.host() else { return nil }
        return category(forHost: host)
    }

    static func category(forHost host: String) -> AppCategory? {
        var h = host.lowercased()
        if h.hasSuffix(".") { h.removeLast() }
        // Most specific first: "docs.google.com" before "google.com".
        while true {
            if let c = domains[h] { return c }
            guard let dot = h.firstIndex(of: ".") else { return nil }
            h = String(h[h.index(after: dot)...])
            if !h.contains(".") { return nil }
        }
    }

    static func category(forTitle title: String) -> AppCategory? {
        titleHints.first { title.localizedCaseInsensitiveContains($0.0) }?.1
    }
}
