import TadayoCore
import XCTest

@testable import Tadayo

/// Spike S2's memory reading (`docs/plans/ios-b2-spike-photo.md` section 3): the process's
/// footprint follows memory it touches, its peak is no lower, and a sampler around a passing rise
/// keeps it after the memory is given back. What the system still allows reads zero in the
/// simulator, which gives no limit, so it's checked only on the device.
final class MemoryUseTests: XCTestCase {
    static let mebibyte = 1_048_576

    func testTheFootprintFollowsMemoryTouchedAndThePeakIsNoLower() throws {
        let before = try XCTUnwrap(MemoryUse.read(at: .add))
        XCTAssertEqual(before.mark, .add)
        XCTAssertNil(before.sampledPeak)
        let during = try touching(64 * Self.mebibyte) { try XCTUnwrap(MemoryUse.read(at: .add)) }
        // 64 MiB of random bytes, written: at least 48 MiB more, whatever else moved meanwhile.
        XCTAssertGreaterThanOrEqual(during.inUse - before.inUse, 48 * Self.mebibyte)
        // The kernel's peak, read from its own field, is never below the footprint: a field read
        // from the wrong place fails this.
        XCTAssertGreaterThanOrEqual(during.peak, during.inUse)
    }

    func testASamplerKeepsARiseThatPassedBeforeItStopped() throws {
        let start = try XCTUnwrap(MemoryUse.footprint())
        let sampler = PeakSampler(read: { MemoryUse.footprint() })
        // Held long enough for several readings, then given back before the sampler stops.
        touching(64 * Self.mebibyte) { Thread.sleep(forTimeInterval: 0.1) }
        let sampled = try XCTUnwrap(sampler.stop())
        XCTAssertGreaterThanOrEqual(sampled - start, 48 * Self.mebibyte)
        // Nor below anything the sampler read.
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(MemoryUse.read(at: .converted)).peak, sampled)
    }

    func testTheTasksPortIsGivenBackAfterEachReading() throws {
        // Each reading takes a reference to the task's port and gives it back, so many readings
        // leave the reference count where it was.
        let before = try XCTUnwrap(references())
        for _ in 0..<100 {
            _ = MemoryUse.read(at: .converted)
            _ = MemoryUse.footprint()
        }
        XCTAssertEqual(try XCTUnwrap(references()), before)
    }

    /// Runs `body` while `bytes` of random bytes are written and held, then gives them back.
    private func touching<T>(_ bytes: Int, _ body: () throws -> T) rethrows -> T {
        let memory = UnsafeMutableRawPointer.allocate(byteCount: bytes, alignment: 16)
        defer { memory.deallocate() }
        // Random, so the system can't compress the pages away.
        arc4random_buf(memory, bytes)
        return try body()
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
