import AVFoundation

/// Captures the microphone and converts it to 16 kHz mono Float32, the format every speech
/// engine here wants. Adapted from Steady's AudioPipeline. Audio stays in memory only.
final class AudioRecorder: @unchecked Sendable {
    enum RecorderError: LocalizedError {
        case noMicrophone
        var errorDescription: String? { "No microphone was found. Check System Settings › Sound › Input." }
    }

    static let sampleRate: Double = 16_000
    static let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false)!

    private var engine: AVAudioEngine?
    private var converter: AVAudioConverter?
    private let lock = NSLock()
    private var _samples: [Float] = []
    private var _peak: Float = 0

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

    func start() throws {
        stop()
        lock.withLock {
            _samples.removeAll(keepingCapacity: true)
            _peak = 0
        }
        // A fresh engine each time picks up the current default input device.
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw RecorderError.noMicrophone }
        converter = AVAudioConverter(from: format, to: Self.format)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.process(buffer)
        }
        engine.prepare()
        try engine.start()
        self.engine = engine
    }

    func stop() {
        guard let engine else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        self.engine = nil
        converter = nil
    }

    private func process(_ buffer: AVAudioPCMBuffer) {
        guard let converter else { return }
        let ratio = Self.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
        guard let out = AVAudioPCMBuffer(pcmFormat: Self.format, frameCapacity: capacity) else { return }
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
        guard error == nil, out.frameLength > 0, let data = out.floatChannelData?[0] else { return }
        let chunk = Array(UnsafeBufferPointer(start: data, count: Int(out.frameLength)))
        var sum: Float = 0
        for v in chunk { sum += v * v }
        let rms = (sum / Float(chunk.count)).squareRoot()
        lock.withLock {
            _samples.append(contentsOf: chunk)
            _peak = max(_peak, rms)
        }
        onChunk?(chunk)
        onLevel?(rms)
    }
}
