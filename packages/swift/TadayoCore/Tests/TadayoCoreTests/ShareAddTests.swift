import Foundation
import Testing

@testable import TadayoCore

/// One add from the share extension, step by step (`docs/plans/ios-b2-spike-share.md` sections
/// 0.7, 0.8 and 3): one key per command, made at Add and kept for every retry (T19); only
/// `createDrop`'s answer is Added (T20); a closed day keeps the photo with the next date and is
/// never committed to (T3, T4).
@Suite struct ShareAddTests {
    static let signed = SignedUpload(
        url: URL(string: "https://storage.example/object/upload/sign/uploads/x?token=t")!,
        method: "PUT", headers: ["content-type": "image/jpeg", "x-upsert": "false"],
        expiresAt: Date(timeIntervalSince1970: 1_800_007_200))
    static let next = ShareRosterDay(
        occurrenceID: "occ_next", localDate: LocalDate(year: 2026, month: 12, day: 11)!)

    static func item() -> ShareAddItem {
        ShareAddItem(
            accountID: "acc_ben",
            target: ShareTarget(
                occurrenceID: "occ_fri", starName: "Debby",
                localDate: LocalDate(year: 2026, month: 12, day: 4)!),
            caption: "Your future living room.",
            photo: SharePhoto(
                fileName: "photo-1.jpg", contentType: "image/jpeg", byteSize: 2_400_000),
            startedAt: Date(timeIntervalSince1970: 1_800_000_000))
    }

    /// Runs `item` to its end, as the extension or the app would, with the PUT done at once.
    static func run(_ item: ShareAddItem, _ adder: ShareAdder, limit: Int = 20) async
        -> (ShareAddItem, [ShareStep])
    {
        var item = item
        var steps: [ShareStep] = []
        for _ in 0..<limit {
            let (next, step) = await adder.advance(item)
            item = next
            steps.append(step)
            switch step {
            case .put: item = item.putFinished()
            case .next, .wait, .retry: continue
            case .done: return (item, steps)
            }
        }
        return (item, steps)
    }

