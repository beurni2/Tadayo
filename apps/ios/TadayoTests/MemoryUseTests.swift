import TadayoCore
import XCTest

@testable import Tadayo

/// Spike S2's memory reading (`docs/plans/ios-b2-spike-photo.md` section 3): the process's
/// footprint and the most it has been. What the system still allows may read zero in the
/// simulator, which gives no limit, so it isn't checked here.
final class MemoryUseTests: XCTestCase {
    func testAReadingHasBytesInUseAndAPeakNoLower() throws {
        let reading = try XCTUnwrap(MemoryUse.read(at: .add))
        XCTAssertEqual(reading.mark, .add)
        XCTAssertGreaterThan(reading.inUse, 0)
        XCTAssertGreaterThanOrEqual(reading.peak, reading.inUse)
        XCTAssertGreaterThanOrEqual(reading.available, 0)
    }

    func testTheTasksPortIsGivenBackAfterEachReading() throws {
        // Each reading takes a reference to the task's port and gives it back, so many readings
        // leave the reference count where it was.
        let before = try XCTUnwrap(references())
        for _ in 0..<100 { _ = MemoryUse.read(at: .converted) }
        XCTAssertEqual(try XCTUnwrap(references()), before)
    }

    /// The user references this task holds to its own port's send right.
    private func references() -> mach_port_urefs_t? {
        let task = task_self_trap()
        defer { mach_port_deallocate(task, task) }
        var count: mach_port_urefs_t = 0
        // MACH_PORT_RIGHT_SEND, a macro with a cast, which Swift doesn't import.
        let send = mach_port_right_t(0)
        guard mach_port_get_refs(task, task, send, &count) == KERN_SUCCESS else { return nil }
        // Less the one this function holds.
        return count - 1
    }
}
