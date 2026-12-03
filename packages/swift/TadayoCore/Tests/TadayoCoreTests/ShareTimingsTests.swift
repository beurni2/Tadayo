import Foundation
import Testing

@testable import TadayoCore

/// The last share run's timings (`docs/plans/ios-b2-spike-share.md` section 0.9): milliseconds
/// since the extension started, step names and numbers only (T52).
@Suite struct ShareTimingsTests {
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
        #expect(timings.log == "S1 share run, v1, from view_did_load\nview_did_load 0 ms")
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
}
