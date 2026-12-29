import XCTest
@testable import Bolo

/// Uses a fake microphone, so nothing here touches the hardware or asks for permission.
@MainActor
final class AudioRecorderTests: XCTestCase {
    private final class FakeMicrophone: @unchecked Sendable {
        private let lock = NSLock()
        private var _opened = 0, _closed = 0
        private var _deliver: (([Float]) -> Void)?
        let gate = DispatchSemaphore(value: 0)
        let blocks: Bool
        init(blocks: Bool = false) { self.blocks = blocks }

        var opened: Int { lock.withLock { _opened } }
        var closed: Int { lock.withLock { _closed } }
        func speak(_ chunk: [Float]) { lock.withLock { _deliver }?(chunk) }

        func open(_ deliver: @escaping ([Float]) -> Void) throws -> AudioRecorder.Close {
            lock.withLock { _opened += 1; _deliver = deliver }
            if blocks { gate.wait() }
            return { self.lock.withLock { self._closed += 1 } }
        }
    }

    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0..<200 where !condition() { try? await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(condition())
    }

    func testRecordsAndStops() async throws {
        let mic = FakeMicrophone()
        let recorder = AudioRecorder(open: mic.open)
        try await recorder.start()
        mic.speak([0.5, 0.5])
        recorder.stop()
        mic.speak([0.9]) // late audio is dropped
        XCTAssertEqual(recorder.samples, [0.5, 0.5])
        XCTAssertEqual(recorder.peak, 0.5, accuracy: 0.001)
        await waitUntil { mic.closed == 1 }
    }

    /// The bug: a stuck microphone froze the whole app for 10 s per key press.
    func testStuckMicrophoneTimesOutWithoutBlockingMain() async {
        let mic = FakeMicrophone(blocks: true)
        let recorder = AudioRecorder(timeout: 0.3, open: mic.open)
        var mainRan = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { mainRan = true }
        do {
            try await recorder.start()
            XCTFail("should time out")
        } catch {
            XCTAssertEqual(error as? AudioRecorder.RecorderError, .notResponding)
        }
        XCTAssertTrue(mainRan, "the main thread must stay free while the microphone opens")

        // Pressing again fails at once instead of lining up behind the stuck attempt.
        let began = Date()
        do { try await recorder.start(); XCTFail("should fail") } catch {}
        XCTAssertLessThan(Date().timeIntervalSince(began), 0.1)
        XCTAssertEqual(mic.opened, 1)

        // It comes back late: that microphone is closed again, and the next press works.
        mic.gate.signal()
        await waitUntil { mic.closed == 1 }
        mic.gate.signal()
        do { try await recorder.start() } catch { XCTFail("\(error)") }
        XCTAssertEqual(mic.opened, 2)
    }

    func testStopWhileOpeningNeverLeavesTheMicrophoneOn() async {
        let mic = FakeMicrophone(blocks: true)
        let recorder = AudioRecorder(open: mic.open)
        let start = Task { try await recorder.start() }
        await waitUntil { mic.opened == 1 }
        recorder.stop()
        mic.gate.signal()
        do { try await start.value; XCTFail("should be cancelled") } catch { XCTAssertTrue(error is CancellationError) }
        XCTAssertEqual(mic.closed, 1)
    }
}
