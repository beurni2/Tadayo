import Foundation
import Testing

@testable import TadayoCore

/// The adds kept for the app to finish (`docs/plans/ios-b2-spike-share.md` sections 0.8 and 3):
/// one file each, read only for their own account, written whole, removed with their photo.
@Suite struct ShareQueueTests {
    static func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(
            "share-queue-\(UUID().uuidString)", isDirectory: true)
    }

    static func item(_ account: String = "acc_ben", at seconds: TimeInterval = 0) -> ShareAddItem {
        ShareAddItem(
            accountID: account,
            target: ShareTarget(
                occurrenceID: "occ_fri", starName: "Debby",
                localDate: LocalDate(year: 2026, month: 12, day: 4)!),
            caption: nil,
            photo: SharePhoto(
                fileName: "photo-\(UUID().uuidString).jpg", contentType: "image/jpeg",
                byteSize: 10),
            startedAt: Date(timeIntervalSince1970: 1_800_000_000 + seconds))
    }

    @Test func savedAddsReadBackOldestFirstForTheirAccountOnly() throws {
        let queue = ShareQueue(folder: Self.folder())
        let later = Self.item(at: 60)
        let earlier = Self.item(at: 0)
        let other = Self.item("acc_debby")
        for item in [later, earlier, other] { try queue.add(item) }
        #expect(queue.items(accountID: "acc_ben") == [earlier, later])
        #expect(queue.items(accountID: "acc_debby") == [other])
        #expect(queue.items(accountID: "acc_nina").isEmpty)
    }

    @Test func onlyAPendingAddOfAnyAccountCountsAsWorkToDo() throws {
        let queue = ShareQueue(folder: Self.folder())
        #expect(!queue.holdsPendingAdd())
        var kept = Self.item()
        kept.stage = .kept(.refused)
        try queue.add(kept)
        #expect(!queue.holdsPendingAdd())
        try queue.add(Self.item("acc_debby"))
        #expect(queue.holdsPendingAdd())
    }

    @Test func anUpdateReplacesTheEarlierCopy() async throws {
        let queue = ShareQueue(folder: Self.folder())
        let item = Self.item()
        try queue.add(item)
        let (moved, _) = await ShareAdder(service: FakeDrops()).advance(item)
        #expect(queue.update(moved))
        #expect(queue.items(accountID: "acc_ben") == [moved])
        #expect(moved.stage == .upload)
    }

    @Test func anAddRemovedMeanwhileIsNeverWrittenBack() async throws {
        // Log out removed the queue while a run was making a call: its next update writes
        // nothing, makes no folder, and says so, so the run stops (T11).
        let queue = ShareQueue(folder: Self.folder())
        let item = Self.item()
        try queue.add(item)
        let (moved, _) = await ShareAdder(service: FakeDrops()).advance(item)
        queue.removeAll()
        #expect(!queue.update(moved))
        #expect(!FileManager.default.fileExists(atPath: queue.folder.path))
        // Remove of the one add does the same.
        let other = Self.item(at: 1)
        try queue.add(other)
        queue.remove(other)
        #expect(!queue.update(other))
        #expect(queue.items(accountID: "acc_ben").isEmpty)
    }

    @Test func removeTakesTheAddAndItsPhoto() throws {
        let queue = ShareQueue(folder: Self.folder())
        let item = Self.item()
        let kept = Self.item(at: 1)
        try queue.add(item)
        try queue.add(kept)
        try Data("jpeg".utf8).write(to: queue.photoURL(item.photo))
        queue.remove(item)
        #expect(queue.items(accountID: "acc_ben") == [kept])
        #expect(!FileManager.default.fileExists(atPath: queue.photoURL(item.photo).path))
    }

    @Test func removeAllLeavesNothingForAnyone() throws {
        let queue = ShareQueue(folder: Self.folder())
        try queue.add(Self.item())
        try queue.add(Self.item("acc_debby"))
        queue.removeAll()
        #expect(queue.items(accountID: "acc_ben").isEmpty)
        #expect(queue.items(accountID: "acc_debby").isEmpty)
        #expect(!FileManager.default.fileExists(atPath: queue.folder.path))
    }

    @Test func anAddReadsBackByItsIDAndNothingElseDoes() throws {
        let queue = ShareQueue(folder: Self.folder())
        let item = Self.item()
        try queue.add(item)
        #expect(queue.item(id: item.id) == item)
        #expect(queue.item(id: Self.item().id) == nil)
        for name in ["", "../\(item.id)", ".\(item.id)", "Queue/\(item.id)"] {
            #expect(queue.item(id: name) == nil)
        }
    }

    @Test func aFileThisBuildCantReadIsLeftOut() throws {
        let queue = ShareQueue(folder: Self.folder())
        let item = Self.item()
        try queue.add(item)
        try Data("not json".utf8).write(
            to: queue.folder.appendingPathComponent("broken" + ShareQueue.suffix))
        #expect(queue.items(accountID: "acc_ben") == [item])
    }
}
