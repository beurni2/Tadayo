import Foundation
import Synchronization
import Testing

@testable import TadayoCore

/// Spike S2's sampler (`docs/plans/ios-b2-spike-photo.md` section 3): the most a reading reached
/// while something ran, including a rise that fell again before the end. The waits suspend and
/// never block a thread.
@Suite struct PeakSamplerTests {
    /// A reading the test sets, and how many times it was read.
    @available(iOS 18, macOS 15, *)
    final class Gauge: Sendable {
        private let state = Mutex((value: Int?.none, reads: 0))

        func set(_ value: Int?) { state.withLock { $0.value = value } }

        var reads: Int { state.withLock { $0.reads } }

        func read() -> Int? {
            state.withLock { state in
                state.reads += 1
                return state.value
            }
        }

        /// Waits until it has been read `count` more times, or five seconds have passed.
        func waitForReads(_ count: Int) async throws {
            try await waitUntilRead(reads + count)
        }

        /// Waits until it has been read `total` times in all, or five seconds have passed.
        func waitUntilRead(_ total: Int) async throws {
            let deadline = ContinuousClock.now + .seconds(5)
            while reads < total, ContinuousClock.now < deadline {
                try await Task.sleep(for: .milliseconds(1))
            }
            #expect(reads >= total)
        }
    }

    @available(iOS 18, macOS 15, *)
    @Test func aRiseThatFellBeforeTheEndIsTheMost() async throws {
        let gauge = Gauge()
        gauge.set(10)
        let sampler = PeakSampler(every: 0.001, read: gauge.read)
        try await gauge.waitForReads(3)
        gauge.set(50)
        try await gauge.waitForReads(3)
        gauge.set(20)
        try await gauge.waitForReads(3)
        #expect(sampler.stop() == 50)
    }

    @available(iOS 18, macOS 15, *)
    @Test func theFirstReadingIsTakenAtOnceAndTheLastAtTheEnd() async throws {
        let gauge = Gauge()
        gauge.set(7)
        // A long interval: the reading in `init`, the thread's first, and the one at the end.
        let sampler = PeakSampler(every: 60, read: gauge.read)
        #expect(gauge.reads >= 1)
        try await gauge.waitUntilRead(2)
        gauge.set(9)
        #expect(sampler.stop() == 9)
    }

    @available(iOS 18, macOS 15, *)
    @Test func noReadingGivesNone() {
        let gauge = Gauge()
        let sampler = PeakSampler(every: 0.001, read: gauge.read)
        #expect(sampler.stop() == nil)
    }

    @available(iOS 18, macOS 15, *)
    @Test func readingStopsAtTheEnd() async throws {
        let gauge = Gauge()
        gauge.set(1)
        let sampler = PeakSampler(every: 0.001, read: gauge.read)
        try await gauge.waitForReads(2)
        #expect(sampler.stop() == 1)
        let stopped = gauge.reads
        try await Task.sleep(for: .milliseconds(50))
        // A reading under way when it stopped may finish; none starts after.
        #expect(gauge.reads <= stopped + 1)
        gauge.set(100)
        #expect(sampler.stop() == 1)
    }
}
