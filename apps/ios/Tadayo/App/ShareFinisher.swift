import Foundation
import TadayoCore
import UIKit

/// Finishes the adds the share extension left (`docs/plans/ios-b2-spike-share.md` section 0.8):
/// when the system wakes the app because a background upload ended, it takes that session's events
/// and runs the add on with the same keys (T19); and each time the app opens or comes back, it runs
/// on every add the signed-in account left. Each run holds background time, so a commit isn't cut
/// short when the app was woken in the background. An add ends as Added only on `createDrop`'s 201
/// (T20). The adds are read only while the phone is unlocked (complete protection), so an upload
/// that ends while it's locked is committed at the next open.
@MainActor final class ShareFinisher {
    static let shared = ShareFinisher()

    private var accounts: Accounts?
    private var work: ShareWork?
    /// The account the last open's `/v1/me` answered for: the Lab lists its adds.
    private(set) var accountID: String?
    private var completions: [String: () -> Void] = [:]

    /// The live app's API; until then, nothing runs (hosted tests and UI tests never configure it).
    func configure(accounts: Accounts) {
        self.accounts = accounts
        guard let queue = ShareContainer.queue else { return }
        work = ShareWork(
            service: accounts, queue: queue,
            clock: ShareClock(file: ShareContainer.timings, source: .app),
            uploads: { ShareFinisher.shared.uploads(ShareContainer.appUploads) })
    }

    /// `application(_:handleEventsForBackgroundURLSession:completionHandler:)`: makes the session
    /// the events are for, whose delegate then hears each upload's end.
    func backgroundEvents(_ identifier: String, completion: @escaping () -> Void) {
        guard
            identifier == ShareContainer.extensionUploads
                || identifier == ShareContainer.appUploads
        else { return completion() }
        work?.clock.mark(.backgroundEnded)
        completions[identifier] = completion
        _ = uploads(identifier)
    }

    /// Runs on every add the signed-in account left, after `/v1/me` says which account that is.
    /// With no add kept, it makes no call.
    func finishAll() async {
        guard let accounts, let work, let queue = ShareContainer.queue, Self.holdsAdds(queue),
            let account = try? await accounts.me()
        else { return }
        accountID = account.id
        for item in queue.items(accountID: account.id) where item.isPending {
            await withBackgroundTime { await work.run(item) }
        }
    }

    /// The session named `identifier`, listening.
    private func uploads(_ identifier: String) -> ShareUploads {
        let uploads = ShareUploads.named(identifier)
        uploads.ended = { [weak self] itemID, succeeded in
            Task { await self?.putEnded(itemID, succeeded: succeeded) }
        }
        uploads.eventsFinished = { [weak self] in
            self?.completions.removeValue(forKey: identifier)?()
        }
        return uploads
    }

    private func putEnded(_ itemID: String, succeeded: Bool) async {
        guard let work else { return }
        await withBackgroundTime { await work.putEnded(itemID, succeeded: succeeded) }
    }

    private static func holdsAdds(_ queue: ShareQueue) -> Bool {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: queue.folder.path)) ?? []
        return names.contains { $0.hasSuffix(ShareQueue.suffix) }
    }

    /// Runs `body` with the system's background time, which ends when it does or runs out.
    private func withBackgroundTime(_ body: () async -> Void) async {
        let time = BackgroundTime()
        time.begin()
        await body()
        time.end()
    }
}

/// One stretch of background time, ended once.
@MainActor private final class BackgroundTime {
    private var identifier = UIBackgroundTaskIdentifier.invalid

    func begin() {
        identifier = UIApplication.shared.beginBackgroundTask(withName: "share-add") {
            [weak self] in
            MainActor.assumeIsolated { self?.end() }
        }
    }

    func end() {
        guard identifier != .invalid else { return }
        UIApplication.shared.endBackgroundTask(identifier)
        identifier = .invalid
    }
}

/// The app's delegate, for what SwiftUI's lifecycle doesn't hand over: a background upload
/// session's events (section 0.8).
final class TadayoAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication, handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        ShareFinisher.shared.backgroundEvents(identifier, completion: completionHandler)
    }
}
