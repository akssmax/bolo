import AVFoundation
import XCTest
@testable import Bolo

/// Runs real speech (made with `say`) through each engine. Skipped when a model isn't installed.
@MainActor
final class TranscriberIntegrationTests: XCTestCase {
    private func spokenSamples(_ text: String) throws -> [Float] {
        let url = FileManager.default.temporaryDirectory.appending(path: "bolo-say-\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: url) }
        let say = Process()
        say.executableURL = URL(fileURLWithPath: "/usr/bin/say")
        say.arguments = ["-o", url.path, "--file-format=WAVE", "--data-format=LEF32@16000", text]
        try say.run()
        say.waitUntilExit()
        let file = try AVAudioFile(forReading: url)
        let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
        try file.read(into: buffer)
        return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
    }

    private func transcribe(_ t: Transcriber, _ samples: [Float]) async throws -> String {
        try await t.begin()
        stride(from: 0, to: samples.count, by: 1600).forEach { i in
            t.append(Array(samples[i..<min(i + 1600, samples.count)]))
        }
        return try await t.finish()
    }

    func testParakeetTranscribesSpeech() async throws {
        try XCTSkipUnless(ParakeetTranscriber.isDownloaded, "Parakeet v2 not downloaded")
        let t = ParakeetTranscriber()
        try await t.prepare { _, _ in }
        let samples = try spokenSamples("Let's move tomorrow's meeting to four in the afternoon.")
        let start = Date()
        let text = try await transcribe(t, samples)
        print("Parakeet: \(text) (\(Int(Date().timeIntervalSince(start) * 1000)) ms)")
        XCTAssertTrue(text.lowercased().contains("meeting"), text)
        XCTAssertTrue(text.lowercased().contains("afternoon"), text)
    }

    func testAppleSpeechTranscribesSpeech() async throws {
        let t = AppleSpeechTranscriber(accent: .us)
        do { try await t.prepare { _, _ in } } catch { throw XCTSkip("Apple Speech unavailable: \(error)") }
        let samples = try spokenSamples("Let's move tomorrow's meeting to four in the afternoon.")
        let start = Date()
        let text = try await transcribe(t, samples)
        print("Apple: \(text) (\(Int(Date().timeIntervalSince(start) * 1000)) ms)")
        XCTAssertTrue(text.lowercased().contains("meeting"), text)
    }

    func testAppleSpeechStreamsLiveWords() async throws {
        let t = AppleSpeechTranscriber(accent: .us)
        do { try await t.prepare { _, _ in } } catch { throw XCTSkip("Apple Speech unavailable: \(error)") }
        var updates: [String] = []
        t.onPartial = { settled, volatile in updates.append(settled + "|" + volatile) }
        let samples = try spokenSamples("Let's move tomorrow's meeting to four in the afternoon.")
        try await t.begin()
        for i in stride(from: 0, to: samples.count, by: 1600) {
            t.append(Array(samples[i..<min(i + 1600, samples.count)]))
            try await Task.sleep(for: .milliseconds(100)) // real time, as from the mic
        }
        _ = try await t.finish()
        try await Task.sleep(for: .milliseconds(100))
        print("Partials: \(updates.count) — \(updates.prefix(6))")
        XCTAssertTrue(updates.contains { !$0.hasSuffix("|") }, "expected live words before the end")
    }
}
