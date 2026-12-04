import Foundation
import Testing

@testable import TadayoCore

/// Spike S4 in the root (`docs/plans/ios-b2-spike-push.md` sections 1.2 and 2.2): a tapped push
/// opens its club after rechecking access, or nothing of a club the account no longer holds (T38,
/// T14); and the registrar hears of each sign-in's beginning, resumption and end, and of the
/// account being complete, in the order its rules need. A wait that would never end fails at the
/// time limit.
@MainActor @Suite(.timeLimit(.minutes(1))) struct RootModelPushTests {
    // Monday 16 November 2026, 9:41 AM in New York (14:41 UTC), as the server's clock reads it.
    let serverNow = Date(timeIntervalSince1970: 1_794_840_060)
    let start = Date(timeIntervalSince1970: 1_793_847_600)
    var stored: AuthSession {
        AuthSession(
            accessToken: "access-1", refreshToken: "refresh-1",
            expiresAt: start.addingTimeInterval(3600))
    }
    let ben = account(name: "Ben", age: true, version: 3)
    let clock = ManualContinuousClock()
    let parked = ParkedSleep()

    func summary(_ id: String, _ name: String) -> ClubSummary {
        ClubSummary(
            ref: ClubRef(
                id: id, name: name, timezone: "America/New_York", myMembershipID: "mem_\(id)_ben"),
            state: .active, memberCount: 5, openDay: nil, nextDay: nil)
    }

    var kitchen: ClubSummary { summary("club_kitchen", "Kitchen table") }
    var sunday: ClubSummary { summary("club_sunday", "Sunday people") }

    func list(_ clubs: ClubSummary...) -> ClubList {
        ClubList(
            serverClock: ServerClock(serverNow: serverNow, receivedAt: clock.now), clubs: clubs,
            invitations: [])
    }

    func day(_ id: String, of club: ClubSummary) -> Occurrence {
        let noon = ISO8601DateFormatter().date(from: "2026-11-16T12:00:00Z")!
        return Occurrence(
            id: id, clubID: club.id,
            star: Person(membershipID: "mem_debby", displayName: "Debby", avatarVersion: nil),
            localDate: LocalDate(year: 2026, month: 11, day: 16)!, revealAt: noon,
            closeAt: noon.addingTimeInterval(18 * 3600), phase: .open)
    }

    /// `club`'s Home with the day `id` open and holding cards (FQ90's form until B5).
    func open(_ id: String, of club: ClubSummary) -> Result<ClubHome, APIFailure> {
        .success(
            ClubHome(
                serverClock: ServerClock(serverNow: serverNow, receivedAt: clock.now),
                club: club.ref, clubToday: LocalDate(year: 2026, month: 11, day: 16)!,
                mode: .day(
                    ClubHome.OpenDay(
                        occurrence: day(id, of: club), isStar: false, joinedLater: false,
                        addTarget: nil, holdsCards: true),
                    next: nil, recentDays: [])))
    }

    /// `club`'s Home waiting for its next day: no day open.
    func waiting(of club: ClubSummary) -> Result<ClubHome, APIFailure> {
        var next = day("occ_next", of: club)
        next = Occurrence(
            id: next.id, clubID: next.clubID, star: next.star,
            localDate: LocalDate(year: 2026, month: 11, day: 23)!,
            revealAt: next.revealAt.addingTimeInterval(7 * 86400),
            closeAt: next.closeAt.addingTimeInterval(7 * 86400), phase: .collecting)
        return .success(
            ClubHome(
                serverClock: ServerClock(serverNow: serverNow, receivedAt: clock.now),
                club: club.ref, clubToday: LocalDate(year: 2026, month: 11, day: 16)!,
                mode: .waiting(next: next, recentDays: [])))
    }

    func root(
        _ accounts: FakeAccounts, calendar: FakeCalendar = FakeCalendar(),
        auth: FakeAuth = FakeAuth(), store: (any SessionStore)? = nil,
        selection: any ClubSelectionStore = InMemoryClubSelection(),
        left: @escaping @MainActor () -> Void = {}, began: @escaping @MainActor () -> Void = {},
        devices: DeviceRegistrar? = nil
    ) -> RootModel {
        RootModel(
            session: SessionManager(
                auth: auth, store: store ?? InMemorySessionStore(stored),
                now: { [start] in start }),
            auth: auth, accounts: accounts, clubs: FakeClubs(), calendar: calendar,
            selection: selection, now: { [clock] in clock.now },
            sleep: { [parked] in await parked.sleep(until: $0) }, left: left, began: began,
            devices: devices)
    }

    let pushed = PushOpen.day(clubID: "club_sunday", occurrenceID: "occ_sun16")

    // MARK: Opening a push

    @Test func withTheTabsOnAnotherClubAPushSelectsItsClubAndReadsItsHome() async {
        let calendar = FakeCalendar(home: [
            waiting(of: kitchen), open("occ_sun16", of: sunday),
        ])
        let selection = InMemoryClubSelection()
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen, sunday))]),
            calendar: calendar, selection: selection)
        await root.start()
        #expect(root.selectedClubID == "club_kitchen")
        await root.open(pushed)
        #expect(root.selectedClubID == "club_sunday")
        // A choice, as the switcher's is: kept for the account.
        #expect(selection.club(for: ben.id) == "club_sunday")
        #expect(calendar.calls == ["home club_kitchen", "home club_sunday"])
        #expect(root.home == .notInThisBuild)
        #expect(root.pushOpened == RootModel.PushOpened(club: .selected, day: .thatDay))
    }

    @Test func onItsOwnClubHomeIsReadAgainAndSaysWhetherTheDayIsTheOneNamed() async {
        let calendar = FakeCalendar(home: [
            open("occ_sun16", of: sunday), open("occ_sun16", of: sunday),
            open("occ_sun17", of: sunday),
        ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(sunday, kitchen))]),
            calendar: calendar)
        await root.start()
        await root.open(pushed)
        #expect(root.pushOpened == RootModel.PushOpened(club: .selected, day: .thatDay))
        await root.open(pushed)
        #expect(root.pushOpened == RootModel.PushOpened(club: .selected, day: .anotherDay))
        #expect(calendar.calls == ["home club_sunday", "home club_sunday", "home club_sunday"])
        #expect(root.selectedClubID == "club_sunday")
    }

    @Test func aClubTheListDoesntHoldChangesNothing() async {
        let calendar = FakeCalendar(home: [waiting(of: kitchen)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        let before = root.home
        await root.open(pushed)
        #expect(root.selectedClubID == "club_kitchen")
        #expect(root.home == before)
        #expect(calendar.calls == ["home club_kitchen"])
        #expect(root.pushOpened == RootModel.PushOpened(club: .notListed))
    }

    @Test func aPushThisBuildCantReadOpensTheAppAsItIs() async {
        let calendar = FakeCalendar(home: [waiting(of: kitchen)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen, sunday))]),
            calendar: calendar)
        await root.start()
        await root.open(.home)
        #expect(root.selectedClubID == "club_kitchen")
        #expect(calendar.calls == ["home club_kitchen"])
        #expect(root.pushOpened == nil)
    }

    @Test func aPushOpenedWhileTheAccountIsReadSelectsItsClubWhenTheListAnswers() async {
        // A launch from the push: the club kept for the account gives way to the push's.
        let selection = InMemoryClubSelection()
        selection.keep("club_kitchen", for: ben.id)
        let calendar = FakeCalendar(home: [waiting(of: sunday)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen, sunday))]),
            calendar: calendar, selection: selection)
        #expect(root.route == .starting)
        await root.open(pushed)
        #expect(root.pushOpened == RootModel.PushOpened(club: .waiting))
        await root.start()
        #expect(root.selectedClubID == "club_sunday")
        #expect(calendar.calls == ["home club_sunday"])
        // The day has closed: Home waits for the next one.
        #expect(root.pushOpened == RootModel.PushOpened(club: .selected, day: .noDay))
    }

    @Test func aPushHeldWhileTheListFailedWaitsForItsRetry() async {
        let calendar = FakeCalendar(home: [open("occ_sun16", of: sunday)])
        let root = root(
            FakeAccounts(
                me: [.success(ben)], clubs: [.failure(.network), .success(list(kitchen, sunday))]),
            calendar: calendar)
        await root.start()
        #expect(root.clubs == .failed(.network))
        await root.open(pushed)
        #expect(root.pushOpened == RootModel.PushOpened(club: .waiting))
        await root.retry()
        #expect(root.selectedClubID == "club_sunday")
        #expect(root.pushOpened == RootModel.PushOpened(club: .selected, day: .thatDay))
    }

    @Test func aPushOpenedOnTheAccountsFailureLineWaitsForItsRetry() async {
        let calendar = FakeCalendar(home: [open("occ_sun16", of: sunday)])
        let root = root(
            FakeAccounts(
                me: [.failure(.network), .success(ben)], clubs: [.success(list(kitchen, sunday))]),
            calendar: calendar)
        await root.start()
        #expect(root.route == .failed(.network))
        await root.open(pushed)
        #expect(root.pushOpened == RootModel.PushOpened(club: .waiting))
        await root.retry()
        #expect(root.selectedClubID == "club_sunday")
        #expect(root.pushOpened == RootModel.PushOpened(club: .selected, day: .thatDay))
    }

    @Test func aPushHeldForAnAccountThatReadsAsIncompleteOpensNothing() async {
        let root = root(FakeAccounts(me: [.success(account())]))
        await root.open(pushed)
        await root.start()
        #expect(root.route == .confirmAge)
        #expect(root.pushOpened == RootModel.PushOpened(club: .notOpened))
    }

    @Test func whatAPushOpenedIsForgottenWithTheAccount() async {
        let calendar = FakeCalendar(home: [waiting(of: kitchen), open("occ_sun16", of: sunday)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen, sunday))]),
            calendar: calendar)
        await root.start()
        await root.open(pushed)
        #expect(root.pushOpened == RootModel.PushOpened(club: .selected, day: .thatDay))
        await root.leave()
        #expect(root.route == .signIn)
        #expect(root.pushOpened == nil)
        // One held for the account as it is left goes too.
        let failing = self.root(
            FakeAccounts(me: [.failure(.network)]), store: InMemorySessionStore(stored))
        await failing.start()
        await failing.open(pushed)
        #expect(failing.pushOpened == RootModel.PushOpened(club: .waiting))
        await failing.leave()
        #expect(failing.route == .signIn)
        #expect(failing.pushOpened == nil)
    }

    @Test func aNewSignInForgetsWhatAPushOpenedBeforeIt() async throws {
        // A push tapped on sign-in, after the last account was left, isn't the next account's.
        final class Began: @unchecked Sendable { var count = 0 }
        let began = Began()
        let auth = FakeAuth(verify: [.success(stored)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]), auth: auth,
            store: InMemorySessionStore(), began: { began.count += 1 })
        await root.start()
        await root.open(pushed)
        #expect(root.pushOpened == RootModel.PushOpened(club: .notOpened))
        #expect(began.count == 0)
        let signIn = try #require(root.signIn)
        signIn.email = "ben@example.com"
        await signIn.sendCode()
        signIn.code = "529614"
        await signIn.verify()
        #expect(root.route == .tabs)
        #expect(root.pushOpened == nil)
        #expect(began.count == 1)
    }

    @Test func aHeldPushForAClubTheListDoesntHoldIsLetGo() async {
        for clubs in [list(kitchen), list()] {
            let calendar = FakeCalendar(home: [waiting(of: kitchen)])
            let root = root(
                FakeAccounts(me: [.success(ben)], clubs: [.success(clubs)]), calendar: calendar)
            await root.open(pushed)
            await root.start()
            #expect(root.pushOpened == RootModel.PushOpened(club: .notListed))
            #expect(root.selectedClubID == clubs.clubs.first?.id)
        }
    }

    @Test func aPushHeldForAnAccountThatEndsOpensNothing() async throws {
        // The launch finds no session: the push is let go, and the next account's tabs open
        // nothing of its club.
        let auth = FakeAuth(verify: [.success(stored)])
        let calendar = FakeCalendar(home: [waiting(of: kitchen)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen, sunday))]),
            calendar: calendar, auth: auth, store: InMemorySessionStore())
        await root.open(pushed)
        await root.start()
        #expect(root.route == .signIn)
        #expect(root.pushOpened == RootModel.PushOpened(club: .notOpened))
        let signIn = try #require(root.signIn)
        signIn.email = "ben@example.com"
        await signIn.sendCode()
        signIn.code = "529614"
        await signIn.verify()
        #expect(root.route == .tabs)
        #expect(root.selectedClubID == "club_kitchen")
    }

    @Test func onSignInOrTheProfileNothingOpens() async {
        let root = root(
            FakeAccounts(me: [.success(account())]), store: InMemorySessionStore(stored))
        await root.start()
        #expect(root.route == .confirmAge)
        await root.open(pushed)
        #expect(root.pushOpened == RootModel.PushOpened(club: .notOpened))
        let signedOut = self.root(FakeAccounts(), store: InMemorySessionStore())
        await signedOut.start()
        await signedOut.open(pushed)
        #expect(signedOut.pushOpened == RootModel.PushOpened(club: .notOpened))
    }

    @Test func aClubHomeFoundLostGivesWayToThePushsClub() async {
        // Kitchen table's Home answers not found and the list read again no longer holds it:
        // H01-access-lost, until a club is chosen, as a push's is.
        let calendar = FakeCalendar(home: [.failure(.notFound), open("occ_sun16", of: sunday)])
        let root = root(
            FakeAccounts(
                me: [.success(ben)],
                clubs: [.success(list(kitchen, sunday)), .success(list(sunday))]),
            calendar: calendar)
        await root.start()
        #expect(root.home == .lost)
        await root.open(pushed)
        #expect(root.selectedClubID == "club_sunday")
        #expect(root.home == .notInThisBuild)
        #expect(root.pushOpened == RootModel.PushOpened(club: .selected, day: .thatDay))
    }

    // MARK: The registrar's events

    let token = "a1b2c3d4e5f60718293a4b5c6d7e8f90a1b2c3d4e5f60718293a4b5c6d7e8f90"

    func registrar(_ service: FakeDevices, keys: any DeviceKeyStore) -> DeviceRegistrar {
        let secrets = DeviceRegistrarTests.Secrets()
        return DeviceRegistrar(
            service: service, keys: keys, zone: { "America/New_York" },
            sleep: { _ in try await Task.sleep(for: .seconds(3600)) },
            makeSecret: { secrets.next() })
    }

    @Test func aKeptSessionRegistersOnceItsTabsShow() async throws {
        let service = FakeDevices()
        let keys = InMemoryDeviceKeys()
        let devices = registrar(service, keys: keys)
        devices.received(token: token)
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list())]), devices: devices)
        await root.start()
        await devices.idle()
        let first = DeviceRegistrarTests.secret(1)
        #expect(
            service.calls == [
                .register(token: token, environment: .production, zone: "America/New_York", first)
            ])
        #expect(try keys.load() == DeviceKeyring(current: .init(secret: first)))
    }

    @Test func anIncompleteAccountRegistersNothing() async {
        let service = FakeDevices()
        let devices = registrar(service, keys: InMemoryDeviceKeys())
        devices.received(token: token)
        let root = root(FakeAccounts(me: [.success(account())]), devices: devices)
        await root.start()
        await devices.idle()
        #expect(root.route == .confirmAge)
        #expect(service.calls.isEmpty)
        #expect(devices.status == .waitingForAccount)
    }

    @Test func leavingKeepsTheRemovalBeforeTheSignOutAndSendsItAfterTheConnectionsAreRemade()
        async throws
    {
        let service = FakeDevices()
        let keys = InMemoryDeviceKeys()
        let devices = registrar(service, keys: keys)
        let first = DeviceRegistrarTests.secret(1)
        let auth = FakeAuth()
        // At the sign-out, the secret is already a pending removal, and nothing is sent yet, not
        // even by a return to the app while the session is signed out.
        // Nor is anything in flight when the connections are made again: the removal starts
        // after them.
        final class Seen: @unchecked Sendable {
            var atSignOut: (DeviceKeyring?, [FakeDevices.Call])?
            var atLeft: (registering: Bool, removals: Int, cancelled: Int)?
        }
        let seen = Seen()
        auth.duringSignOut = { [service, keys, devices] in
            await devices.woke()
            await devices.idle()
            seen.atSignOut = (try? keys.load(), service.calls)
        }
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list())]), auth: auth,
            left: { [devices] in seen.atLeft = devices.inFlight }, devices: devices)
        await root.start()
        await root.leave()
        await devices.idle()
        #expect(seen.atSignOut?.0 == DeviceKeyring(pending: [first]))
        #expect(seen.atSignOut?.1 == [])
        #expect(
            seen.atLeft.map { [$0.registering ? 1 : 0, $0.removals, $0.cancelled] } == [0, 0, 0])
        #expect(service.calls == [.remove(first)])
        #expect(try keys.load() == DeviceKeyring())
        #expect(root.route == .signIn)
    }

    @Test func aLaunchWithNoSessionSendsTheEarlierSignInsRemoval() async throws {
        let service = FakeDevices()
        let kept = DeviceRegistrarTests.secret(9)
        let keys = InMemoryDeviceKeys(DeviceKeyring(current: .init(secret: kept)))
        let devices = registrar(service, keys: keys)
        let root = root(FakeAccounts(), store: InMemorySessionStore(), devices: devices)
        await root.start()
        await devices.idle()
        #expect(root.route == .signIn)
        #expect(service.calls == [.remove(kept)])
        #expect(try keys.load() == DeviceKeyring())
    }

    @Test func aVerifiedCodeBeginsANewSignInWithANewSecret() async throws {
        let service = FakeDevices()
        let kept = DeviceRegistrarTests.secret(9)
        // Left by a session that ended out of sight, with no launch since.
        let keys = InMemoryDeviceKeys(DeviceKeyring(current: .init(secret: kept)))
        let devices = registrar(service, keys: keys)
        devices.received(token: token)
        let auth = FakeAuth(verify: [.success(stored)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list())]), auth: auth,
            store: InMemorySessionStore(), devices: devices)
        await root.start()
        await devices.idle()
        // The launch found no session: the kept secret's removal went.
        #expect(service.calls == [.remove(kept)])
        let signIn = try #require(root.signIn)
        signIn.email = "ben@example.com"
        await signIn.sendCode()
        signIn.code = "529614"
        await signIn.verify()
        await devices.idle()
        let first = DeviceRegistrarTests.secret(1)
        #expect(
            service.calls == [
                .remove(kept),
                .register(token: token, environment: .production, zone: "America/New_York", first),
            ])
        #expect(try keys.load() == DeviceKeyring(current: .init(secret: first)))
    }
}
