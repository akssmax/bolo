import os

/// Signposts for the dictation stages, so Instruments (Points of Interest) and
/// `xcrun xctrace record --template Logging` show where the time goes:
/// key down → recording started; key up → audio stopped → transcribed → rules → polish → pasted.
/// Costs a few nanoseconds when nothing is recording them.
enum PerfSignposts {
    static let signposter = OSSignposter(subsystem: "app.bolo.Bolo", category: .pointsOfInterest)

    @inline(__always)
    static func begin(_ name: StaticString) -> OSSignpostIntervalState {
        signposter.beginInterval(name, id: signposter.makeSignpostID())
    }

    @inline(__always)
    static func end(_ name: StaticString, _ state: OSSignpostIntervalState) {
        signposter.endInterval(name, state)
    }

    @inline(__always)
    static func event(_ name: StaticString) {
        signposter.emitEvent(name)
    }

    /// Times `body` as one interval.
    static func measure<T>(_ name: StaticString, _ body: () async throws -> T) async rethrows -> T {
        let state = begin(name)
        defer { end(name, state) }
        return try await body()
    }
}
