import AVFoundation

/// Captures the microphone and converts it to 16 kHz mono Float32, the format every speech
/// engine here wants. Adapted from Steady's AudioPipeline. Audio stays in memory only.
///
/// Opening the microphone can block for a long time: about 3 s for a Bluetooth headset, and 10 s
/// when macOS's audio service has a stuck device. So the hardware is only ever touched on
/// `queue`, never on the main thread, and `start()` gives up after `timeout`.
final class AudioRecorder: @unchecked Sendable {
    enum RecorderError: LocalizedError {
        case noMicrophone
        case notResponding
        var errorDescription: String? {
            switch self {
            case .noMicrophone: "No microphone was found. Check System Settings › Sound › Input."
            case .notResponding: "Microphone isn't responding. Try another input, or restart your Mac."
            }
        }
    }

    /// Stops the microphone it was returned for.
    typealias Close = () -> Void
    /// Opens the microphone, blocking until it runs, and passes on converted chunks.
    typealias Open = (_ deliver: @escaping ([Float]) -> Void) throws -> Close

    static let sampleRate: Double = 16_000
    static let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false)!

    private let open: Open
    private let timeout: TimeInterval
    private let queue = DispatchQueue(label: "app.bolo.microphone", qos: .userInteractive)
    /// Only used on `queue`.
    private var close: Close?

    private let lock = NSLock()
    private var _samples: [Float] = []
    private var _peak: Float = 0
    /// Goes up on every start and stop, so audio and late starts from an older recording are dropped.
    private var _take = 0
    /// A start timed out and is still blocking `queue`.
    private var _stuck = false

    init(timeout: TimeInterval = 5, open: @escaping Open = AudioRecorder.openMicrophone) {
        self.timeout = timeout
        self.open = open
    }

    /// Called on the audio thread with each converted chunk (16 kHz mono).
    var onChunk: (@Sendable ([Float]) -> Void)?
    /// Called on the audio thread with the RMS level of each chunk (0…1).
    var onLevel: (@Sendable (Float) -> Void)?

    var samples: [Float] { lock.withLock { _samples } }
    /// Samples recorded since `index`, for feeding a transcriber incrementally.
    func samples(from index: Int) -> [Float] {
        lock.withLock { index < _samples.count ? Array(_samples[index...]) : [] }
    }
    var sampleCount: Int { lock.withLock { _samples.count } }
    var duration: Double { Double(sampleCount) / Self.sampleRate }
    /// Loudest chunk so far, to tell silence from speech.
    var peak: Float { lock.withLock { _peak } }

    /// Returns once the microphone is running. Throws `CancellationError` if `stop()` came first.
    func start() async throws {
        let take: Int? = lock.withLock {
            // Don't line up more attempts behind one that is already stuck.
            if _stuck { return nil }
            _take += 1
            _samples.removeAll(keepingCapacity: true)
            _peak = 0
            return _take
        }
        guard let take else { throw RecorderError.notResponding }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            var waiting: CheckedContinuation<Void, Error>? = continuation // guarded by `lock`
            queue.async { [self] in
                let result = Result { try run(take) }
                let c = lock.withLock {
                    _stuck = false
                    defer { waiting = nil }
                    return waiting
                }
                c?.resume(with: result)
            }
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + timeout) { [self] in
                let c = lock.withLock {
                    if waiting != nil {
                        _stuck = true
                        if _take == take { _take += 1 } // if it does start later, it closes itself
                    }
                    defer { waiting = nil }
                    return waiting
                }
                c?.resume(throwing: RecorderError.notResponding)
            }
        }
    }

    /// Returns at once; the hardware is released in the background.
    func stop() {
        lock.withLock { _take += 1 }
        queue.async { [self] in
            close?()
            close = nil
        }
    }

    /// Runs on `queue`.
    private func run(_ take: Int) throws {
        close?()
        close = nil
        guard isCurrent(take) else { throw CancellationError() }
        let close = try open { [weak self] chunk in self?.receive(chunk, take: take) }
        guard isCurrent(take) else {
            close()
            throw CancellationError()
        }
        self.close = close
    }

    private func isCurrent(_ take: Int) -> Bool { lock.withLock { _take == take } }

    private func receive(_ chunk: [Float], take: Int) {
        guard !chunk.isEmpty else { return }
        var sum: Float = 0
        for v in chunk { sum += v * v }
        let rms = (sum / Float(chunk.count)).squareRoot()
        let current = lock.withLock {
            guard _take == take else { return false }
            _samples.append(contentsOf: chunk)
            _peak = max(_peak, rms)
            return true
        }
        guard current else { return }
        onChunk?(chunk)
        onLevel?(rms)
    }

    // MARK: - Hardware

    static func openMicrophone(_ deliver: @escaping ([Float]) -> Void) throws -> Close {
        // A fresh engine each time picks up the current default input device.
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0,
              let converter = AVAudioConverter(from: format, to: Self.format) else { throw RecorderError.noMicrophone }
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            if let chunk = convert(buffer, with: converter) { deliver(chunk) }
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw error
        }
        return {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
        }
    }

    private static func convert(_ buffer: AVAudioPCMBuffer, with converter: AVAudioConverter) -> [Float]? {
        let ratio = sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
        guard let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return nil }
        var consumed = false
        var error: NSError?
        converter.convert(to: out, error: &error) { _, status in
            if consumed {
                status.pointee = .noDataNow
                return nil
            }
            consumed = true
            status.pointee = .haveData
            return buffer
        }
        guard error == nil, out.frameLength > 0, let data = out.floatChannelData?[0] else { return nil }
        return Array(UnsafeBufferPointer(start: data, count: Int(out.frameLength)))
    }
}
