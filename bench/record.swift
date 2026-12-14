#!/usr/bin/env swift
// Record your own test clips with a reference text, in the same format as the downloaded sets.
//
//   swift bench/record.swift <set-name> "<what you will say, exactly>"
//   e.g. swift bench/record.swift own-hinglish "kal ki meeting 4 baje kar do"
//
// Press Return to start, speak, press Return to stop. Writes 16 kHz mono WAV to
// bench/data/<set-name>/<set-name>-NNNNN.wav and appends to that folder's manifest.jsonl,
// so `scripts/run_asr.py` and `scripts/score.py` pick it up once the set is added to MATRIX.
// Hinglish references: write them in Roman script the way you would type them.
// The terminal app needs microphone permission (System Settings → Privacy → Microphone).
import AVFoundation
import Foundation

let args = CommandLine.arguments
guard args.count >= 3 else {
    print("usage: swift record.swift <set-name> \"<reference text>\"")
    exit(1)
}
let setName = args[1]
let reference = args[2...].joined(separator: " ")
let bench = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let dir = bench.appendingPathComponent("data/\(setName)")
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
let manifest = dir.appendingPathComponent("manifest.jsonl")
let existing = (try? String(contentsOf: manifest, encoding: .utf8))?.split(separator: "\n").count ?? 0
let id = String(format: "%@-%05d", setName, existing)
let wavURL = dir.appendingPathComponent("\(id).wav")

let target = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true)!
let floatTarget = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false)!
let engine = AVAudioEngine()
let input = engine.inputNode
let inFormat = input.outputFormat(forBus: 0)
let converter = AVAudioConverter(from: inFormat, to: floatTarget)!
let file = try AVAudioFile(forWriting: wavURL, settings: target.settings, commonFormat: .pcmFormatFloat32, interleaved: false)
var frames: AVAudioFramePosition = 0

print("Reference: \(reference)\nPress Return to start recording…", terminator: "")
_ = readLine()
input.installTap(onBus: 0, bufferSize: 4096, format: inFormat) { buffer, _ in
    let cap = AVAudioFrameCount(Double(buffer.frameLength) * 16_000 / inFormat.sampleRate) + 32
    guard let out = AVAudioPCMBuffer(pcmFormat: floatTarget, frameCapacity: cap) else { return }
    var done = false
    var err: NSError?
    converter.convert(to: out, error: &err) { _, status in
        if done { status.pointee = .noDataNow; return nil }
        done = true; status.pointee = .haveData; return buffer
    }
    if out.frameLength > 0 {
        try? file.write(from: out)
        frames += AVAudioFramePosition(out.frameLength)
    }
}
try engine.start()
print("● Recording. Press Return to stop.", terminator: "")
_ = readLine()
engine.stop()
input.removeTap(onBus: 0)

let duration = Double(frames) / 16_000
let line: [String: Any] = ["id": id, "audio": wavURL.lastPathComponent, "ref": reference,
                           "duration": (duration * 1000).rounded() / 1000, "speaker": NSUserName(), "source": "recorded"]
var data = try JSONSerialization.data(withJSONObject: line, options: [.sortedKeys, .withoutEscapingSlashes])
data.append(0x0A)
if let h = try? FileHandle(forWritingTo: manifest) {
    h.seekToEndOfFile(); h.write(data); try h.close()
} else {
    try data.write(to: manifest)
}
print(String(format: "Saved %@ (%.1f s) → %@", id, duration, wavURL.path))
