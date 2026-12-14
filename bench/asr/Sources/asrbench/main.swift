// asrbench: run one on-device speech model over one test set and write per-clip JSONL.
//
//   asrbench --engine parakeet  --set ../data/en-us/manifest.jsonl --out ../results/raw/x.jsonl
//   asrbench --engine apple     --locale en-IN --set ...
//   asrbench --engine whisperkit --model-folder ../models/whisper-turbo-632 --language en --set ...
//
// Each engine is set up the way the Bolo app uses it (app/Bolo/Engine/*). Timing:
//   load_sec        model load in this process (first run after download = "first load").
//   proc_sec        per clip, from "all audio available" to final text. For batch engines
//                   (Parakeet, Whisper) that is the end-of-audio-to-text latency in push-to-talk.
//   finalize_sec    Apple Speech only, --realtime clips: audio is fed at real speed as the app
//                   does while you talk; this is the wait after the last buffer.
// Memory: phys_footprint (what Activity Monitor shows) peak for the whole process, and the
// increase over the pre-load baseline. Neural Engine buffers are not all counted there.
@preconcurrency import AVFoundation
import CoreML
import FluidAudio
import Foundation
import Speech
import WhisperKit

// MARK: - Args

struct Args {
    var engine = ""
    var set = ""
    var out = ""
    var locale = "en-US"
    var modelFolder = ""
    var language: String? = nil
    var realtimeMin = 10.0  // clips at least this long also get a real-time-paced latency run
    var realtimeMax = 15.0
    var realtimeCount = 3
    var limit = Int.max
    var label = ""
    var loadOnly = false

    init() {
        var it = CommandLine.arguments.dropFirst().makeIterator()
        while let a = it.next() {
            switch a {
            case "--engine": engine = it.next()!
            case "--set": set = it.next()!
            case "--out": out = it.next()!
            case "--locale": locale = it.next()!
            case "--model-folder": modelFolder = it.next()!
            case "--language": language = it.next()!
            case "--realtime-count": realtimeCount = Int(it.next()!)!
            case "--limit": limit = Int(it.next()!)!
            case "--label": label = it.next()!
            case "--load-only": loadOnly = true
            default: fatalError("unknown arg \(a)")
            }
        }
    }
}

// MARK: - Helpers

struct Clip: Decodable { let id: String; let audio: String; let ref: String; let duration: Double }

func now() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e9 }

func footprintMB() -> (current: Double, peak: Double) {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
    let kr = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
        }
    }
    guard kr == KERN_SUCCESS else { return (0, 0) }
    return (Double(info.phys_footprint) / 1_048_576, Double(info.ledger_phys_footprint_peak) / 1_048_576)
}

func loadSamples(_ url: URL) throws -> [Float] {
    let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
    precondition(file.processingFormat.sampleRate == 16_000 && file.processingFormat.channelCount == 1, "need 16k mono")
    let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
    try file.read(into: buf)
    return Array(UnsafeBufferPointer(start: buf.floatChannelData![0], count: Int(buf.frameLength)))
}

func dirSizeMB(_ url: URL) -> Double {
    guard let e = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
    var total = 0
    for case let f as URL in e { total += (try? f.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0 }
    return Double(total) / 1_000_000
}

final class JSONL {
    let handle: FileHandle
    init(_ path: String) {
        FileManager.default.createFile(atPath: path, contents: nil)
        handle = FileHandle(forWritingAtPath: path)!
    }
    func write(_ obj: [String: Any]) {
        var d = try! JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys, .withoutEscapingSlashes])
        d.append(0x0A)
        handle.write(d)
    }
}

// MARK: - Engines

protocol Engine {
    var name: String { get }
    var modelSizeMB: Double { get }
    func load() async throws
    /// Batch: all audio at once, returns text.
    func transcribe(_ samples: [Float]) async throws -> String
    /// Real-time paced run; returns (text, seconds from last audio to text).
    func transcribeRealtime(_ samples: [Float]) async throws -> (String, Double)
}

extension Engine {
    // Batch engines: in push-to-talk, recording happens while you talk and the model only runs
    // after release, so end-of-audio-to-text equals the batch transcription time.
    func transcribeRealtime(_ samples: [Float]) async throws -> (String, Double) {
        let t0 = now()
        let text = try await transcribe(samples)
        return (text, now() - t0)
    }
}

final class ParakeetEngine: Engine, @unchecked Sendable {
    let name = "parakeet-tdt-0.6b-v2"
    var manager: AsrManager?
    var modelSizeMB: Double { dirSizeMB(AsrModels.defaultCacheDirectory(for: .v2)) }

    func load() async throws {
        let models = try await AsrModels.downloadAndLoad(version: .v2)  // same call as the app
        let m = AsrManager(config: .default)
        try await m.loadModels(models)
        manager = m
    }

