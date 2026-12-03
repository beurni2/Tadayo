import Darwin
import Foundation
import TadayoCore
import os

/// The share run's timings (`docs/plans/ios-b2-spike-share.md` section 0.9; `docs/TECH-DESIGN.md`
/// section 11): each instant as a signpost, for Instruments, and as milliseconds in the app
/// group's file, for the Lab's log. The extension begins a run at `viewDidLoad`; the app adds its
/// marks to the same run when it finishes the add. Each mark reads the file again before it writes,
/// so the two processes' marks land in one run; two marks made at the same instant by both can
/// lose one, which the spike accepts. Step names and numbers only (T52); spike S2 adds memory
/// readings, the photo shared and what the conversion gave out
/// (`docs/plans/ios-b2-spike-photo.md` section 2).
@MainActor final class ShareClock {
    private static let signposter = OSSignposter(subsystem: "app.tadayo", category: "share")
    /// The most a process's start may lie before `viewDidLoad` to be the run's zero: more means
    /// the system kept the process from an earlier share, so `viewDidLoad` is the zero.
    static let launchWindow: TimeInterval = 10

    let file: ShareTimingsFile?
    let source: ShareTimings.Source
    private var firstFrame: OSSignpostIntervalState?

    init(file: ShareTimingsFile?, source: ShareTimings.Source) {
        self.file = file
        self.source = source
    }

    /// A new run, from the extension's `viewDidLoad`, in place of the last.
    func begin(at now: Date = Date()) {
        let launch = Self.processStart().flatMap { start in
            (0...Self.launchWindow).contains(now.timeIntervalSince(start)) ? start : nil
        }
        var timings = ShareTimings(
            startedAt: launch ?? now, start: launch == nil ? .viewDidLoad : .launch)
        timings.mark(.viewDidLoad, at: now, by: source)
        try? file?.write(timings)
        Self.signposter.emitEvent("share", "view_did_load")
        firstFrame = Self.signposter.beginInterval("first_frame")
    }

    /// Records `mark` now, in the last run.
    func mark(_ mark: ShareTimings.Mark, at date: Date = Date()) {
        Self.signposter.emitEvent("share", "\(mark.rawValue, privacy: .public)")
        if mark == .firstFrame, let interval = firstFrame {
            Self.signposter.endInterval("first_frame", interval)
            firstFrame = nil
        }
        guard let file, var timings = file.read() else { return }
        timings.mark(mark, at: date, by: source)
        try? file.write(timings)
    }

    /// Records a memory reading in the last run, written at once, so a reading made before the
    /// conversion is kept even if the system ends the extension during it (spike S2).
    func record(_ reading: ShareTimings.Memory?) {
        guard let reading, let file, var timings = file.read() else { return }
        timings.record(reading)
        try? file.write(timings)
    }

    /// Records what the conversion gave out, in the last run (spike S2).
    func record(_ conversion: ShareTimings.Conversion) {
        guard let file, var timings = file.read() else { return }
        timings.record(conversion)
        try? file.write(timings)
    }

    /// Records the photo shared in the last run in `file`, from the thread the photo is read on,
    /// before it converts, so it's kept even if the system ends the extension while converting
    /// (spike S2).
    nonisolated static func record(_ original: ShareTimings.Original, in file: ShareTimingsFile?) {
        guard let file, var timings = file.read() else { return }
        timings.record(original)
        try? file.write(timings)
    }

    /// When this process started, as the kernel says it.
    static func processStart() -> Date? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&name, u_int(name.count), &info, &size, nil, 0) == 0, size > 0 else {
            return nil
        }
        let start = info.kp_proc.p_un.__p_starttime
        guard start.tv_sec > 0 else { return nil }
        return Date(
            timeIntervalSince1970: TimeInterval(start.tv_sec)
                + TimeInterval(start.tv_usec) / 1_000_000)
    }
}
