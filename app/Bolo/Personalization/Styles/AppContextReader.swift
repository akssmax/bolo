import AppKit
import ApplicationServices

/// Where the dictated text is going: the app, and for browsers the page.
struct AppContext: Equatable, Sendable {
    var bundleID: String?
    var appName: String?
    /// The active tab's URL, for browsers that expose it.
    var url: URL?
    var windowTitle: String?
    var category: AppCategory
    /// How the URL was found, for debugging ("focused web area", "window document", "address bar", "title").
    var source: String?

    static let unknown = AppContext(bundleID: nil, appName: nil, url: nil, windowTitle: nil, category: .other, source: nil)
}

/// Reads the frontmost app's context through the Accessibility API. Bolo already has Accessibility
/// permission for pasting. Nothing is sent anywhere; the URL is only used to pick a category.
///
/// The calls talk to another process and can block briefly, so call `read(pid:bundleID:appName:)` off the
/// main thread (each call times out after 0.25 s). Without permission, or when a browser hides its URL,
/// this falls back to the window title and then to `.other`.
enum AppContextReader {
    static let timeout: Float = 0.25
    /// Limits for searching a window's element tree.
    static let maxNodes = 600
    static let maxDepth = 14

    @MainActor
    static func read(_ app: NSRunningApplication?) -> AppContext {
        guard let app else { return .unknown }
        return read(pid: app.processIdentifier, bundleID: app.bundleIdentifier, appName: app.localizedName)
    }

    static func read(pid: pid_t, bundleID: String?, appName: String?) -> AppContext {
        var context = AppContext(bundleID: bundleID, appName: appName, url: nil, windowTitle: nil,
                                 category: AppCategorizer.category(bundleID: bundleID), source: nil)
        guard AppCategorizer.isBrowser(bundleID), AXIsProcessTrusted() else { return context }

        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, timeout)
        let window: AXUIElement? = element(app, kAXFocusedWindowAttribute)
        context.windowTitle = window.flatMap { string($0, kAXTitleAttribute) }

        if let (url, source) = findURL(app: app, window: window) {
            context.url = url
            context.source = source
        }
        context.category = AppCategorizer.category(bundleID: bundleID, url: context.url, windowTitle: context.windowTitle)
        if context.url == nil, context.windowTitle != nil, context.category != .other { context.source = "title" }
        return context
    }

    // MARK: - Finding the URL

    private static func findURL(app: AXUIElement, window: AXUIElement?) -> (URL, String)? {
        // 1. The text field being dictated into sits inside the page's web area.
        if let focused: AXUIElement = element(app, kAXFocusedUIElementAttribute) {
            var node: AXUIElement? = focused
            for _ in 0..<40 {
                guard let current = node else { break }
                if string(current, kAXRoleAttribute) == "AXWebArea", let url = url(current, "AXURL") {
                    return (url, "focused web area")
                }
                node = element(current, kAXParentAttribute)
            }
        }
        guard let window else { return nil }
        // 2. Safari and others put the page URL on the window.
        if let url = url(window, kAXDocumentAttribute) { return (url, "window document") }
        // 3. Search the window for a web area, then for an address bar.
        var webArea: URL?
        var addressBar: URL?
        var queue: [(AXUIElement, Int)] = [(window, 0)]
        var visited = 0
        while !queue.isEmpty, visited < maxNodes, webArea == nil {
            let (node, depth) = queue.removeFirst()
            visited += 1
            let role = string(node, kAXRoleAttribute)
            if role == "AXWebArea" {
                webArea = url(node, "AXURL")
                continue // don't descend into page content
            }
            if addressBar == nil, role == kAXTextFieldRole as String || role == kAXComboBoxRole as String,
               let value = string(node, kAXValueAttribute), let url = addressBarURL(value) {
                addressBar = url
            }
            guard depth < maxDepth else { continue }
            for child in children(node) { queue.append((child, depth + 1)) }
        }
        if let webArea { return (webArea, "web area") }
        if let addressBar { return (addressBar, "address bar") }
        return nil
    }

    /// Turns an address bar's text into a URL: "mail.google.com/mail/u/0" → https://mail.google.com/mail/u/0.
    /// Search terms ("weather today") aren't URLs.
    static func addressBarURL(_ value: String) -> URL? {
        let v = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !v.isEmpty, !v.contains(" ") else { return nil }
        if v.hasPrefix("http://") || v.hasPrefix("https://") { return URL(string: v) }
        let host = v.split(separator: "/", maxSplits: 1).first.map(String.init) ?? v
        guard host.contains(".") || host.hasPrefix("localhost"), host.last?.isLetter == true || host.contains(":"),
              host.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" || $0 == ":" }) else { return nil }
        return URL(string: "https://" + v)
    }

    // MARK: - AX helpers

    private static func value(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var out: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &out) == .success else { return nil }
        return out
    }

    private static func element(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let v = value(element, attribute), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
        return (v as! AXUIElement)
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        value(element, attribute) as? String
    }

    private static func url(_ element: AXUIElement, _ attribute: String) -> URL? {
        guard let v = value(element, attribute) else { return nil }
        if CFGetTypeID(v) == CFURLGetTypeID() { return (v as! URL) }
        if let s = v as? String, let u = URL(string: s), u.scheme != nil { return u }
        return nil
    }

    private static func children(_ element: AXUIElement) -> [AXUIElement] {
        guard let v = value(element, kAXChildrenAttribute), let list = v as? [AnyObject] else { return [] }
        return list.compactMap { item in
            CFGetTypeID(item) == AXUIElementGetTypeID() ? (item as! AXUIElement) : nil
        }
    }
}
