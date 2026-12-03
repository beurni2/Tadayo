import Foundation

/// One process's share adds (`docs/plans/ios-b2-spike-share.md` sections 0.7 and 0.8): runs an add
/// as far as it goes now (`ShareRunner`), hands its photo to this process's background session
/// (`put`), and runs it on once that `PUT` ends. The extension makes one at Add, and the app one
/// to finish what the extension left. It runs only an add the queue still holds, still pending,
/// for the account signed in now (`account`), so nothing of one account is ever acted on under
/// another, and a run stops as soon as its add is gone (T11). An add ends as Added only on
/// `createDrop`'s 201 (T20); an added add's file and photo are removed, and a kept one stays for
/// the Lab until it's removed there.
@MainActor public final class ShareWork {
    /// The most `PUT`s that end without a 2xx before an add waits for the next run: a signed URL
    /// that storage keeps refusing can't spin.
    public static let failedPutLimit = 3

    let service: any DropService
    let queue: ShareQueue
    /// The account signed in now, as `/v1/me` answered, or nil when there is none.
    let account: @MainActor () async -> String?
    /// Puts the photo's file where the signed URL says, for the add whose id is given.
    let put: @MainActor (SignedUpload, URL, String) -> Void
    let mark: @MainActor (ShareTimings.Mark) -> Void
    let sleep: @MainActor (Duration) async -> Void
    /// Each change to an add this process saves.
    public var changed: @MainActor (ShareAddItem) -> Void = { _ in }
    private var running: Set<String> = []
    private var putting: Set<String> = []
    private var failedPuts: [String: Int] = [:]
    /// Each add's stage as this process last saw it, so a timing mark names a move, not a stage
    /// seen again.
    private var stages: [String: ShareStage] = [:]

    public init(
        service: any DropService, queue: ShareQueue,
        account: @escaping @MainActor () async -> String?,
        put: @escaping @MainActor (SignedUpload, URL, String) -> Void,
        mark: @escaping @MainActor (ShareTimings.Mark) -> Void = { _ in },
        sleep: @escaping @MainActor (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    ) {
        self.service = service
        self.queue = queue
        self.account = account
        self.put = put
        self.mark = mark
        self.sleep = sleep
    }

    /// Runs the add `item` names, as the queue holds it now, until it needs a `PUT`, ends, or
    /// must wait for the next run, and gives back where it stopped. An add already running here,
    /// or whose photo this process is putting, isn't run again, so no second `PUT` of the same
    /// photo starts while the first goes on; one the queue no longer holds, that has ended, or of
    /// another account isn't run at all. Each comes back as it was given.
    @discardableResult public func run(_ item: ShareAddItem) async -> ShareAddItem {
        guard !running.contains(item.id), !putting.contains(item.id) else { return item }
        running.insert(item.id)
        defer { running.remove(item.id) }
        let signedIn = await account()
        guard let kept = queue.item(id: item.id), kept.isPending, kept.accountID == signedIn
        else { return item }
        stages[kept.id] = kept.stage
        let runner = ShareRunner(
            adder: ShareAdder(service: service),
            save: { [queue] item in queue.update(item) },
            put: { [weak self] signed, item in self?.handOver(signed, item) },
            sleep: sleep,
            changed: { [weak self] item in self?.reached(item) })
        let stopped = await runner.run(kept)
        if stopped.isAdded { queue.remove(stopped) }
        return stopped
    }

    /// Whether this process handed the add `itemID`'s photo to its session and the `PUT` hasn't
    /// ended: the add then goes on by itself, and otherwise a pending add waits for the next run.
    public func isPutting(_ itemID: String) -> Bool {
        putting.contains(itemID)
    }

    /// A `PUT` this process's session, or the extension's, made for the add `itemID` has ended:
    /// the add goes on to complete the upload, which says whether the bytes are in storage, and
    /// comes back where it stopped. Only for a pending add of the account signed in now: any
    /// other comes back nil.
    @discardableResult public func putEnded(_ itemID: String, succeeded: Bool) async
        -> ShareAddItem?
    {
        putting.remove(itemID)
        mark(succeeded ? .putFinished : .putFailed)
        let signedIn = await account()
        guard let item = queue.item(id: itemID), item.isPending, item.accountID == signedIn
        else { return nil }
        if !succeeded {
            let failed = failedPuts[itemID, default: 0] + 1
            failedPuts[itemID] = failed
            guard failed < Self.failedPutLimit else { return item }
        }
        let next = item.putFinished()
        if next != item {
            guard queue.update(next) else { return nil }
            changed(next)
        }
        return await run(next)
    }

    private func handOver(_ signed: SignedUpload, _ item: ShareAddItem) {
        mark(.putStarted)
        putting.insert(item.id)
        put(signed, queue.photoURL(item.photo), item.id)
    }

    private func reached(_ item: ShareAddItem) {
        let from = stages[item.id]
        stages[item.id] = item.stage
        if let mark = ShareTimings.Mark.reached(item.stage, from: from) { self.mark(mark) }
        changed(item)
    }
}
