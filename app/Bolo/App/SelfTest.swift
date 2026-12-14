import AVFoundation
import Foundation

/// `BOLO_SELFTEST=/path/to/16k-mono.wav Bolo.app/Contents/MacOS/Bolo` transcribes the file with
/// every installed engine, prints the results and exits (0 if each produced text). No mic,
/// hotkey or UI. Used by scripts/release.sh to check that a signed, hardened Release build can
/// still load Apple Speech and the Parakeet / CoreML models.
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
            print("SELFTEST memory: \(MemoryUsage.current().map(MemoryUsage.format) ?? "?")")
        } catch {
            print("SELFTEST FAILED to read \(path): \(error)")
            ok = false
        }
        fflush(stdout)
        exit(ok ? 0 : 1)
    }
}
