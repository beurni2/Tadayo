import Foundation
import Observation
import TadayoCore
import UIKit
import UserNotifications

/// Spike S4's pushes in the app (`docs/plans/ios-b2-spike-push.md` sections 2 and 3.1): the
/// notification centre's delegate, the permission, and the token iOS gives.
///
/// - At launch it becomes the delegate (`TadayoAppDelegate`), so a launch from a push is handed
///   over. Once the graph is made, and at each return to the foreground, it reads the permission
///   and, while notifications are allowed (`authorized`, `provisional` or `ephemeral`), asks iOS
///   for the token, which goes to the registrar as hex. A build where they aren't allowed asks
///   for none: an alert it couldn't show would still spend the day's budget (T5).
/// - Only the Lab's Push (S4) page asks for the permission (T50: "when explaining day-ready
///   alerts"), for alerts and sounds, never badges.
/// - A push that arrives while the app is open shows as a banner with its sound, in the list,
///   never a badge. A tapped push gives `PushOpen`, read from its `tadayo` dictionary alone,
///   never its alert's text, and the root opens it after rechecking access (`RootModel.open`);
///   one tapped before the graph is made is held until then.
///
/// The Lab reads what it records: the permission, whether iOS gave a token, and the last push's
/// times and kind. It keeps no token, no id and no text of a push (T52).
@MainActor @Observable final class PushCenter: NSObject {
    static let shared = PushCenter()

    /// The last push this launch handled, as the Lab shows it.
    struct Arrival: Equatable {
        enum Way: Equatable {
            /// It arrived while the app was open.
            case inTheOpenApp
            /// It was tapped.
            case opened
        }

        let way: Way
        /// Whether it named a day (`PushOpen.day`); a push this build can't read opens the app as
        /// it is.
        let namesADay: Bool
        /// When iOS delivered it.
        let deliveredAt: Date
        /// When the app handled it.
        let handledAt: Date
    }

    /// Nil until it is first read.
    private(set) var authorization: UNAuthorizationStatus?
    /// iOS gave this launch a token; it went to the registrar and isn't kept here.
    private(set) var tokenGiven = false
    /// iOS said it couldn't give a token (`didFailToRegisterForRemoteNotificationsWithError`).
    private(set) var tokenRefused = false
    private(set) var lastArrival: Arrival?

    @ObservationIgnored private(set) var devices: DeviceRegistrar?
    @ObservationIgnored private(set) var root: RootModel?
    @ObservationIgnored private var held: PushOpen?

    /// At launch, before `didFinishLaunching` returns.
    func launched() {
        UNUserNotificationCenter.current().delegate = self
    }

    /// Once the graph is made: a push tapped before it opens now, and the permission is read.
    func configure(root: RootModel, devices: DeviceRegistrar?) {
        self.root = root
        self.devices = devices
        if let held {
            self.held = nil
            Task { await root.open(held) }
        }
        Task { await readPermission() }
    }

    /// The permission, read again; while notifications are allowed, iOS is asked for the token,
    /// which it gives again each time (Apple: "Registering your app with APNs"). Once they aren't
    /// (turned off in Settings), the registrar lets the token go, so nothing registers until iOS
    /// gives one again.
    func readPermission() async {
        guard devices != nil else { return }
        let status = await Self.authorizationStatus()
        authorization = status
        if Self.allows(status) {
            UIApplication.shared.registerForRemoteNotifications()
        } else {
            tokenGiven = false
            devices?.tokenWithdrawn()
        }
    }

    /// Back in the app, woken for the uploads, or the Lab's Read again: the permission is read
    /// first, so a token notifications no longer allow is let go before the registrar wakes and
    /// sends what is due (removals past their delay, a changed zone).
    func wake() async {
        await readPermission()
        devices?.woke()
    }

    /// The Lab's Ask for notifications: alerts and sounds, never badges.
    func ask() async {
        await Self.requestAuthorization()
        await readPermission()
    }

    func received(token: Data) {
        tokenGiven = true
        tokenRefused = false
        devices?.received(token: Self.hex(token))
    }

    func failedToGetToken() {
        tokenRefused = true
    }

    /// Each time an account is left and each time a new sign-in begins (`AppGraph`'s `left` and
    /// `began`): the Lab's record of the last push isn't kept past the account it came for, nor
    /// shown to the next (T11).
    func forgetLastPush() {
        lastArrival = nil
    }

    static func allows(_ status: UNAuthorizationStatus) -> Bool {
        switch status {
        case .authorized, .provisional, .ephemeral: true
        case .notDetermined, .denied: false
        @unknown default: false
        }
    }

    /// The token as the contract's `apns_token` takes it: lowercase hex, two digits a byte.
    nonisolated static func hex(_ token: Data) -> String {
        let digits = Array("0123456789abcdef")
        var text = ""
        text.reserveCapacity(token.count * 2)
        for byte in token {
            text.append(digits[Int(byte >> 4)])
            text.append(digits[Int(byte & 0x0f)])
        }
        return text
    }

    fileprivate func arrived(namesADay: Bool, deliveredAt: Date) {
        lastArrival = Arrival(
            way: .inTheOpenApp, namesADay: namesADay, deliveredAt: deliveredAt, handledAt: .now)
    }

    fileprivate func opened(_ push: PushOpen, deliveredAt: Date) async {
        lastArrival = Arrival(
            way: .opened, namesADay: push != .home, deliveredAt: deliveredAt, handledAt: .now)
        guard let root else {
            held = push
            return
        }
        await root.open(push)
    }

    // Off the main actor, so only the status, a Sendable value, comes back to it.
    private nonisolated static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    private nonisolated static func requestAuthorization() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [
            .alert, .sound,
        ])
    }
}

extension PushCenter: UNUserNotificationCenterDelegate {
    /// A push while the app is open: a banner with its sound, in the list, never a badge. The
    /// payload is read here, off the main actor, and only what it gives goes there.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        let push = PushOpen(userInfo: notification.request.content.userInfo)
        let deliveredAt = notification.date
        await arrived(namesADay: push != .home, deliveredAt: deliveredAt)
        return [.banner, .list, .sound]
    }

    /// A tapped push opens its club's day after the root rechecks access; any other action (none
    /// is offered) opens nothing. It returns at once, so iOS isn't kept waiting while Home is
    /// read.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier else { return }
        let push = PushOpen(userInfo: response.notification.request.content.userInfo)
        let deliveredAt = response.notification.date
        Task { @MainActor in await self.opened(push, deliveredAt: deliveredAt) }
    }
}
