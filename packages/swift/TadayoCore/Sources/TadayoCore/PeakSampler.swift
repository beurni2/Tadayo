import Foundation
import Synchronization

/// The most a reading reaches while something runs, read at once and then every `interval` on a
/// thread of its own until `stop` (spike S2, `docs/plans/ios-b2-spike-photo.md` section 2: the
/// share extension's memory while it converts a photo, since the process's own peak is its
/// lifetime's, which an earlier share in the same process may have set). Numbers only.
@available(iOS 18, macOS 15, *)
public final class PeakSampler: Sendable {
    private struct State {
        var highest: Int?
        var running = true

        mutating func keep(_ value: Int?) {
            guard let value else { return }
            highest = max(highest ?? value, value)
        }
    }

    private let read: @Sendable () -> Int?
    private let state = Mutex(State())

    /// Starts reading: once now, then every `interval` seconds. `read` gives nil when it has no
    /// reading, which is skipped.
    public init(every interval: TimeInterval = 0.01, read: @escaping @Sendable () -> Int?) {
        self.read = read
        _ = sample()
        // A thread of its own, not the cooperative pool's, so a sleep between readings holds no
        // task's thread.
        let thread = Thread { [self] in
            while sample() { Thread.sleep(forTimeInterval: interval) }
        }
        thread.start()
    }

    /// Stops reading, after one last reading, and gives the most read, or nil if none was given.
    /// The thread ends at its next turn.
    public func stop() -> Int? {
        let last = read()
        return state.withLock { state in
            if state.running { state.keep(last) }
            state.running = false
            return state.highest
        }
    }

    /// Takes a reading, and says whether to go on.
    private func sample() -> Bool {
        let value = read()
        return state.withLock { state in
            guard state.running else { return false }
            state.keep(value)
            return true
        }
    }
}
