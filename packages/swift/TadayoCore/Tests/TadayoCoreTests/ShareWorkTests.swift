import Foundation
import Testing

@testable import TadayoCore

/// One process's share adds (`docs/plans/ios-b2-spike-share.md` sections 0.7 and 0.8): only a
/// pending add the queue still holds, of the account signed in now, is run or moved on by its
/// `PUT`'s end (T11); a run stops once its add is removed; an added add leaves nothing behind;
/// a `PUT` storage keeps refusing can't spin.
@MainActor @Suite struct ShareWorkTests {
    final class Record {
        var puts: [(URL, String)] = []
        var marks: [ShareTimings.Mark] = []
        var signedIn: String? = "acc_ben"
    }

    func work(_ service: FakeDrops, _ queue: ShareQueue, _ record: Record) -> ShareWork {
        ShareWork(
            service: service, queue: queue, account: { record.signedIn },
            put: { _, file, itemID in record.puts.append((file, itemID)) },
            mark: { record.marks.append($0) }, sleep: { _ in })
    }

    func kept(_ queue: ShareQueue, account: String = "acc_ben") throws -> ShareAddItem {
        let item = ShareAddItem(
            accountID: account,
            target: ShareTarget(
                occurrenceID: "occ_fri", starName: "Debby",
                localDate: LocalDate(year: 2026, month: 12, day: 4)!),
            caption: "Your future living room.",
            photo: SharePhoto(
                fileName: "photo-\(UUID().uuidString).jpg", contentType: "image/jpeg",
                byteSize: 2_400_000),
            startedAt: Date(timeIntervalSince1970: 1_800_000_000))
        try queue.add(item)
        try Data("jpeg".utf8).write(to: queue.photoURL(item.photo))
        return item
    }

    @Test func anAddRunsToItsPutThenFromThePutsEndToAddedAndLeavesNothing() async throws {
        let queue = ShareQueue(folder: ShareQueueTests.folder())
        let record = Record()
        let work = work(FakeDrops(), queue, record)
        let item = try kept(queue)
        let atPut = await work.run(item)
        #expect(atPut.stage == .put)
        #expect(record.puts.map(\.1) == [item.id])
        #expect(record.puts.first?.0 == queue.photoURL(item.photo))
        #expect(queue.item(id: item.id)?.stage == .put)
        #expect(work.isPutting(item.id))
        let done = await work.putEnded(item.id, succeeded: true)
        #expect(done?.isAdded == true)
        #expect(!work.isPutting(item.id))
        #expect(queue.item(id: item.id) == nil)
        #expect(!FileManager.default.fileExists(atPath: queue.photoURL(item.photo).path))
        #expect(record.marks.contains(.putFinished))
        #expect(record.marks.last == .added)
    }

    @Test func anotherAccountsAddIsNeverRunOrMovedOn() async throws {
        let queue = ShareQueue(folder: ShareQueueTests.folder())
        let record = Record()
        let service = FakeDrops()
        let work = work(service, queue, record)
        let debbys = try kept(queue, account: "acc_debby")
        #expect(await work.run(debbys) == debbys)
        // Nobody signed in: nothing either.
        record.signedIn = nil
        let bens = try kept(queue)
        #expect(await work.run(bens) == bens)
        #expect(await work.putEnded(bens.id, succeeded: true) == nil)
        #expect(await service.calls.isEmpty)
        #expect(queue.item(id: debbys.id) == debbys)
        #expect(queue.item(id: bens.id) == bens)
    }

