import Foundation
import TadayoCore
import UIKit

/// Finishes the adds the share extension left (`docs/plans/ios-b2-spike-share.md` section 0.8):
/// when the system wakes the app because a background upload ended, it takes that session's events
/// and runs the add on with the same keys (T19); and each time the app opens or comes back, it runs
/// on every add the signed-in account left. It runs only adds of the account `/v1/me` answered for
/// in this process, and Log out forgets that account, so nothing of one account runs under another
/// (T11). Each run holds background time, begun before the system's completion handler is called,
/// so a commit isn't cut short when the app was woken in the background. An add ends as Added only
/// on `createDrop`'s 201 (T20). The adds are read only while the phone is unlocked (complete
/// protection), so an upload that ends while it's locked is committed at the next open.
@MainActor final class ShareFinisher {
    static let shared = ShareFinisher()

    private var accounts: Accounts?
    private var work: ShareWork?
    private var clock: ShareClock?
    /// The account `/v1/me` last answered for in this process, until Log out: the adds run and the
    /// Lab lists are that account's only.
    private(set) var accountID: String?
    /// Moves on at each Log out, so an answer asked for before it isn't taken after it.
    private var generation = 0
    private var completions: [String: () -> Void] = [:]

    /// The live app's API. `AppGraph.make` configures it, in hosted and UI tests too; with no add
    /// kept, it makes no call.
    func configure(accounts: Accounts) {
        self.accounts = accounts
        guard let queue = ShareContainer.queue else { return }
        let clock = ShareClock(file: ShareContainer.timings, source: .app)
        self.clock = clock
        work = ShareWork(
            service: accounts, queue: queue,
            account: { await ShareFinisher.shared.currentAccount() },
            put: { signed, file, itemID in
                ShareFinisher.shared.uploads(ShareContainer.appUploads)
                    .put(signed, from: file, for: itemID)
            },
            mark: { clock.mark($0) })
    }

    /// Log out, or a launch with no session: the account is forgotten, so no add runs or moves on
    /// until `/v1/me` answers again.
    func forget() {
        accountID = nil
        generation += 1
    }

    /// `application(_:handleEventsForBackgroundURLSession:completionHandler:)`: makes the session
    /// the events are for, whose delegate then hears each upload's end.
    func backgroundEvents(_ identifier: String, completion: @escaping () -> Void) {
        guard
            identifier == ShareContainer.extensionUploads
                || identifier == ShareContainer.appUploads
        else { return completion() }
        clock?.mark(.backgroundEnded)
        completions[identifier] = completion
        _ = uploads(identifier)
    }

    /// Runs on every add the signed-in account left, after `/v1/me` says which account that is.
    /// With no pending add kept, it makes no call.
    func finishAll() async {
        guard let work, let queue = ShareContainer.queue, queue.holdsPendingAdd(),
            let accountID = await askAccount()
        else { return }
        for item in queue.items(accountID: accountID) where item.isPending {
            await withBackgroundTime { await work.run(item) }
        }
    }

    /// The account signed in now: the one `/v1/me` answered for since the last Log out, or asked
    /// again.
    func currentAccount() async -> String? {
        if let accountID { return accountID }
        return await askAccount()
    }

    private func askAccount() async -> String? {
        guard let accounts else { return nil }
        let asked = generation
        guard let account = try? await accounts.me(), asked == generation else { return nil }
        accountID = account.id
        return account.id
    }

    /// The session named `identifier`, listening. Each upload's end takes background time at once,
    /// before the session's last event lets the system's completion handler be called. Once the
    /// extension's session has handed over its events, the app lets it go, so the next share's
    /// extension can make it again: one process at a time may use a background session.
    private func uploads(_ identifier: String) -> ShareUploads {
        let uploads = ShareUploads.named(identifier)
        uploads.ended = { [weak self] itemID, succeeded in
            let time = BackgroundTime()
            time.begin()
            Task {
                await self?.work?.putEnded(itemID, succeeded: succeeded)
                time.end()
            }
        }
        uploads.eventsFinished = { [weak self] in
            if identifier == ShareContainer.extensionUploads {
                ShareUploads.release(identifier)
            }
            self?.completions.removeValue(forKey: identifier)?()
        }
        return uploads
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
/// session's events (section 0.8), and spike S4's notification delegate and push token
/// (`PushCenter`; `docs/plans/ios-b2-spike-push.md` section 3.1).
final class TadayoAppDelegate: NSObject, UIApplicationDelegate {
    /// The notification centre's delegate is set before this returns, so a launch from a tapped
    /// push is handed over.
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        PushCenter.shared.launched()
        return true
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        PushCenter.shared.received(token: deviceToken)
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: any Error
    ) {
        PushCenter.shared.failedToGetToken()
    }

    func application(
        _ application: UIApplication, handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        ShareFinisher.shared.backgroundEvents(identifier, completion: completionHandler)
        // Spike S4: woken for the uploads, the removals past their delay go too, once the graph
        // is made (`PushCenter.configure`); before then, nothing (`docs/LIMITATIONS.md`).
        Task { await PushCenter.shared.wake() }
    }
}
