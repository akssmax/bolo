// perfbench: times Bolo's dictation stages with the app's own Engine code, headlessly.
// Nothing here touches the microphone, the keyboard, the clipboard or any window.
//
//   perfbench parakeet --set ../data/en-us/manifest.jsonl [--limit 8] [--warmup]
//   perfbench apple    --set ../data/en-us/manifest.jsonl [--limit 4] [--locale en-US]
//   perfbench polish   [--prewarm] [--speak 2.0]      Foundation Models cleanup, one call
//   perfbench rules    --set ...                        TextCleaner over the references
//   perfbench resample                                   AudioRecorder's 48 → 16 kHz path
//
// Prints one JSON object per line. Times are milliseconds.
@preconcurrency import AVFoundation
import Foundation
import FoundationModels

struct Clip: Decodable { let id: String; let audio: String; let ref: String; let duration: Double }

var args = Array(CommandLine.arguments.dropFirst())
let mode = args.isEmpty ? "" : args.removeFirst()
func opt(_ name: String) -> String? {
    guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
    return args[i + 1]
}
func flag(_ name: String) -> Bool { args.contains(name) }

func ms(_ start: UInt64) -> Double { Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6 }
func now() -> UInt64 { DispatchTime.now().uptimeNanoseconds }
func emit(_ dict: [String: Any]) {
    let data = try! JSONSerialization.data(withJSONObject: dict, options: [.sortedKeys])
    print(String(data: data, encoding: .utf8)!)
    fflush(stdout)
}
func mb(_ bytes: UInt64?) -> Double { Double(bytes ?? 0) / 1_048_576 }

func clips() -> (URL, [Clip]) {
    let manifest = URL(fileURLWithPath: opt("--set") ?? "../data/en-us/manifest.jsonl")
    let limit = Int(opt("--limit") ?? "8") ?? 8
    let lines = try! String(contentsOf: manifest, encoding: .utf8).split(separator: "\n")
    let all = lines.map { try! JSONDecoder().decode(Clip.self, from: Data($0.utf8)) }
    // Dictation-length clips only (2–12 s).
    return (manifest.deletingLastPathComponent(), Array(all.filter { $0.duration >= 2 && $0.duration <= 12 }.prefix(limit)))
}

func load(_ url: URL) -> [Float] {
    let file = try! AVAudioFile(forReading: url)
    let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
    try! file.read(into: buffer)
    return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
}

/// The app appends one chunk per microphone buffer: 1024 frames at 48 kHz ≈ 341 samples at 16 kHz.
let chunk = 341

@MainActor
func runParakeet() async throws {
    let (dir, set) = clips()
    let t = ParakeetTranscriber()
    let before = MemoryUsage.current()
    var start = now()
    try await t.prepare { _, _ in }
    emit(["stage": "parakeet.load", "ms": ms(start), "footprint_before_mb": mb(before), "footprint_after_mb": mb(MemoryUsage.current())])
    if flag("--warmup") {
        start = now()
        await t.warmUp()
        emit(["stage": "parakeet.warmup", "ms": ms(start)])
    }
    for (i, clip) in set.enumerated() {
        let samples = load(dir.appending(path: clip.audio))
        try await t.begin()
        for s in stride(from: 0, to: samples.count, by: chunk) { t.append(Array(samples[s..<min(s + chunk, samples.count)])) }
        start = now()
        let text = try await t.finish()
        emit(["stage": "parakeet.finish", "i": i, "audio_s": clip.duration, "ms": ms(start), "chars": text.count])
    }
    emit(["stage": "parakeet.footprint", "mb": mb(MemoryUsage.current())])
}

@MainActor
func runApple() async throws {
    let (dir, set) = clips()
    let accent = AppleAccent(rawValue: opt("--locale") ?? "en-US") ?? .us
    let t = AppleSpeechTranscriber(accent: accent)
    var start = now()
    try await t.prepare { _, _ in }
    emit(["stage": "apple.prepare", "ms": ms(start)])
    try await Task.sleep(for: .seconds(1)) // let the background session finish setting up, as at idle
    for (i, clip) in set.enumerated() {
        let samples = load(dir.appending(path: clip.audio))
        start = now()
        try await t.begin()
        let beginMs = ms(start)
        for s in stride(from: 0, to: samples.count, by: chunk) {
            t.append(Array(samples[s..<min(s + chunk, samples.count)]))
            try await Task.sleep(for: .milliseconds(21)) // real time, as from the mic
        }
        start = now()
        let text = try await t.finish()
        emit(["stage": "apple.finish", "i": i, "audio_s": clip.duration, "begin_ms": beginMs, "ms": ms(start), "chars": text.count])
        try await Task.sleep(for: .seconds(1)) // the pause between dictations; the next session warms up
    }
}