    @Test func theStepsRunInOrderAndOnlyTheCommitSaysAdded() async {
        let service = FakeDrops(uploadStates: [.preparing, .ready])
        let adder = ShareAdder(service: service)
        var item = Self.item()
        #expect(!item.isAdded)
        var seen: [Bool] = []
        for _ in 0..<20 {
            let (next, step) = await adder.advance(item)
            item = next
            seen.append(item.isAdded)
            if case .put(let signed) = step {
                #expect(signed == Self.signed)
                item = item.putFinished()
            }
            if case .done = step { break }
        }
        #expect(item.stage == .added(dropID: "drp_1"))
        #expect(item.isAdded)
        #expect(seen.dropLast().allSatisfy { !$0 })
        #expect(
            await service.calls == [
                "reserve occ_fri", "createUpload res_1 image/jpeg 2400000", "complete upl_1",
                "upload upl_1", "createDrop occ_fri res_1 upl_1 Your future living room.",
            ])
    }

    @Test func eachAdvanceMakesOneCallSoEveryAnswerIsSaved() async {
        let service = FakeDrops(uploadStates: [.preparing, .ready])
        let adder = ShareAdder(service: service)
        var item = Self.item()
        var steps: [ShareStep] = []
        for _ in 0..<20 {
            let before = await service.calls.count
            let (next, step) = await adder.advance(item)
            #expect(await service.calls.count == before + 1, "\(step)")
            item = step.isPut ? next.putFinished() : next
            steps.append(step)
            if step == .done { break }
        }
        #expect(steps == [.next, .put(Self.signed), .wait(seconds: 1), .next, .done])
    }

    @Test func everyCommandKeepsTheKeyMadeAtAddOnEveryRetry() async {
        let service = FakeDrops(failFirst: ["reserve", "createUpload", "createDrop"])
        let item = Self.item()
        let (done, steps) = await Self.run(item, ShareAdder(service: service))
        #expect(done.isAdded)
        #expect(steps.filter { $0 == .retry }.count == 3)
        let keys = await service.keys
        #expect(keys["reserve"] == [item.reserveKey, item.reserveKey])
        #expect(keys["createUpload"] == [item.uploadKey, item.uploadKey])
        #expect(keys["createDrop"] == [item.dropKey, item.dropKey])
        #expect(Set([item.reserveKey, item.uploadKey, item.dropKey]).count == 3)
    }

    @Test func aClosedSheetLeavesAPendingItemTheAppFinishesWithTheSameKeys() async throws {
        let service = FakeDrops()
        let adder = ShareAdder(service: service)
        // The extension gets as far as the PUT, then the sheet closes.
        var item = Self.item()
        var step: ShareStep
        repeat { (item, step) = await adder.advance(item) } while !step.isPut
        let kept = try JSONDecoder().decode(
            ShareAddItem.self, from: try JSONEncoder().encode(item.putFinished()))
        #expect(!kept.isAdded)
        // The app picks it up: the same item, the same keys, and the commit.
        let (done, _) = await Self.run(kept, adder)
        #expect(done.isAdded)
        #expect(await service.keys["createDrop"] == [item.dropKey])
    }

    @Test func aDayThatOpenedKeepsThePhotoWithItsNextDateAndNeverCommits() async {
        for stage in ["reserve", "createDrop"] {
            let service = FakeDrops(closedAt: stage, next: Self.next)
            let (done, steps) = await Self.run(Self.item(), ShareAdder(service: service))
            #expect(done.stage == .kept(.closed(next: Self.next)))
            #expect(!done.isAdded)
            #expect(steps.last == .done)
            #expect(await !service.calls.contains { $0.hasPrefix("createDrop occ_next") })
        }
    }

    @Test func aFullAllowanceKeepsThePhoto() async {
        let quota = await Self.run(
            Self.item(), ShareAdder(service: FakeDrops(refuseReserve: .quotaFull)))
        #expect(quota.0.stage == .kept(.quotaFull))
        let photo = await Self.run(
            Self.item(), ShareAdder(service: FakeDrops(refuseReserve: .photoLimit)))
        #expect(photo.0.stage == .kept(.photoLimit))
    }

    @Test func preparationIsWaitedForAndARejectedOrHeldPhotoIsKept() async {
        let waited = await Self.run(
            Self.item(),
            ShareAdder(service: FakeDrops(uploadStates: [.preparing, .preparing, .ready])))
        #expect(waited.0.isAdded)
        #expect(waited.1.filter { $0 == .wait(seconds: 1) }.count == 2)
        let rejected = await Self.run(
            Self.item(), ShareAdder(service: FakeDrops(uploadStates: [.rejected])))
        #expect(rejected.0.stage == .kept(.rejected))
        let held = await Self.run(
            Self.item(), ShareAdder(service: FakeDrops(uploadStates: [.held])))
        #expect(held.0.stage == .kept(.held))
    }

    @Test func bytesTheServerDoesntHaveArePutAgain() async {
        let service = FakeDrops(missingOnFirstComplete: true)
        let (done, steps) = await Self.run(Self.item(), ShareAdder(service: service))
        #expect(done.isAdded)
        #expect(steps.filter(\.isPut).count == 2)
    }

    @Test func aSignedOutSessionKeepsThePhoto() async {
        let (done, _) = await Self.run(
            Self.item(), ShareAdder(service: FakeDrops(refuseReserve: .api(.signedOut))))
        #expect(done.stage == .kept(.signedOut))
        #expect(!done.isAdded)
    }

    @Test func anUploadNotReadyAtTheCommitIsWaitedForUnderTheSameKey() async {
        let service = FakeDrops(failOnce: ["createDrop": .mediaNotReady])
        let item = Self.item()
        let (done, steps) = await Self.run(item, ShareAdder(service: service))
        #expect(done.stage == .added(dropID: "drp_1"))
        #expect(steps.contains(.wait(seconds: 1)))
        #expect(await service.keys["createDrop"] == [item.dropKey, item.dropKey])
    }

    @Test func refusalsThatNeedThePersonKeepThePhoto() async {
        let cases: [(DropFailure, ShareKept)] = [
            (.duplicate, .duplicate), (.api(.notFound), .notFound),
            (.api(.membershipChanged), .membershipChanged),
            (.api(.profileIncomplete), .profileIncomplete), (.api(.refused), .refused),
        ]
        for (failure, kept) in cases {
            let service = FakeDrops(failOnce: ["createDrop": failure])
            let (done, steps) = await Self.run(Self.item(), ShareAdder(service: service))
            #expect(done.stage == .kept(kept))
            #expect(steps.last == .done)
            #expect(await service.calls.filter { $0.hasPrefix("createDrop") }.count == 1)
        }
    }

    @Test func anEndedAddMakesNoMoreCalls() async {
        let service = FakeDrops()
        let adder = ShareAdder(service: service)
        let (added, _) = await Self.run(Self.item(), adder)
        let before = await service.calls.count
        let (again, step) = await adder.advance(added)
        #expect(step == .done)
        #expect(again == added)
        #expect(await service.calls.count == before)
    }

    @Test func aPutFinishedBeforeAnyUploadChangesNothing() {
        let item = Self.item()
        #expect(item.putFinished() == item)
    }

    @Test func theCaptionNeverReachesAnythingPrinted() async throws {
        // T52: no caption in a description, a dump or a failed test's message.
        let (item, _) = await Self.run(Self.item(), ShareAdder(service: FakeDrops()))
        var dumped = ""
        dump(item, to: &dumped)
        for text in [String(describing: item), String(reflecting: item), dumped] {
            #expect(!text.contains("living room"))
        }
        // The kept file holds it, under snake_case keys.
        let object = try #require(
            try JSONSerialization.jsonObject(with: JSONEncoder().encode(item)) as? [String: Any])
        #expect(object["caption"] as? String == "Your future living room.")
        #expect(object["drop_key"] != nil)
    }
}

