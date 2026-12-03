import Foundation
import Testing

@testable import TadayoCore

/// One add run as far as it goes now, as the extension and the app run it
/// (`docs/plans/ios-b2-spike-share.md` sections 0.7 and 0.8), and the workbench's status line.
@MainActor @Suite struct ShareRunTests {
    final class Record {
        var saved: [ShareStage] = []
        var puts: [SignedUpload] = []
        var slept: [Duration] = []
    }

    func runner(_ service: FakeDrops, _ record: Record, retryLimit: Int = 3, stepLimit: Int = 60)
        -> ShareRunner
    {
        ShareRunner(
            adder: ShareAdder(service: service), save: { record.saved.append($0.stage) },
            put: { signed, _ in record.puts.append(signed) },
            sleep: { record.slept.append($0) }, retryLimit: retryLimit, stepLimit: stepLimit)
    }

    @Test func itRunsToThePutThenFromItsEndToAddedSavingEachChange() async {
        let record = Record()
        let service = FakeDrops(uploadStates: [.preparing, .ready])
        let runner = runner(service, record)
        let atPut = await runner.run(ShareAddTests.item())
        #expect(atPut.stage == .put)
        #expect(record.puts == [ShareAddTests.signed])
        #expect(record.saved == [.upload, .put])
        let added = await runner.run(atPut.putFinished())
        #expect(added.stage == .added(dropID: "drp_1"))
        #expect(record.saved == [.upload, .put, .prepare, .commit, .added(dropID: "drp_1")])
        #expect(record.slept == [.seconds(1)])
        #expect(record.puts.count == 1)
    }

    @Test func noAnswerIsTriedAFewTimesThenLeftPendingWithItsKeys() async {
        let record = Record()
        let service = FakeDrops(down: true)
        let item = ShareAddTests.item()
        let left = await runner(service, record).run(item)
        #expect(left == item)
        #expect(left.isPending)
        #expect(await service.keys["reserve"] == Array(repeating: item.reserveKey, count: 3))
        #expect(record.slept == [.seconds(2), .seconds(4)])
        #expect(record.saved.isEmpty)
    }

    @Test func aRunNeverSpins() async {
        let record = Record()
        let preparing = [UploadState](repeating: .preparing, count: 100)
        let service = FakeDrops(uploadStates: preparing)
        let runner = runner(service, record, stepLimit: 10)
        let atPut = await runner.run(ShareAddTests.item())
        let left = await runner.run(atPut.putFinished())
        #expect(left.stage == .prepare)
        #expect(record.slept.count == 10)
    }

    @Test func eachStageReachedHasItsMark() {
        #expect(ShareTimings.Mark.reached(.upload) == .reserved)
        #expect(ShareTimings.Mark.reached(.put) == .uploadCreated)
        #expect(ShareTimings.Mark.reached(.prepare) == .uploadCompleted)
        #expect(ShareTimings.Mark.reached(.commit) == .ready)
        #expect(ShareTimings.Mark.reached(.added(dropID: "drp_1")) == .added)
        #expect(ShareTimings.Mark.reached(.kept(.held)) == .kept)
        #expect(ShareTimings.Mark.reached(.reserve) == nil)
        #expect(ShareTimings.Mark.reached(.complete) == nil)
    }

    // MARK: The status line

    func line(_ stage: ShareStage) -> String {
        var item = ShareAddTests.item()
        item.stage = stage
        return item.statusLine(labels: DateLabels(locale: Locale(identifier: "en_US")))
    }

    @Test func onlyTheCommitSaysAddedWithTheNameAndTheDay() {
        #expect(line(.added(dropID: "drp_1")) == "Added for Debby’s Friday")
        for stage in [ShareStage.reserve, .upload, .put, .complete, .prepare, .commit] {
            #expect(!line(stage).contains("Added"), "\(stage)")
            #expect(line(stage).hasPrefix("Not added yet"), "\(stage)")
        }
    }

    @Test func aKeptPhotoSaysWhyWithTheExactNextDate() {
        #expect(
            line(.kept(.closed(next: ShareAddTests.next)))
                == "Not added: Debby’s Friday has closed. The photo is kept; "
                + "Debby’s next day is Friday, December 11.")
        #expect(
            line(.kept(.closed(next: nil)))
                == "Not added: Debby’s Friday has closed. The photo is kept.")
        #expect(line(.kept(.quotaFull)) == line(.kept(.photoLimit)))
        let kept: [ShareKept] = [
            .quotaFull, .rejected, .held, .duplicate, .signedOut, .profileIncomplete,
            .membershipChanged, .notFound, .refused,
        ]
        for reason in kept {
            #expect(line(.kept(reason)).hasPrefix("Not added: "), "\(reason)")
            // T41: never Sent.
            #expect(!line(.kept(reason)).contains("Sent"), "\(reason)")
        }
    }
}