    @Test func anAddRemovedBeforeOrDuringItsRunMakesNoOtherCall() async throws {
        let queue = ShareQueue(folder: ShareQueueTests.folder())
        let record = Record()
        let service = FakeDrops()
        let work = work(service, queue, record)
        // Removed before its run (a list read before Log out): no call at all.
        let gone = try kept(queue)
        queue.remove(gone)
        #expect(await work.run(gone) == gone)
        #expect(await service.calls.isEmpty)
        // Log out removes the queue while the reservation is being made: the answer isn't
        // written back, and no other call follows (T11).
        let item = try kept(queue)
        await service.setDuring { name in
            if name == "reserve" { queue.removeAll() }
        }
        let left = await work.run(item)
        #expect(left.stage == .reserve)
        #expect(await service.calls == ["reserve occ_fri"])
        #expect(!FileManager.default.fileExists(atPath: queue.folder.path))
        #expect(record.puts.isEmpty)
    }

    @Test func aPutThatKeepsFailingWaitsForTheNextRun() async throws {
        let queue = ShareQueue(folder: ShareQueueTests.folder())
        let record = Record()
        let service = FakeDrops(missingAlways: true)
        let work = work(service, queue, record)
        let item = try kept(queue)
        await work.run(item)
        #expect(record.puts.count == 1)
        // Each failed PUT completes the upload, which says the bytes aren't in, and puts again,
        // until the limit.
        for _ in 1..<ShareWork.failedPutLimit {
            await work.putEnded(item.id, succeeded: false)
        }
        #expect(record.puts.count == ShareWork.failedPutLimit)
        #expect(work.isPutting(item.id))
        let waiting = await work.putEnded(item.id, succeeded: false)
        #expect(record.puts.count == ShareWork.failedPutLimit)
        // It comes back pending with no PUT going on, so the extension says it waits.
        #expect(waiting?.isPending == true)
        #expect(!work.isPutting(item.id))
        #expect(queue.item(id: item.id)?.isPending == true)
        #expect(record.marks.filter { $0 == .putFailed }.count == ShareWork.failedPutLimit)
        // The upload was signed again after each failed PUT, but reserved once.
        #expect(record.marks.filter { $0 == .reserved }.count == 1)
    }

    @Test func anAddWhosePhotoIsBeingPutIsntRunAgain() async throws {
        let queue = ShareQueue(folder: ShareQueueTests.folder())
        let record = Record()
        let service = FakeDrops()
        let work = work(service, queue, record)
        let item = try kept(queue)
        let atPut = await work.run(item)
        let calls = await service.calls
        // The app comes back to the front while its PUT goes on: no second signing, no second
        // upload of the same photo.
        #expect(await work.run(atPut) == atPut)
        #expect(await service.calls == calls)
        #expect(record.puts.count == 1)
        // Once the PUT has ended, the add goes on.
        #expect(await work.putEnded(item.id, succeeded: true)?.isAdded == true)
    }

    @Test func anAddAlreadyRunningIsntRunTwiceAtOnce() async throws {
        let queue = ShareQueue(folder: ShareQueueTests.folder())
        let record = Record()
        let service = FakeDrops()
        let work = work(service, queue, record)
        let item = try kept(queue)
        let gate = ShareWorkGate()
        await service.setDuring { name in
            if name == "reserve" { await gate.wait() }
        }
        async let first = work.run(item)
        await gate.reached()
        // The second run returns at once, untouched, while the first is still in its call.
        #expect(await work.run(item) == item)
        await service.setDuring { _ in }
        await gate.open()
        #expect(await first.stage == .put)
        #expect(await service.calls.filter { $0.hasPrefix("reserve") }.count == 1)
    }
}

/// Holds a call until the test opens it, and tells the test when the call has arrived.
actor ShareWorkGate {
    private var arrived = false
    private var arrivals: [CheckedContinuation<Void, Never>] = []
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private var isOpen = false

    func wait() async {
        arrived = true
        for arrival in arrivals { arrival.resume() }
        arrivals = []
        guard !isOpen else { return }
        await withCheckedContinuation { waiting.append($0) }
    }

    func reached() async {
        guard !arrived else { return }
        await withCheckedContinuation { arrivals.append($0) }
    }

    func open() {
        isOpen = true
        for continuation in waiting { continuation.resume() }
        waiting = []
    }
}
