import Foundation

/// `BOLO_HEADLESS=1` runs Bolo for measurement: no windows, no focus changes, and an in-memory
/// history so the real store isn't opened. Launch it with `open -g --env BOLO_HEADLESS=1 Bolo.app`.
enum Headless {
    static let isOn = ProcessInfo.processInfo.environment["BOLO_HEADLESS"] != nil
}