    func transcribe(_ samples: [Float]) async throws -> String {
        // Same padding as ParakeetTranscriber.finish(): ≥1.3 s, plus 0.3 s trailing silence.
        var audio = samples
        let minimum = 16_000 + 4_800
        if audio.count < minimum { audio.append(contentsOf: [Float](repeating: 0, count: minimum - audio.count)) }
        else { audio.append(contentsOf: [Float](repeating: 0, count: 4_800)) }
        var state = TdtDecoderState.make(decoderLayers: await manager!.decoderLayerCount)
        let r = try await manager!.transcribe(audio, decoderState: &state)
        return r.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

final class WhisperEngine: Engine, @unchecked Sendable {
    let folder: String
    let language: String?
    var pipe: WhisperKit?
    var name: String { "whisperkit:" + URL(fileURLWithPath: folder).lastPathComponent }
    var modelSizeMB: Double { dirSizeMB(URL(fileURLWithPath: folder)) }

    init(folder: String, language: String?) { self.folder = folder; self.language = language }

    func load() async throws {
        let cfg = WhisperKitConfig(modelFolder: folder, tokenizerFolder: URL(fileURLWithPath: folder),
                                   verbose: false, logLevel: .error, prewarm: false, load: true, download: false)
        pipe = try await WhisperKit(cfg)
    }

    func transcribe(_ samples: [Float]) async throws -> String {
        let opts = DecodingOptions(task: .transcribe, language: language, temperature: 0,
                                   usePrefillPrompt: language != nil, detectLanguage: language == nil,
                                   skipSpecialTokens: true, withoutTimestamps: true)
        let rs = try await pipe!.transcribe(audioArray: samples, decodeOptions: opts)
        return rs.map(\.text).joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

final class AppleEngine: Engine, @unchecked Sendable {
    let wanted: String
    var locale: Locale!
    var name: String { "apple-speechtranscriber:\(wanted)" }
    var modelSizeMB: Double { -1 }  // system asset; size not exposed
    static let inputFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false)!

    init(locale: String) { wanted = locale }

    func module() -> SpeechTranscriber {
        // Same options as AppleSpeechTranscriber.makeModule in the app.
        SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [], attributeOptions: [])
    }

    func load() async throws {
        guard let l = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: wanted)) else {
            throw NSError(domain: "asrbench", code: 1, userInfo: [NSLocalizedDescriptionKey: "unsupported locale \(wanted)"])
        }
        locale = l
        if let req = try await AssetInventory.assetInstallationRequest(supporting: [module()]) {
            FileHandle.standardError.write("downloading Apple asset for \(wanted)…\n".data(using: .utf8)!)
            try await req.downloadAndInstall()
        }
    }

    struct Session {
        let analyzer: SpeechAnalyzer
        let cont: AsyncStream<AnalyzerInput>.Continuation
        let results: Task<String, Error>
        let format: AVAudioFormat
    }

    /// Like the app, a session is prepared before the key is pressed, so it is not timed.
    func makeSession() async throws -> Session {
        let m = module()
        let analyzer = SpeechAnalyzer(modules: [m])
        let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [m]) ?? Self.inputFormat
        try await analyzer.prepareToAnalyze(in: format)
        let (stream, cont) = AsyncStream<AnalyzerInput>.makeStream()
        let results = Task<String, Error> {
            var pieces: [String] = []
            for try await r in m.results where r.isFinal { pieces.append(String(r.text.characters)) }
            return pieces.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        try await analyzer.start(inputSequence: stream)
        return Session(analyzer: analyzer, cont: cont, results: results, format: format)
    }

    func buffers(_ samples: [Float], format: AVAudioFormat, chunk: Int) -> [AVAudioPCMBuffer] {
        let conv = format == Self.inputFormat ? nil : AVAudioConverter(from: Self.inputFormat, to: format)
        var out: [AVAudioPCMBuffer] = []
        var i = 0
        while i < samples.count {
            let n = min(chunk, samples.count - i)
            let b = AVAudioPCMBuffer(pcmFormat: Self.inputFormat, frameCapacity: AVAudioFrameCount(n))!
            b.frameLength = AVAudioFrameCount(n)
            samples.withUnsafeBufferPointer { b.floatChannelData![0].update(from: $0.baseAddress! + i, count: n) }
            if let conv {
                let o = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(Double(n) * format.sampleRate / 16_000) + 64)!
                var used = false
                var err: NSError?
                conv.convert(to: o, error: &err) { _, st in
                    if used { st.pointee = .noDataNow; return nil }
                    used = true; st.pointee = .haveData; return b
                }
                out.append(o)
            } else { out.append(b) }
            i += n
        }
        return out
    }

    func transcribe(_ samples: [Float]) async throws -> String {
        let s = try await makeSession()
        let bufs = buffers(samples, format: s.format, chunk: 1_600)
        let t0 = now()
        for b in bufs { s.cont.yield(AnalyzerInput(buffer: b)) }
        s.cont.finish()
        try await s.analyzer.finalizeAndFinishThroughEndOfInput()
        let text = try await s.results.value
        lastProc = now() - t0
        return text
    }
    var lastProc = 0.0

    func transcribeRealtime(_ samples: [Float]) async throws -> (String, Double) {
        let s = try await makeSession()
        let bufs = buffers(samples, format: s.format, chunk: 1_600)  // 100 ms, like a mic tap
        let start = now()
        for (k, b) in bufs.enumerated() {
            let due = start + Double(k + 1) * 0.1
            let wait = due - now()
            if wait > 0 { try await Task.sleep(nanoseconds: UInt64(wait * 1e9)) }
            s.cont.yield(AnalyzerInput(buffer: b))
        }
        let t0 = now()
        s.cont.finish()
        try await s.analyzer.finalizeAndFinishThroughEndOfInput()
        let text = try await s.results.value
        return (text, now() - t0)
    }
}