/// Variants of the Foundation Models call, to see what the ~0.75 s is made of:
///   same    one session, prewarmed with the prompt prefix on key down, then used on key up
///   plain   no @Generable schema: plain text out
///   stream  @Generable, time to first and last snapshot
@MainActor
func runPolishVariant() async throws {
    let text = TextCleaner.clean(opt("--text") ?? "so um I think we should move the meeting to thursday at 4 and uh send the deck to priya before that")
    let speak = Double(opt("--speak") ?? "2.0") ?? 2.0
    let variant = opt("--variant") ?? "same"
    let session = LanguageModelSession(instructions: AICleaner.instructions)
    if variant == "same" { session.prewarm(promptPrefix: Prompt("Dictated text:\n")) }
    try await Task.sleep(for: .seconds(speak))
    let start = now()
    var first = 0.0
    switch variant {
    case "plain":
        let r = try await session.respond(to: "Dictated text:\n\(text)", options: GenerationOptions(temperature: 0))
        emit(["stage": "polish.plain", "ms": ms(start), "out": r.content])
    case "stream":
        let stream = session.streamResponse(to: "Dictated text:\n\(text)", generating: CleanedDictation.self, options: GenerationOptions(temperature: 0))
        for try await snap in stream { if first == 0, snap.content.text != nil { first = ms(start) } }
        emit(["stage": "polish.stream", "first_ms": first, "ms": ms(start)])
    default:
        let r = try await session.respond(to: "Dictated text:\n\(text)", generating: CleanedDictation.self, options: GenerationOptions(temperature: 0))
        emit(["stage": "polish.\(variant)", "ms": ms(start), "out": r.content.text])
    }
}

@MainActor
func runPolish() async {
    let text = opt("--text") ?? "so um I think we should move the meeting to thursday at 4 and uh send the deck to priya before that"
    let speak = Double(opt("--speak") ?? "2.0") ?? 2.0
    let prewarm = flag("--prewarm")
    if prewarm { ModelWarmup.prewarmCleanup() }
    // The user is still talking for `speak` seconds after the key goes down.
    try? await Task.sleep(for: .seconds(speak))
    let cleaned = TextCleaner.clean(text)
    let start = now()
    let out = await AICleaner.polish(cleaned)
    emit(["stage": "polish", "prewarm": prewarm, "ms": ms(start), "used": out != nil])
}

func runRules() {
    let (_, set) = clips()
    let texts = set.map { $0.ref.lowercased() }
    _ = texts.map { TextCleaner.clean($0) }
    let start = now()
    let rounds = 50
    for _ in 0..<rounds { for t in texts { _ = TextCleaner.clean(t) } }
    emit(["stage": "rules", "ms_per_text": ms(start) / Double(rounds * texts.count)])
}

/// AudioRecorder.process, as written: a new output buffer, a converter call, an Array copy and an
/// RMS loop per 1024-frame microphone buffer at 48 kHz.
func runResample() {
    let input = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 48_000, channels: 1, interleaved: false)!
    let output = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false)!
    let converter = AVAudioConverter(from: input, to: output)!
    let buffer = AVAudioPCMBuffer(pcmFormat: input, frameCapacity: 1024)!
    buffer.frameLength = 1024
    for i in 0..<1024 { buffer.floatChannelData![0][i] = sin(Float(i) * 0.05) * 0.1 }
    let n = 20_000
    let start = now()
    var total = 0
    for _ in 0..<n {
        let out = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: 1024 / 3 + 64)!
        var consumed = false
        var error: NSError?
        converter.convert(to: out, error: &error) { _, status in
            if consumed { status.pointee = .noDataNow; return nil }
            consumed = true; status.pointee = .haveData; return buffer
        }
        let chunk = Array(UnsafeBufferPointer(start: out.floatChannelData![0], count: Int(out.frameLength)))
        var sum: Float = 0
        for v in chunk { sum += v * v }
        total += chunk.count + Int(sum)
    }
    emit(["stage": "resample", "us_per_buffer": ms(start) * 1000 / Double(n), "realtime_share_pct": ms(start) / Double(n) / 21.33 * 100, "samples": total / n])
}

switch mode {
case "parakeet": try await runParakeet()
case "apple": try await runApple()
case "polish": await runPolish()
case "polishx": try await runPolishVariant()
case "rules": runRules()
case "resample": runResample()
case "memreadout": break
default: print("modes: parakeet | apple | polish | rules | resample"); exit(2)
}

/// The 1-second readout AppModel runs at idle: MemoryUsage.current() + appleSpeechService().
func runMemReadout() {
    let n = 200
    var start = now()
    for _ in 0..<n { _ = MemoryUsage.current() }
    let own = ms(start) / Double(n)
    start = now()
    for _ in 0..<n { _ = MemoryUsage.appleSpeechService() }
    let service = ms(start) / Double(n)
    var count: Int32 = proc_listallpids(nil, 0)
    emit(["stage": "memreadout", "current_ms": own, "service_ms": service, "pids": count])
    count = 0
}
if mode == "memreadout" { runMemReadout() }
