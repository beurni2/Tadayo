import TadayoCore
import UserNotifications
import XCTest

@testable import Tadayo

/// Spike S4 in the app (`docs/plans/ios-b2-spike-push.md` sections 3.1 and 3.3): the token as the
/// contract takes it, a registration only while notifications are allowed, and the Lab's lines,
/// which say where the push stands with no id, no token, no secret, no zone and no text of a push
/// (T52).
@MainActor
final class LabPushSpikeTests: XCTestCase {
    private func instant(_ text: String) throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: text))
    }

    func testTheTokenIsLowercaseHexTwoDigitsAByte() {
        XCTAssertEqual(PushCenter.hex(Data([0x00, 0x0F, 0xA1, 0xFF, 0x10])), "000fa1ff10")
        XCTAssertEqual(PushCenter.hex(Data()), "")
        let token = Data((0..<32).map { UInt8($0 * 7 % 256) })
        let hex = PushCenter.hex(token)
        XCTAssertEqual(hex.count, 64)
        XCTAssertTrue(hex.allSatisfy { "0123456789abcdef".contains($0) })
    }

    func testOnlyAPermissionThatAllowsAlertsAsksForAToken() {
        XCTAssertTrue(PushCenter.allows(.authorized))
        XCTAssertTrue(PushCenter.allows(.provisional))
        XCTAssertTrue(PushCenter.allows(.ephemeral))
        XCTAssertFalse(PushCenter.allows(.notDetermined))
        XCTAssertFalse(PushCenter.allows(.denied))
    }

    func testTheLinesSayWhereThePushStands() throws {
        let log = LabPushLog(
            authorization: .authorized, tokenGiven: true,
            registration: .registered(
                DeviceRegistration(
                    environment: .production, timezone: "America/New_York",
                    registeredAt: try instant("2026-11-09T14:41:00Z"))),
            pendingRemovals: 1, zone: "america/new_york",
            arrival: PushCenter.Arrival(
                way: .opened, namesADay: true, deliveredAt: try instant("2026-11-16T13:00:02Z"),
                handledAt: try instant("2026-11-16T13:00:09Z")),
            opened: RootModel.PushOpened(club: .selected, day: .thatDay))
        XCTAssertEqual(
            log.lines,
            [
                "Notifications: allowed.",
                "Token: iOS gave one (not shown).",
                "Registration: registered at 14:41:00 UTC on 9 November 2026 by the server's "
                    + "clock, production, in this iPhone's zone.",
                "Removals not ended: 1.",
                "Last push: a day's push, delivered at 13:00:02 UTC on 16 November 2026, opened "
                    + "at 13:00:09 UTC on 16 November 2026.",
                "Its club: in the list, and selected.",
                "Home: that day, open.",
            ])
        XCTAssertEqual(log.text, log.lines.joined(separator: "\n"))
        // The zone is compared, never shown.
        XCTAssertFalse(log.text.contains("New_York"))
        XCTAssertFalse(log.text.lowercased().contains("new_york"))
    }

    func testEachStateHasItsLine() {
        let nothing = LabPushLog(zone: "Europe/London")
        XCTAssertEqual(
            nothing.lines,
            [
                "Notifications: not read yet.", "Token: none yet.",
                "Registration: no registrar in this build.", "Removals not ended: 0.",
                "Last push: none in this launch.",
            ])
        let cases: [(DeviceRegistrar.Status, String)] = [
            (.noSignIn, "no sign-in."),
            (
                .keychainUnavailable,
                "the keychain can't be read or written yet; tried again on the next return to "
                    + "Tadayo."
            ),
            (.waitingForAccount, "waiting for the account's age and name."),
            (.waitingForToken, "waiting for a token from iOS."),
            (
                .withdrawn,
                "notifications are off; the registration made earlier stays at the server until "
                    + "the logout."
            ),
            (.waitingForRemovals, "waiting for an earlier sign-in's removal to end."),
            (.registering, "registering."),
            (.ended, "this sign-in has ended at the server; nothing more goes for it."),
            (.stopped(.refused), "refused (refused); nothing more in this launch."),
            (.stopped(.signedOut), "refused (signedOut); nothing more in this launch."),
            (.retrying, "no answer, or a busy server; tried again after a delay."),
        ]
        for (status, line) in cases {
            XCTAssertEqual(
                LabPushLog(registration: status, zone: "Europe/London").lines[2],
                "Registration: \(line)")
        }
        let elsewhere = LabPushLog(
            registration: .registered(
                DeviceRegistration(
                    environment: .production, timezone: "America/New_York",
                    registeredAt: Date(timeIntervalSince1970: 0))),
            zone: "Europe/London")
        XCTAssertTrue(elsewhere.lines[2].hasSuffix("in another zone than this iPhone's."))
        XCTAssertFalse(elsewhere.text.contains("London"))
        XCTAssertEqual(
            LabPushLog(authorization: .denied, tokenRefused: true, zone: "UTC").lines[0...1],
            ["Notifications: not allowed.", "Token: iOS couldn't give one."])
        XCTAssertEqual(
            LabPushLog(authorization: .notDetermined, zone: "UTC").lines[0],
            "Notifications: not asked yet.")
    }

    func testAPushThatArrivedOpenOrNamesNoDaySaysNothingOfAClub() {
        let delivered = Date(timeIntervalSince1970: 1_794_747_602)
        let open = LabPushLog(
            zone: "UTC",
            arrival: PushCenter.Arrival(
                way: .inTheOpenApp, namesADay: true, deliveredAt: delivered,
                handledAt: delivered),
            opened: RootModel.PushOpened(club: .selected, day: .thatDay))
        XCTAssertEqual(open.lines.count, 5)
        XCTAssertTrue(open.lines[4].contains("arrived in the open app"))
        let unknown = LabPushLog(
            zone: "UTC",
            arrival: PushCenter.Arrival(
                way: .opened, namesADay: false, deliveredAt: delivered, handledAt: delivered),
            opened: RootModel.PushOpened(club: .notListed))
        XCTAssertEqual(unknown.lines.count, 5)
        XCTAssertTrue(unknown.lines[4].hasPrefix("Last push: a push this build doesn't open"))
        for (club, line) in [
            (RootModel.PushOpened.Club.waiting, "waiting for the club list."),
            (.notListed, "not in the list; Home stayed as it was."),
            (.notOpened, "nothing opened: no account's tabs were showing."),
        ] {
            let log = LabPushLog(
                zone: "UTC",
                arrival: PushCenter.Arrival(
                    way: .opened, namesADay: true, deliveredAt: delivered, handledAt: delivered),
                opened: RootModel.PushOpened(club: club))
            XCTAssertEqual(log.lines[5...6], ["Its club: \(line)", "Home: not read yet."])
        }
    }
}
