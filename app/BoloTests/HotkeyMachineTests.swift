import CoreGraphics
import XCTest
@testable import Bolo

final class HotkeyMachineTests: XCTestCase {
    func testHoldToTalk() {
        var m = HotkeyMachine()
        XCTAssertEqual(m.handle(.down(0)), .start)
        XCTAssertTrue(m.isRecording)
        XCTAssertEqual(m.handle(.up(1.2)), .stop)
        XCTAssertEqual(m.state, .idle)
    }

    func testShortTapIsDiscarded() {
        var m = HotkeyMachine()
        XCTAssertEqual(m.handle(.down(0)), .start)
        XCTAssertEqual(m.handle(.up(0.1)), .discardTap)
        XCTAssertFalse(m.isRecording)
    }

    func testDoubleTapStartsHandsFreeAndTapStops() {
        var m = HotkeyMachine()
        _ = m.handle(.down(0))
        _ = m.handle(.up(0.1))
        XCTAssertEqual(m.handle(.down(0.3)), .startHandsFree)
        XCTAssertEqual(m.handle(.up(0.4)), .none)
        XCTAssertTrue(m.isHandsFree)
        XCTAssertEqual(m.handle(.otherKey), .none, "typing doesn't stop hands-free")
        XCTAssertEqual(m.handle(.down(5)), .stop)
        XCTAssertEqual(m.handle(.up(5.1)), .none)
        XCTAssertEqual(m.state, .idle)
    }

    /// AppModel cancels the throwaway recording after the first tap and calls reset().
    /// That must not forget the tap, or double-tap never reaches hands-free.
    func testDoubleTapSurvivesResetAfterDiscardedTap() {
        var m = HotkeyMachine()
        XCTAssertEqual(m.handle(.down(0)), .start)
        XCTAssertEqual(m.handle(.up(0.1)), .discardTap)
        m.reset()
        XCTAssertEqual(m.handle(.down(0.3)), .startHandsFree)
        XCTAssertEqual(m.handle(.up(0.4)), .none)
        XCTAssertTrue(m.isHandsFree)
        XCTAssertEqual(m.handle(.down(4)), .stop)
        m.reset() // stopRecording() resets while the key is still down
        XCTAssertEqual(m.handle(.up(4.1)), .none)
        XCTAssertEqual(m.state, .idle)
    }

    func testSlowSecondTapIsANewHold() {
        var m = HotkeyMachine()
        _ = m.handle(.down(0))
        _ = m.handle(.up(0.1))
        XCTAssertEqual(m.handle(.down(2)), .start)
    }

    func testKeyPlusSpaceLocksHandsFree() {
        var m = HotkeyMachine()
        _ = m.handle(.down(0))
        XCTAssertEqual(m.handle(.space), .lockHandsFree)
        XCTAssertEqual(m.handle(.up(1)), .none, "releasing keeps recording")
        XCTAssertTrue(m.isHandsFree)
        XCTAssertEqual(m.handle(.down(3)), .stop)
    }

    func testOtherKeyWhileHoldingCancels() {
        var m = HotkeyMachine()
        _ = m.handle(.down(0))
        XCTAssertEqual(m.handle(.otherKey), .cancel)
        XCTAssertEqual(m.handle(.up(1)), .none)
        XCTAssertEqual(m.state, .idle)
    }

    func testEscapeCancelsHandsFree() {
        var m = HotkeyMachine()
        _ = m.handle(.down(0))
        _ = m.handle(.up(0.1))
        _ = m.handle(.down(0.2))
        _ = m.handle(.up(0.3))
        XCTAssertEqual(m.handle(.escape), .cancel)
        XCTAssertEqual(m.state, .idle)
    }

    func testResetWhileKeyHeldWaitsForRelease() {
        var m = HotkeyMachine()
        _ = m.handle(.down(0))
        m.reset()
        XCTAssertEqual(m.state, .suppressed)
        XCTAssertEqual(m.handle(.up(2)), .none)
        XCTAssertEqual(m.handle(.down(3)), .start)
    }

    func testTriggerDetection() {
        // fn key itself
        XCTAssertTrue(HotkeyMonitor.isTriggerDown(choice: .fn, flags: .maskSecondaryFn, keyCode: 63, wasDown: false))
        XCTAssertFalse(HotkeyMonitor.isTriggerDown(choice: .fn, flags: [], keyCode: 63, wasDown: true))
        // Another modifier changing while fn is held keeps it down; fn flag alone from another key doesn't start it.
        XCTAssertTrue(HotkeyMonitor.isTriggerDown(choice: .fn, flags: [.maskSecondaryFn, .maskShift], keyCode: 56, wasDown: true))
        XCTAssertFalse(HotkeyMonitor.isTriggerDown(choice: .fn, flags: [.maskSecondaryFn, .maskShift], keyCode: 56, wasDown: false))
        // Right option (device bit 0x40) vs left option (0x20)
        let right = CGEventFlags(rawValue: CGEventFlags.maskAlternate.rawValue | 0x40)
        let left = CGEventFlags(rawValue: CGEventFlags.maskAlternate.rawValue | 0x20)
        XCTAssertTrue(HotkeyMonitor.isTriggerDown(choice: .rightOption, flags: right, keyCode: 61, wasDown: false))
        XCTAssertFalse(HotkeyMonitor.isTriggerDown(choice: .rightOption, flags: left, keyCode: 58, wasDown: false))
        // Control + Option, but not with Command
        XCTAssertTrue(HotkeyMonitor.isTriggerDown(choice: .controlOption, flags: [.maskControl, .maskAlternate], keyCode: 58, wasDown: false))
        XCTAssertFalse(HotkeyMonitor.isTriggerDown(choice: .controlOption, flags: [.maskControl, .maskAlternate, .maskCommand], keyCode: 55, wasDown: false))
    }
}
