import XCTest
@testable import Bolo

final class MemoryUsageTests: XCTestCase {
    func testReadsOwnFootprint() throws {
        let bytes = try XCTUnwrap(MemoryUsage.current())
        XCTAssertGreaterThan(bytes, 5 * 1_048_576)
        XCTAssertLessThan(bytes, 64 * 1_073_741_824)
    }

    func testFormat() {
        XCTAssertEqual(MemoryUsage.format(140 * 1_048_576), "140 MB")
        XCTAssertEqual(MemoryUsage.format(1_288_490_189), "1.2 GB")
    }
}
