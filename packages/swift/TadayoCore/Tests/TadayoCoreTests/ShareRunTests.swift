import Foundation
import Testing

@testable import TadayoCore

/// One add run as far as it goes now, as the extension and the app run it
/// (`docs/plans/ios-b2-spike-share.md` sections 0.7 and 0.8), and the workbench's status line.
@MainActor @Suite struct ShareRunTests {
    final class Record {
        var saved: [ShareStage] = []
        /// Each save fails from this many saves on, as when the add was removed meanwhile.
        var savesLeft = Int.max
        var puts: [SignedUpload] = []
        var slept: [Duration] = []
    }

    func runner(_ service: FakeDrops, _ record: Record, retryLimit: Int = 3, stepLimit: Int = 60)
        -> ShareRunner
    {
        ShareRunner(
            adder: ShareAdder(service: service),
            save: {
                guard record.savesLeft > 0 else { return false }
                record.savesLeft -= 1
                record.saved.append($0.stage)
                return true
            },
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

    @Test func aRunStopsBeforeAnotherCallOnceItsAddCantBeSaved() async {
        // Log out removed the add while its reservation was being made: the answer can't be
        // saved, so the run makes no other call (T11).
        let record = Record()
        record.savesLeft = 0
        let service = FakeDrops()
        let item = ShareAddTests.item()
        let left = await runner(service, record).run(item)
        #expect(left == item)
        #expect(await service.calls == ["reserve occ_fri"])
        #expect(record.puts.isEmpty)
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
        // An upload signed again after its bytes didn't land reserves nothing.
        #expect(ShareTimings.Mark.reached(.upload, from: .reserve) == .reserved)
        #expect(ShareTimings.Mark.reached(.upload, from: .complete) == nil)
        #expect(ShareTimings.Mark.reached(.upload, from: .commit) == nil)
    }

    // MARK: The status line

    let labels = DateLabels(locale: Locale(identifier: "en_US"))

    func line(_ stage: ShareStage, running: Bool = true) -> String {
        var item = ShareAddTests.item()
        item.stage = stage
        return item.statusLine(labels: labels, running: running)
    }

    @Test func onlyTheCommitSaysAddedWithTheNameAndTheDay() {
        #expect(line(.added(dropID: "drp_1")) == "Added for Debby’s Friday")
        for stage in [ShareStage.reserve, .upload, .put, .complete, .prepare, .commit] {
            #expect(!line(stage).contains("Added"), "\(stage)")
            #expect(!line(stage, running: false).contains("Added"), "\(stage)")
        }
    }

    @Test func anAddInProgressNamesItsDayAndSaysWhetherItsGoingOn() {
        // Book p25, Pending: the intended day, and Not added yet.
        #expect(
            line(.put)
                == "Not added yet: adding to Debby’s Friday, December 4. It carries on if you "
                + "close this.")
        #expect(
            line(.reserve, running: false)
                == "Not added yet to Debby’s Friday, December 4: no answer from Tadayo. It tries "
                + "again when Tadayo next opens.")
    }

    @Test func aKeptPhotoSaysWhyWithTheExactDates() {
        // Book p25, Missed upload: not added to the exact date, the photo and caption safe, and
        // the same person's next date for the person to confirm (T4).
        #expect(
            line(.kept(.closed(next: ShareAddTests.next)))
                == "Not added to Debby’s Friday, December 4: that day has opened. The photo and "
                + "caption are kept; Debby’s next day is Friday, December 11.")
        #expect(
            line(.kept(.closed(next: nil)))
                == "Not added to Debby’s Friday, December 4: that day has opened. The photo and "
                + "caption are kept.")
        #expect(
            line(.kept(.quotaFull(next: ShareAddTests.next)))
                == "Not added to Debby’s Friday, December 4: it has no room for another photo "
                + "from you. The photo and caption are kept; Debby’s next day is Friday, "
                + "December 11.")
        #expect(
            line(.kept(.photoLimit(next: ShareAddTests.next)))
                == line(.kept(.quotaFull(next: ShareAddTests.next))))
        let kept: [ShareKept] = [
            .quotaFull(next: nil), .rejected, .held, .duplicate, .signedOut, .profileIncomplete,
            .membershipChanged, .notFound, .refused,
        ]
        for reason in kept {
            #expect(line(.kept(reason)).hasPrefix("Not added"), "\(reason)")
            // T41: never Sent.
            #expect(!line(.kept(reason)).contains("Sent"), "\(reason)")
        }
    }

    @Test func theAddButtonNamesThePersonAndTheExactDate() {
        let target = ShareAddTests.item().target
        #expect(target.addTitle(labels: labels) == "Add for Debby’s Friday, December 4")
        let british = DateLabels(locale: Locale(identifier: "en_GB"))
        #expect(target.addTitle(labels: british) == "Add for Debby’s Friday, 4 December")
    }

    @Test func aCaptionIsCutAt140CharactersAsAPersonCountsThem() {
        let long = String(repeating: "a", count: 139) + "👩‍👩‍👧‍👦" + "bc"
        #expect(long.count == 142)
        let cut = ShareCaption.cut(long)
        #expect(cut.count == 140)
        #expect(cut.hasSuffix("👩‍👩‍👧‍👦"))
        #expect(ShareCaption.cut("Your future living room.") == "Your future living room.")
    }
}
