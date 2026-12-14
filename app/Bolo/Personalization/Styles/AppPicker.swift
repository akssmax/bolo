import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// An app the user can pick for a per-app style or a snippet's "Works in".
struct AppInfo: Identifiable, Hashable, Sendable {
    var bundleID: String
    var name: String
    var url: URL?

    var id: String { bundleID }
}

/// Running and installed apps, read from this Mac only.
enum AppCatalog {
    /// Apps with a Dock icon that are running now, Bolo excluded, sorted by name.
    @MainActor
    static func running() -> [AppInfo] {
        let own = Bundle.main.bundleIdentifier
        var seen = Set<String>()
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app -> AppInfo? in
                guard let id = app.bundleIdentifier, id != own, seen.insert(id).inserted else { return nil }
                return AppInfo(bundleID: id, name: app.localizedName ?? id, url: app.bundleURL)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Apps in /Applications, /System/Applications and ~/Applications (one level of folders deep).
    static func installed() -> [AppInfo] {
        let fm = FileManager.default
        let roots = [URL(filePath: "/Applications"), URL(filePath: "/System/Applications"),
                     fm.homeDirectoryForCurrentUser.appending(path: "Applications")]
        var found: [String: AppInfo] = [:]
        func scan(_ dir: URL, depth: Int) {
            guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { return }
            for item in items {
                if item.pathExtension == "app" {
                    if let info = info(for: item), found[info.bundleID] == nil { found[info.bundleID] = info }
                } else if depth > 0, item.hasDirectoryPath {
                    scan(item, depth: depth - 1)
                }
            }
        }
        roots.forEach { scan($0, depth: 1) }
        return found.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func info(for appURL: URL) -> AppInfo? {
        guard let id = Bundle(url: appURL)?.bundleIdentifier else { return nil }
        var name = FileManager.default.displayName(atPath: appURL.path(percentEncoded: false))
        if name.hasSuffix(".app") { name = String(name.dropLast(4)) }
        return AppInfo(bundleID: id, name: name, url: appURL)
    }

    /// The app's name, or its bundle ID if it isn't installed.
    static func name(for bundleID: String) -> String {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID),
              let info = info(for: url) else { return bundleID }
        return info.name
    }

    @MainActor
    static func icon(for bundleID: String) -> NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path(percentEncoded: false))
    }

    /// Lets the user pick any app from disk.
    @MainActor
    static func chooseApp() -> AppInfo? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(filePath: "/Applications")
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Add"
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return info(for: url)
    }
}

/// The app's icon, or a letter tile like the mockup's when it isn't installed.
struct AppIconView: View {
    var bundleID: String
    var name: String
    var size: CGFloat = 28

    var body: some View {
        if let image = AppCatalog.icon(for: bundleID) {
            Image(nsImage: image)
                .resizable()
                .frame(width: size, height: size)
        } else {
            RoundedRectangle(cornerRadius: size * 0.28)
                .fill(.tint.opacity(0.8))
                .frame(width: size, height: size)
                .overlay {
                    Text(name.prefix(1).uppercased())
                        .font(.system(size: size * 0.46, weight: .bold))
                        .foregroundStyle(Color.boloAccent.readableGlyph)
                }
                .accessibilityHidden(true)
        }
    }
}

/// Installed apps, scanned once in the background.
@MainActor
enum InstalledAppsCache {
    private(set) static var apps: [AppInfo] = []
    private static var loading = false

    static func preload() async {
        guard apps.isEmpty, !loading else { return }
        loading = true
        apps = await Task.detached(priority: .utility) { AppCatalog.installed() }.value
        loading = false
    }
}

/// The items of an "Add an app" menu: running apps, installed apps, then any app from disk.
/// Use inside a `Menu`, or use `AddAppMenu` for a standalone button.
struct AddAppMenuItems: View {
    /// Apps already in the list, left out of the menu.
    var excluding: Set<String> = []
    var onPick: (AppInfo) -> Void

    var body: some View {
        let running = AppCatalog.running().filter { !excluding.contains($0.bundleID) }
        let runningIDs = Set(running.map(\.bundleID))
        let installed = InstalledAppsCache.apps.filter { !excluding.contains($0.bundleID) && !runningIDs.contains($0.bundleID) }
        if !running.isEmpty {
            Section("Running now") {
                ForEach(running) { app in
                    Button(app.name) { onPick(app) }
                }
            }
        }
        if !installed.isEmpty {
            Menu("Installed apps") {
                ForEach(installed) { app in
                    Button(app.name) { onPick(app) }
                }
            }
        }
        Divider()
        Button("Choose from Applications…") {
            if let app = AppCatalog.chooseApp() { onPick(app) }
        }
    }
}

/// "Add an app" button with a menu of apps.
struct AddAppMenu: View {
    var title = "Add an app"
    var excluding: Set<String> = []
    var onPick: (AppInfo) -> Void

    var body: some View {
        Menu {
            AddAppMenuItems(excluding: excluding, onPick: onPick)
        } label: {
            Label(title, systemImage: "plus")
        }
        .menuStyle(.button)
        .buttonStyle(.glass)
        .fixedSize()
        .task { await InstalledAppsCache.preload() }
    }
}
