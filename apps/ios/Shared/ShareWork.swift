import Foundation
import TadayoCore

/// One process's share adds (`docs/plans/ios-b2-spike-share.md` sections 0.7 and 0.8): runs an add
/// as far as it goes now (`ShareRunner`), puts its photo through this process's background session,
/// and runs it on once the `PUT` ends. The extension makes one at Add, and the app one to finish
/// what the extension left. An add ends as Added only on `createDrop`'s 201 (T20); an added add's
/// file and photo are removed, and a kept one stays for the Lab until it's removed there.
@MainActor final class ShareWork {
    /// The most `PUT`s that end without a 2xx before an add waits for the next run: a signed URL
    /// that storage keeps refusing can't spin.
    static let failedPutLimit = 3

    let service: any DropService
    let queue: ShareQueue
    let clock: ShareClock
    /// This process's own background session, made when the first `PUT` needs it.
    let uploads: @MainActor () -> ShareUploads
    /// Each change to an add this process saves.
    var changed: @MainActor (ShareAddItem) -> Void = { _ in }
    private var running: Set<String> = []
    private var failedPuts: [String: Int] = [:]

    init(
        service: any DropService, queue: ShareQueue, clock: ShareClock,
        uploads: @escaping @MainActor () -> ShareUploads
    ) {
        self.service = service
        self.queue = queue
        self.clock = clock
        self.uploads = uploads
    }

    /// Runs `item` until it needs a `PUT`, ends, or must wait for the next run, and gives back
    /// where it stopped. An add already running here isn't run twice at once.
    @discardableResult func run(_ item: ShareAddItem) async -> ShareAddItem {
        guard !running.contains(item.id) else { return item }
        running.insert(item.id)
        defer { running.remove(item.id) }
        let runner = ShareRunner(
            adder: ShareAdder(service: service),
            save: { [queue] item in try? queue.save(item) },
            put: { [weak self] signed, item in self?.put(signed, item) },
            changed: { [weak self] item in self?.reached(item) })
        let stopped = await runner.run(item)
        if stopped.isAdded { queue.remove(stopped) }
        return stopped
    }

    /// A `PUT` this process's session, or the extension's, made for the add `itemID` has ended:
    /// the add goes on to complete the upload, which says whether the bytes are in storage.
    func putEnded(_ itemID: String, succeeded: Bool) async {
        clock.mark(succeeded ? .putFinished : .putFailed)
        guard let item = queue.item(id: itemID), item.isPending else { return }
        if !succeeded {
            let failed = failedPuts[itemID, default: 0] + 1
            failedPuts[itemID] = failed
            guard failed < Self.failedPutLimit else { return }
        }
        let next = item.putFinished()
        if next != item {
            try? queue.save(next)
            changed(next)
        }
        await run(next)
    }

    private func put(_ signed: SignedUpload, _ item: ShareAddItem) {
        clock.mark(.putStarted)
        uploads().put(signed, from: queue.photoURL(item.photo), for: item.id)
    }

    private func reached(_ item: ShareAddItem) {
        if let mark = ShareTimings.Mark.reached(item.stage) { clock.mark(mark) }
        changed(item)
    }
}
