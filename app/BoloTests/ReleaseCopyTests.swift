import XCTest

/// The release lists only what's real: no "coming soon" cards or models "in training".
final class ReleaseCopyTests: XCTestCase {
    func testNoComingSoonCopyInTheApp() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Bolo")
        let banned = ["Coming soon", "Coming in the next build", "In training", "Our own", "our own Roman-script"]
        var hits: [String] = []
        let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)!
        for case let url as URL in files where url.pathExtension == "swift" {
            let lines = try String(contentsOf: url, encoding: .utf8).components(separatedBy: "\n")
            for (i, line) in lines.enumerated() {
                let code = line.trimmingCharacters(in: .whitespaces)
                guard !code.hasPrefix("//") else { continue }
                for phrase in banned where code.localizedCaseInsensitiveContains("\"" + phrase) || code.localizedCaseInsensitiveContains(phrase + "\"") || code.contains("“" + phrase) {
                    hits.append("\(url.lastPathComponent):\(i + 1): \(code)")
                }
                if code.contains("\""), banned.contains(where: { code.localizedCaseInsensitiveContains($0) }), code.contains("Text(") || code.contains("Pill(") || code.contains("pills:") {
                    hits.append("\(url.lastPathComponent):\(i + 1): \(code)")
                }
            }
        }
        XCTAssertEqual(hits, [], hits.joined(separator: "\n"))
    }
}