/// The drop calls, scripted.
actor FakeDrops: DropService {
    var calls: [String] = []
    var keys: [String: [IdempotencyKey]] = [:]
    var failFirst: Set<String>
    var failOnce: [String: DropFailure]
    var uploadStates: [UploadState]
    let closedAt: String?
    let next: ShareRosterDay?
    let refuseReserve: DropFailure?
    var missingOnFirstComplete: Bool
    /// Every call fails with no answer.
    var down: Bool

    init(
        uploadStates: [UploadState] = [.ready], failFirst: Set<String> = [],
        failOnce: [String: DropFailure] = [:], closedAt: String? = nil,
        next: ShareRosterDay? = nil, refuseReserve: DropFailure? = nil,
        missingOnFirstComplete: Bool = false, down: Bool = false
    ) {
        self.down = down
        self.uploadStates = uploadStates
        self.failFirst = failFirst
        self.failOnce = failOnce
        self.closedAt = closedAt
        self.next = next
        self.refuseReserve = refuseReserve
        self.missingOnFirstComplete = missingOnFirstComplete
    }

    private func call(_ name: String, _ line: String, key: IdempotencyKey?) throws(DropFailure) {
        calls.append(line)
        if let key { keys[name, default: []].append(key) }
        if down { throw .api(.network) }
        if failFirst.remove(name) != nil { throw .api(.network) }
        if let failure = failOnce.removeValue(forKey: name) { throw failure }
        if closedAt == name { throw .occurrenceClosed(next: next) }
    }

    func reservePhoto(in occurrenceID: String, key: IdempotencyKey) async throws(DropFailure)
        -> String
    {
        try call("reserve", "reserve \(occurrenceID)", key: key)
        if let refuseReserve { throw refuseReserve }
        return "res_1"
    }

    func createPhotoUpload(
        reservationID: String, contentType: String, byteSize: Int, key: IdempotencyKey
    ) async throws(DropFailure) -> PendingUpload {
        try call(
            "createUpload", "createUpload \(reservationID) \(contentType) \(byteSize)", key: key)
        return PendingUpload(id: "upl_1", signed: ShareAddTests.signed)
    }

    func completeUpload(_ uploadID: String) async throws(DropFailure) -> UploadState {
        try call("complete", "complete \(uploadID)", key: nil)
        if missingOnFirstComplete {
            missingOnFirstComplete = false
            throw .mediaNotReady
        }
        return uploadStates.count > 1 ? .preparing : uploadStates[0]
    }

    func upload(_ uploadID: String) async throws(DropFailure) -> UploadState {
        try call("upload", "upload \(uploadID)", key: nil)
        if uploadStates.count > 1 { uploadStates.removeFirst() }
        return uploadStates[0]
    }

    func createPhotoDrop(
        in occurrenceID: String, reservationID: String, uploadID: String, caption: String?,
        key: IdempotencyKey
    ) async throws(DropFailure) -> String {
        try call(
            "createDrop",
            "createDrop \(occurrenceID) \(reservationID) \(uploadID) \(caption ?? "")", key: key)
        return "drp_1"
    }
}