// MARK: - Main

let args = Args()
let base = footprintMB().current
let engine: Engine
switch args.engine {
case "parakeet": engine = ParakeetEngine()
case "apple": engine = AppleEngine(locale: args.locale)
case "whisperkit": engine = WhisperEngine(folder: args.modelFolder, language: args.language)
default: fatalError("engine?")
}

let t0 = now()
do { try await engine.load() } catch {
    FileHandle.standardError.write("load failed: \(error)\n".data(using: .utf8)!)
    exit(2)
}
let loadSec = now() - t0
let afterLoad = footprintMB()
FileHandle.standardError.write(String(format: "[%@] loaded in %.2fs, footprint %.0f MB\n", engine.name, loadSec, afterLoad.current).data(using: .utf8)!)

if args.loadOnly {
    print(String(format: "{\"engine\":\"%@\",\"load_sec\":%.3f,\"footprint_mb\":%.1f,\"model_mb\":%.1f}",
                 engine.name, loadSec, afterLoad.current - base, engine.modelSizeMB))
    exit(0)
}

let setURL = URL(fileURLWithPath: args.set)
let clips = try String(contentsOf: setURL, encoding: .utf8).split(separator: "\n")
    .map { try! JSONDecoder().decode(Clip.self, from: Data($0.utf8)) }
    .prefix(args.limit)
let out = JSONL(args.out)

// Warm-up on the first clip (the app warms up after load); timed separately.
let warm = try loadSamples(setURL.deletingLastPathComponent().appendingPathComponent(clips.first!.audio))
let tw = now()
_ = try await engine.transcribe(warm)
let firstInferSec = now() - tw

var totalAudio = 0.0, totalProc = 0.0
for c in clips {
    let samples = try loadSamples(setURL.deletingLastPathComponent().appendingPathComponent(c.audio))
    let ts = now()
    let hyp = try await engine.transcribe(samples)
    var proc = now() - ts
    if let a = engine as? AppleEngine { proc = a.lastProc }  // exclude session setup (pre-warmed in app)
    totalAudio += c.duration; totalProc += proc
    out.write(["type": "clip", "id": c.id, "hyp": hyp, "audio_sec": c.duration, "proc_sec": proc])
    FileHandle.standardError.write(String(format: "%@ %.1fs→%.3fs | %@\n", c.id, c.duration, proc, String(hyp.prefix(80))).data(using: .utf8)!)
}

// End-of-audio-to-text latency on 10–15 s clips, paced at real time for streaming engines.
var latencies: [Double] = []
for c in clips.filter({ $0.duration >= args.realtimeMin && $0.duration <= args.realtimeMax }).prefix(args.realtimeCount) {
    let samples = try loadSamples(setURL.deletingLastPathComponent().appendingPathComponent(c.audio))
    let (_, lat) = try await engine.transcribeRealtime(samples)
    latencies.append(lat)
    out.write(["type": "latency", "id": c.id, "audio_sec": c.duration, "eoa_to_text_sec": lat])
}

let fp = footprintMB()
out.write([
    "type": "summary", "engine": engine.name, "label": args.label, "set": args.set,
    "load_sec": loadSec, "first_infer_sec": firstInferSec, "model_mb": engine.modelSizeMB,
    "rtf": totalProc / max(totalAudio, 0.001), "audio_sec": totalAudio, "proc_sec": totalProc,
    "eoa_latency_sec": latencies.isEmpty ? -1 : latencies.sorted()[latencies.count / 2],
    "peak_footprint_mb": fp.peak, "baseline_footprint_mb": base, "peak_over_baseline_mb": fp.peak - base,
    "n": clips.count,
])
FileHandle.standardError.write(String(format: "[%@] RTF %.4f, peak %.0f MB\n", engine.name, totalProc / totalAudio, fp.peak).data(using: .utf8)!)
