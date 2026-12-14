import AVFoundation
import Foundation

/// `BOLO_SELFTEST=/path/to/16k-mono.wav Bolo.app/Contents/MacOS/Bolo` transcribes the file with
/// every installed engine, prints the results and exits (0 if each produced text). No mic,
/// hotkey or UI. Used by scripts/release.sh to check that a signed, hardened Release build can
/// still load Apple Speech and the Parakeet / CoreML models. Then runs the text pipeline
/// (snippet → cleanup → style → dictionary) on fixed sentences with throwaway stores, never the
/// user's own snippets, styles or dictionary.
@MainActor
enum SelfTest {
    static var audioPath: String? { ProcessInfo.processInfo.environment["BOLO_SELFTEST"] }

    static func run(_ path: String) async -> Never {
        var ok = true
        do {
            let file = try AVAudioFile(forReading: URL(fileURLWithPath: path))
            let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
            try file.read(into: buffer)
            let samples = Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
            var engines: [Transcriber] = [AppleSpeechTranscriber(accent: .us)]
            if ParakeetTranscriber.isDownloaded { engines.append(ParakeetTranscriber()) }
            for engine in engines {
                do {
                    try await engine.prepare { _, _ in }
                    try await engine.begin()
                    engine.append(samples)
                    let start = Date()
                    let text = try await engine.finish()
                    let ms = Int(Date().timeIntervalSince(start) * 1000)
                    print("SELFTEST \(engine.displayName): \"\(text)\" (\(ms) ms)")
                    if text.isEmpty { ok = false }
                } catch {
                    print("SELFTEST \(engine.displayName) FAILED: \(error)")
                    ok = false
                }
            }
            if !ParakeetTranscriber.isDownloaded { print("SELFTEST Parakeet v2: skipped (not downloaded)") }
            if !(await pipeline()) { ok = false }
            print("SELFTEST memory: \(MemoryUsage.current().map(MemoryUsage.format) ?? "?")")
        } catch {
            print("SELFTEST FAILED to read \(path): \(error)")
            ok = false
        }
        fflush(stdout)
        exit(ok ? 0 : 1)
    }

    /// The text half of a dictation, with known answers. Rules only (no Apple Intelligence), so
    /// the result doesn't depend on the Mac.
    private static func pipeline() async -> Bool {
        let dir = FileManager.default.temporaryDirectory.appending(path: "bolo-selftest-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let snippets = SnippetStore(fileURL: dir.appending(path: "snippets.json"))
        let styles = StyleSettingsStore(fileURL: dir.appending(path: "styles.json"))
        let dictionary = DictionaryStore(fileURL: dir.appending(path: "dictionary.json"))
        _ = try? snippets.add(cue: "my booking link", text: "https://cal.com/bolo/30min")
        _ = try? dictionary.add(phrase: "Zerodha", soundsLike: ["zero dha"])
        func context(_ bundleID: String) -> AppContext {
            AppContext(bundleID: bundleID, appName: nil, url: nil, windowTitle: nil,
                       category: AppCategorizer.category(bundleID: bundleID), source: nil)
        }
        let cases: [(raw: String, app: String, variant: EnglishVariant, check: (String) -> Bool)] = [
            ("my booking link", "com.apple.TextEdit", .us, { $0 == "https://cal.com/bolo/30min" }),
            ("um open the zero dha app", "com.apple.TextEdit", .us, { $0 == "Open the Zerodha app." }),
            ("move the Zerodhar dashboard", "com.apple.TextEdit", .us, { $0.contains("Zerodha dashboard") }),
            ("let's meet at 3 pm no wait 4 pm", "com.apple.TextEdit", .us, { $0.contains("4") && !$0.contains("3") }),
            ("we will organize the color review", "com.apple.mail", .uk, { $0.contains("organise") && $0.contains("colour") }),
        ]
        var ok = true
        for c in cases {
            styles.settings.variant = c.variant
            let out = await AppModel.process(raw: c.raw, language: .english, context: context(c.app), level: .light,
                                             aiCleanup: false, snippets: snippets, styles: styles, dictionary: dictionary)
            let pass = c.check(out.text)
            if !pass { ok = false }
            print("SELFTEST pipeline \(pass ? "ok" : "FAILED"): \"\(c.raw)\" → \"\(out.text)\"")
        }
        return ok
    }
}
