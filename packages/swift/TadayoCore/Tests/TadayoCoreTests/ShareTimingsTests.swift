import Foundation
import Testing

@testable import TadayoCore

/// The last share run's timings (`docs/plans/ios-b2-spike-share.md` section 0.9): milliseconds
/// since the extension started, step names and numbers only (T52); and, for spike S2
/// (`docs/plans/ios-b2-spike-photo.md` section 2), the extension's memory and what the conversion
/// took in and gave out, numbers and type names only.
@Suite struct ShareTimingsTests {
    /// 2027-01-15T08:00:00Z.
    static let start = Date(timeIntervalSince1970: 1_800_000_000)

    static func timings() -> ShareTimings {
        var timings = ShareTimings(startedAt: start, start: .launch)
        timings.mark(.viewDidLoad, at: start.addingTimeInterval(0.1204))
        timings.mark(.cacheRead, at: start.addingTimeInterval(0.1309))
        timings.mark(.viewDidAppear, at: start.addingTimeInterval(0.2))
        timings.mark(.firstFrame, at: start.addingTimeInterval(0.3121))
        timings.mark(.added, at: start.addingTimeInterval(9.8765), by: .app)
        return timings
    }

    @Test func eachMarkIsMillisecondsSinceTheStartInTheOrderMade() {
        let timings = Self.timings()
        #expect(
            timings.entries.map(\.mark) == [
                .viewDidLoad, .cacheRead, .viewDidAppear, .firstFrame, .added,
            ])
        #expect(timings.entries.map(\.milliseconds) == [120, 130, 200, 312, 9876])
        #expect(timings.milliseconds(.firstFrame) == 312)
        #expect(timings.milliseconds(.kept) == nil)
        var early = ShareTimings(startedAt: Self.start, start: .viewDidLoad)
        early.mark(.viewDidLoad, at: Self.start.addingTimeInterval(-1))
        #expect(early.milliseconds(.viewDidLoad) == 0)
    }

    @Test func theLogHoldsStepNamesAndNumbersOnly() {
        #expect(
            Self.timings().log
                == """
                S1 share run, v1, from launch
                started 2027-01-15T08:00:00Z
                view_did_load 120 ms
                cache_read 130 ms
                view_did_appear 200 ms
                first_frame 312 ms
                added 9876 ms (app)
                """)
    }

    @Test func aRunStartedAtViewDidLoadSaysSo() {
        var timings = ShareTimings(startedAt: Self.start, start: .viewDidLoad)
        timings.mark(.viewDidLoad, at: Self.start)
        #expect(
            timings.log
                == "S1 share run, v1, from view_did_load\nstarted 2027-01-15T08:00:00Z\n"
                + "view_did_load 0 ms")
    }

    @Test func theFileKeepsTheLastRunAndReadsAnotherVersionAsNone() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            "share-timings-\(UUID().uuidString)", isDirectory: true)
        let file = ShareTimingsFile(folder: folder)
        #expect(file.read() == nil)
        try file.write(Self.timings())
        #expect(file.read() == Self.timings())
        var object = try #require(
            try JSONSerialization.jsonObject(with: Data(contentsOf: file.url)) as? [String: Any])
        #expect(Set(object.keys) == ["version", "started_at", "start", "entries"])
        object["version"] = ShareTimings.currentVersion + 1
        try JSONSerialization.data(withJSONObject: object).write(to: file.url)
        #expect(file.read() == nil)
        file.remove()
        #expect(!FileManager.default.fileExists(atPath: file.url.path))
    }

    static let mebibyte = 1_048_576

    /// A run with S2's records: the memory at Add and after converting, with the conversion's own
    /// peak, and a 48-megapixel HEIC taken on its side converted to a JPEG 4096 high.
    static func photoRun(left: [String] = []) -> ShareTimings {
        var timings = ShareTimings(startedAt: start, start: .launch)
        timings.mark(.add, at: start.addingTimeInterval(4.5))
        timings.record(
            ShareTimings.Memory(
                mark: .add, inUse: 21 * mebibyte + mebibyte / 2, peak: 23 * mebibyte,
                available: 98 * mebibyte + mebibyte / 2))
        timings.record(ShareTimings.Original(width: 8064, height: 6048, type: "public.heic"))
        timings.mark(.converted, at: start.addingTimeInterval(5.25))
        timings.record(
            ShareTimings.Memory(
                mark: .converted, inUse: 40 * mebibyte, peak: 77 * mebibyte + mebibyte / 3,
                sampledPeak: 61 * mebibyte, available: 80 * mebibyte))
        timings.record(
            ShareTimings.Conversion(
                width: 3072, height: 4096, contentType: "image/jpeg", bytes: 2_411_724, left: left))
        return timings
    }

    @Test func s2sRecordsComeAfterTheMarksInMiBAndMegapixels() {
        #expect(
            Self.photoRun().log
                == """
                S1 share run, v1, from launch
                started 2027-01-15T08:00:00Z
                add 4500 ms
                converted 5250 ms
                memory at add: 21.5 MiB in use, 23.0 MiB at most so far, 98.5 MiB more allowed
                memory at converted: 40.0 MiB in use, 77.3 MiB at most so far, 61.0 MiB at most \
                while converting, 80.0 MiB more allowed
                shared: 8064 × 6048 public.heic, 48.8 megapixels
                converted to 3072 × 4096 image/jpeg, 2.3 MiB; personal metadata left: none
                """)
    }

    @Test func whatIsLeftIsNamedAndAMissingAllowanceSaysSo() {
        var timings = Self.photoRun(left: ["{GPS}", "{TIFF}.Model"])
        timings.record(
            ShareTimings.Memory(
                mark: .converted, inUse: Self.mebibyte, peak: Self.mebibyte, available: 0))
        let lines = timings.log.split(separator: "\n").map(String.init)
        #expect(lines.last?.hasSuffix("; personal metadata left: {GPS}, {TIFF}.Model") == true)
        #expect(
            lines.contains(
                "memory at converted: 1.0 MiB in use, 1.0 MiB at most so far, no allowance given"))
    }

    /// A conversion the system ended leaves the reading at Add and the photo shared, and no
    /// `converted`.
    @Test func aConversionThatNeverEndedLeavesWhatWasSharedAndTheReadingAtAdd() {
        var timings = ShareTimings(startedAt: Self.start, start: .launch)
        timings.mark(.add, at: Self.start.addingTimeInterval(4.5))
        timings.record(
            ShareTimings.Memory(
                mark: .add, inUse: 20 * Self.mebibyte, peak: 20 * Self.mebibyte,
                available: 100 * Self.mebibyte))
        timings.record(ShareTimings.Original(width: 8064, height: 6048, type: "public.heic"))
        #expect(
            timings.log
                == """
                S1 share run, v1, from launch
                started 2027-01-15T08:00:00Z
                add 4500 ms
                memory at add: 20.0 MiB in use, 20.0 MiB at most so far, 100.0 MiB more allowed
                shared: 8064 × 6048 public.heic, 48.8 megapixels
                """)
    }

    /// A photo that couldn't be converted is marked, with the memory read then, so the log tells
    /// it from a conversion the system ended.
    @Test func aConversionThatFailedSaysSo() {
        var timings = ShareTimings(startedAt: Self.start, start: .launch)
        timings.mark(.add, at: Self.start.addingTimeInterval(4.5))
        timings.mark(.conversionFailed, at: Self.start.addingTimeInterval(4.75))
        timings.record(
            ShareTimings.Memory(
                mark: .conversionFailed, inUse: 30 * Self.mebibyte, peak: 90 * Self.mebibyte,
                sampledPeak: 88 * Self.mebibyte, available: 10 * Self.mebibyte))
        #expect(
            timings.log
                == """
                S1 share run, v1, from launch
                started 2027-01-15T08:00:00Z
                add 4500 ms
                conversion_failed 4750 ms
                memory at conversion_failed: 30.0 MiB in use, 90.0 MiB at most so far, 88.0 MiB \
                at most while converting, 10.0 MiB more allowed
                """)
    }

    @Test func s1sFileStillReadsAndS2sKeepsItsRecords() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            "share-timings-\(UUID().uuidString)", isDirectory: true)
        let file = ShareTimingsFile(folder: folder)
        defer { file.remove() }
        try file.write(Self.timings())
        let s1 = try #require(file.read())
        #expect(s1.memory == nil && s1.original == nil && s1.conversion == nil)
        try file.write(Self.photoRun())
        #expect(file.read() == Self.photoRun())
        let object = try #require(
            try JSONSerialization.jsonObject(with: Data(contentsOf: file.url)) as? [String: Any])
        #expect(
            Set(object.keys) == [
                "version", "started_at", "start", "entries", "memory", "original", "conversion",
            ])
        let readings = try #require(object["memory"] as? [[String: Any]])
        #expect(Set(readings[0].keys) == ["mark", "in_use", "peak", "available"])
        #expect(
            Set(readings[1].keys) == ["mark", "in_use", "peak", "sampled_peak", "available"])
    }
}
