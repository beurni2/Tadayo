import Foundation
import Testing

@testable import TadayoCore

/// A `CalendarService` whose Home and schedule answers come from a script, recording every call
/// in order. With no answer left, a read fails as the network would; a choice or a confirmation
/// is refused, since Home makes neither.
final class FakeCalendar: CalendarService, @unchecked Sendable {
    private let lock = NSLock()
    private var homeAnswers: [Result<ClubHome, APIFailure>]
    private var scheduleAnswers: [Result<ClubSchedule, APIFailure>]
    private(set) var calls: [String] = []
    private var homeReads = 0
    /// Run inside each read of Home, given which read it is (1 for the first), before it
    /// answers: a slow network, say.
    var duringHome: @Sendable (Int) async -> Void = { _ in }

    init(
        home: [Result<ClubHome, APIFailure>] = [],
        schedule: [Result<ClubSchedule, APIFailure>] = []
    ) {
        homeAnswers = home
        scheduleAnswers = schedule
    }

    private func next<T>(_ answers: inout [Result<T, APIFailure>]) -> Result<T, APIFailure> {
        answers.isEmpty ? .failure(.network) : answers.removeFirst()
    }

    func home(of clubID: String) async throws(APIFailure) -> ClubHome {
        let read = lock.withLock {
            homeReads += 1
            return homeReads
        }
        await duringHome(read)
        return try lock.withLock {
            calls.append("home \(clubID)")
            return next(&homeAnswers)
        }.get()
    }

    func clubSchedule(of clubID: String) async throws(APIFailure) -> ClubSchedule {
        try lock.withLock {
            calls.append("schedule \(clubID)")
            return next(&scheduleAnswers)
        }.get()
    }

    func choose(
        _ weekdays: [Weekday], in proposalID: String, expectedVersion: Int, key: IdempotencyKey
    ) async throws(APIFailure) -> ScheduleProposal {
        lock.withLock { calls.append("choose") }
        throw .refused
    }

    func confirm(
        _ weekdays: [Weekday], in proposalID: String, expectedVersion: Int, key: IdempotencyKey
    ) async throws(APIFailure) -> ScheduleProposal {
        lock.withLock { calls.append("confirm") }
        throw .refused
    }
}

/// A sleep that waits until the test lets it go, recording the instant each wait is for, so a
/// test can see when Home would be read again and then make it happen.
final class ParkedSleep: @unchecked Sendable {
    private let lock = NSLock()
    private var parked: [CheckedContinuation<Void, Never>] = []
    private var watchers: [(count: Int, continuation: CheckedContinuation<Void, Never>)] = []
    private(set) var instants: [ContinuousClock.Instant] = []

    func sleep(until instant: ContinuousClock.Instant) async {
        await withCheckedContinuation { continuation in
            let due = lock.withLock {
                instants.append(instant)
                parked.append(continuation)
                let due = watchers.filter { $0.count <= instants.count }.map(\.continuation)
                watchers.removeAll { $0.count <= instants.count }
                return due
            }
            for watcher in due { watcher.resume() }
        }
    }

    /// Returns once `count` waits have begun: a timer's task runs after the read that made it.
    func reached(_ count: Int = 1) async {
        await withCheckedContinuation { continuation in
            let now = lock.withLock {
                if instants.count >= count { return true }
                watchers.append((count, continuation))
                return false
            }
            if now { continuation.resume() }
        }
    }

    /// Lets every wait parked so far go on.
    func release() {
        let waiting = lock.withLock {
            defer { parked = [] }
            return parked
        }
        for continuation in waiting { continuation.resume() }
    }
}

/// Home for an active or paused club, from `getHome` (`docs/plans/ios-b2-home.md`).
@MainActor @Suite struct RootModelHomeTests {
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

    func summary(_ id: String, _ name: String, _ state: ClubState) -> ClubSummary {
        ClubSummary(
            ref: ClubRef(
                id: id, name: name, timezone: "America/New_York", myMembershipID: "mem_\(id)_ben"),
            state: state, memberCount: state == .paused ? 1 : 5, openDay: nil, nextDay: nil)
    }

    var kitchen: ClubSummary { summary("club_kitchen", "Kitchen table", .active) }
    var sunday: ClubSummary { summary("club_sunday", "Sunday people", .active) }

    func list(_ clubs: ClubSummary...) -> ClubList {
        ClubList(
            serverClock: ServerClock(serverNow: serverNow, receivedAt: clock.now), clubs: clubs,
            invitations: [])
    }

    func person(_ name: String) -> Person {
        Person(
            membershipID: "mem_\(name.lowercased())", displayName: name, avatarVersion: nil)
    }

    /// An occurrence of Kitchen table's on `date` (yyyy-MM-dd), opening at 7 AM in New York
    /// (noon UTC in November) and closing at 1 AM the next morning.
    func day(_ id: String, _ star: String, _ date: String, _ phase: OccurrencePhase)
        -> Occurrence
    {
        let local = LocalDate(iso: date)!
        let noon = ISO8601DateFormatter().date(from: "\(date)T12:00:00Z")!
        return Occurrence(
            id: id, clubID: "club_kitchen", star: person(star), localDate: local, revealAt: noon,
            closeAt: noon.addingTimeInterval(18 * 3600), phase: phase)
    }

    var nextMonday: Occurrence { day("occ_mon23", "Ben", "2026-11-23", .collecting) }
    var lastFriday: Occurrence { day("occ_fri13", "Debby", "2026-11-13", .past) }
    var lastThursday: Occurrence { day("occ_thu12", "Sam", "2026-11-12", .past) }

    func home(_ mode: ClubHome.Mode, of club: ClubSummary? = nil, at now: Date? = nil) -> ClubHome {
        ClubHome(
            serverClock: ServerClock(serverNow: now ?? serverNow, receivedAt: clock.now),
            club: (club ?? kitchen).ref, clubToday: LocalDate(year: 2026, month: 11, day: 16)!,
            mode: mode)
    }

    func proposal(_ myState: ScheduleProposal.MyState, state: ScheduleProposal.State = .open)
        -> ClubSchedule
    {
        ClubSchedule(
            week: ClubWeek(
                serverClock: ServerClock(serverNow: serverNow, receivedAt: clock.now),
                club: kitchen.ref, assignments: []),
            proposal: ScheduleProposal(
                id: "prop_1", version: 1, reason: .activation, daysPerMember: 2, slots: [],
                myDays: [], myState: myState, state: state))
    }

    func root(
        _ accounts: FakeAccounts, calendar: FakeCalendar, clubs: FakeClubs = FakeClubs()
    ) -> RootModel {
        let auth = FakeAuth()
        return RootModel(
            session: SessionManager(
                auth: auth, store: InMemorySessionStore(stored), now: { [start] in start }),
            auth: auth, accounts: accounts, clubs: clubs, calendar: calendar,
            selection: InMemoryClubSelection(), now: { [clock] in clock.now },
            sleep: { [parked] in await parked.sleep(until: $0) })
    }

    func waiting(_ next: Occurrence, past: Occurrence?, paused: Bool = false, at now: Date? = nil)
        -> RootModel.Home
    {
        .waiting(
            RootModel.WaitingHome(
                serverClock: ServerClock(serverNow: now ?? serverNow, receivedAt: clock.now),
                club: kitchen.ref, clubToday: LocalDate(year: 2026, month: 11, day: 16)!,
                next: next, pastDay: past, paused: paused))
    }

    // MARK: Each mode

    @Test func aWaitingHomeShowsTheNextDayAndTheNewestPastDayOnly() async {
        let calendar = FakeCalendar(home: [
            .success(home(.waiting(next: nextMonday, recentDays: [lastFriday, lastThursday])))
        ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        #expect(root.home == waiting(nextMonday, past: lastFriday))
        #expect(calendar.calls == ["home club_kitchen"])
    }

    @Test func aWaitingHomeWithNoPastDayHasNoCard() async {
        let calendar = FakeCalendar(home: [
            .success(home(.waiting(next: nextMonday, recentDays: [])))
        ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        #expect(root.home == waiting(nextMonday, past: nil))
    }

    @Test func aPausedClubsAnnouncedDayIsItsOwnDayOnHome() async {
        // FQ50: the list calls the club paused, and its Home still answers its announced day.
        let paused = summary("club_kitchen", "Kitchen table", .paused)
        let calendar = FakeCalendar(home: [
            .success(home(.waiting(next: nextMonday, recentDays: [])))
        ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(paused))]),
            calendar: calendar)
        await root.start()
        #expect(root.home == waiting(nextMonday, past: nil, paused: true))
    }

    /// "Your Monday" is the viewer's by the membership the club's record names as theirs, not
    /// by a name: another member called Ben is someone else.
    @Test func theNextDayIsTheViewersOwnByTheirMembershipInTheClub() {
        let mine = Occurrence(
            id: "occ_mon23", clubID: "club_kitchen",
            star: Person(
                membershipID: kitchen.ref.myMembershipID, displayName: "Ben", avatarVersion: nil),
            localDate: nextMonday.localDate, revealAt: nextMonday.revealAt,
            closeAt: nextMonday.closeAt, phase: .collecting)
        func waitingFor(_ next: Occurrence) -> RootModel.WaitingHome {
            RootModel.WaitingHome(
                serverClock: ServerClock(serverNow: serverNow, receivedAt: clock.now),
                club: kitchen.ref, clubToday: LocalDate(year: 2026, month: 11, day: 16)!,
                next: next, pastDay: nil, paused: false)
        }
        #expect(waitingFor(mine).isOwnDay)
        // `nextMonday`'s Ben has another membership id: a namesake.
        #expect(!waitingFor(nextMonday).isOwnDay)
        #expect(!waitingFor(day("occ_fri20", "Debby", "2026-11-20", .collecting)).isOwnDay)
    }

    @Test func anOpenDayWithNothingAddedIsQuietAndOneWithCardsIsNotInThisBuild() async {
        let today = day("occ_mon16", "Ben", "2026-11-16", .open)
        let tomorrow = day("occ_tue17", "Maya", "2026-11-17", .collecting)
        for (holdsCards, isStar) in [(false, true), (false, false), (true, false)] {
            let open = ClubHome.OpenDay(
                occurrence: today, isStar: isStar, joinedLater: false, addTarget: nil,
                holdsCards: holdsCards)
            let calendar = FakeCalendar(home: [
                .success(home(.day(open, next: tomorrow, recentDays: [lastFriday])))
            ])
            let root = root(
                FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
                calendar: calendar)
            await root.start()
            if holdsCards {
                #expect(root.home == .notInThisBuild)
            } else {
                #expect(
                    root.home
                        == .quiet(
                            RootModel.QuietHome(
                                serverClock: ServerClock(
                                    serverNow: serverNow, receivedAt: clock.now),
                                club: kitchen.ref, day: open, next: tomorrow)))
            }
        }
    }

    @Test func aPausedHomeIsPaused() async {
        let paused = summary("club_kitchen", "Kitchen table", .paused)
        let calendar = FakeCalendar(home: [.success(home(.paused(recentDays: [lastFriday])))])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(paused))]),
            calendar: calendar)
        await root.start()
        #expect(root.home == .paused)
        #expect(root.homeTimer == nil)
    }

    @Test func noDaysAsksTheScheduleWhetherTheCallerStillChooses() async {
        for (schedule, shown) in [
            (proposal(.choosing), RootModel.Home.confirmDays(daysPerMember: 2)),
            (proposal(.confirmed), .noDays),
            (proposal(.choosing, state: .applied), .noDays),
            (proposal(.choosing, state: .superseded), .noDays),
            (
                ClubSchedule(
                    week: ClubWeek(
                        serverClock: ServerClock(serverNow: serverNow, receivedAt: clock.now),
                        club: kitchen.ref, assignments: []), proposal: nil), .noDays
            ),
        ] {
            let calendar = FakeCalendar(
                home: [.success(home(.noDays))], schedule: [.success(schedule)])
            let root = root(
                FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
                calendar: calendar)
            await root.start()
            #expect(root.home == shown)
            #expect(calendar.calls == ["home club_kitchen", "schedule club_kitchen"])
            #expect(root.homeTimer == nil)
        }
    }

    @Test func aScheduleReadThatFailsFailsHomeAndRetryReadsBothAgain() async {
        let calendar = FakeCalendar(
            home: [.success(home(.noDays)), .success(home(.noDays))],
            schedule: [.failure(.network), .success(proposal(.choosing))])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        #expect(root.home == .failed(.network))
        await root.loadHome()
        #expect(root.home == .confirmDays(daysPerMember: 2))
        #expect(calendar.calls.count == 4)
    }

    @Test func aHomeReadThatFailsSaysWhetherAnAnswerCame() async {
        for (failure, shown) in [
            (APIFailure.network, RootModel.Failure.network), (.refused, .other),
            (.unreadable, .other),
        ] {
            let calendar = FakeCalendar(home: [.failure(failure)])
            let root = root(
                FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
                calendar: calendar)
            await root.start()
            #expect(root.home == .failed(shown))
        }
    }

    @Test func aSignedOutAnswerEndsTheSession() async {
        let calendar = FakeCalendar(home: [.failure(.signedOut)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        #expect(root.route == .signIn)
        #expect(root.selectedClubID == nil)
    }

    // MARK: A club no longer as the list had it

    @Test func aNotFoundForAClubTheListNoLongerHoldsShowsItLost() async {
        let accounts = FakeAccounts(
            me: [.success(ben)], clubs: [.success(list(kitchen, sunday)), .success(list(sunday))])
        let calendar = FakeCalendar(
            home: [
                .failure(.notFound), .success(home(.noDays, of: sunday)),
            ], schedule: [.success(proposal(.confirmed))])
        let root = root(accounts, calendar: calendar)
        await root.start()
        // No other club is put in its place unannounced.
        #expect(root.home == .lost)
        #expect(root.selectedClubID == nil)
        #expect(root.selectedClub == nil)
        guard case .listed(let listed) = root.clubs else {
            Issue.record("\(root.clubs)")
            return
        }
        #expect(listed.clubs == [sunday])
        #expect(calendar.calls == ["home club_kitchen"])
        // Choose a club, from the switcher: its Home is read.
        await root.select("club_sunday")
        #expect(root.selectedClubID == "club_sunday")
        #expect(root.home == .noDays)
    }

    @Test func aModeForAClubNoLongerActiveReadsTheListAgain() async {
        for mode in [ClubHome.Mode.unavailable, .awaitingActivation] {
            let suspended = summary("club_kitchen", "Kitchen table", .suspended)
            let accounts = FakeAccounts(
                me: [.success(ben)], clubs: [.success(list(kitchen)), .success(list(suspended))])
            let calendar = FakeCalendar(home: [.success(home(mode))])
            let root = root(accounts, calendar: calendar)
            await root.start()
            #expect(root.home == .unavailable, "\(mode)")
            #expect(root.selectedClubID == "club_kitchen", "\(mode)")
        }
    }

    @Test func aNotFoundForAClubStillListedFailsAfterOneMoreRead() async {
        let accounts = FakeAccounts(
            me: [.success(ben)], clubs: [.success(list(kitchen)), .success(list(kitchen))])
        let calendar = FakeCalendar(home: [.failure(.notFound), .failure(.notFound)])
        let root = root(accounts, calendar: calendar)
        await root.start()
        #expect(root.home == .failed(.other))
        #expect(root.selectedClubID == "club_kitchen")
        #expect(calendar.calls == ["home club_kitchen", "home club_kitchen"])
    }

    @Test func aNotFoundWithNoClubLeftIsTheNoClubRoot() async {
        let accounts = FakeAccounts(
            me: [.success(ben)], clubs: [.success(list(kitchen)), .success(list())])
        let calendar = FakeCalendar(home: [.failure(.notFound)])
        let root = root(accounts, calendar: calendar)
        await root.start()
        #expect(root.clubs == .noClub)
    }

    // MARK: Answers left behind

    @Test func anAnswerForAClubLeftBehindIsDropped() async {
        let calendar = FakeCalendar(
            home: [
                // Sunday people's read answers first: Kitchen table's is held at the gate.
                .success(home(.noDays, of: sunday)),
                .success(home(.waiting(next: nextMonday, recentDays: []))),
            ], schedule: [.success(proposal(.confirmed))])
        let gate = Gate()
        calendar.duringHome = { read in if read == 1 { await gate.wait() } }
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen, sunday))]),
            calendar: calendar)
        let started = Task { await root.start() }
        await gate.reached()
        #expect(root.home == .loading)
        await root.select("club_sunday")
        #expect(root.home == .noDays)
        gate.open()
        await started.value
        #expect(root.selectedClubID == "club_sunday")
        #expect(root.home == .noDays)
        #expect(root.homeTimer == nil)
    }

    @Test func anAnswerAfterLeaveSignInIsDropped() async {
        let calendar = FakeCalendar(home: [
            .success(home(.waiting(next: nextMonday, recentDays: [])))
        ])
        let gate = Gate()
        calendar.duringHome = { _ in await gate.wait() }
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        let started = Task { await root.start() }
        await gate.reached()
        await root.leave()
        gate.open()
        await started.value
        #expect(root.route == .signIn)
        #expect(root.home == .loading)
        #expect(root.homeTimer == nil)
    }

    // MARK: Read again by the server's clock

    @Test func aWaitingHomeIsReadAgainWhenTheNextDayOpensByTheServersClock() async {
        let today = day("occ_mon23", "Ben", "2026-11-23", .open)
        let open = ClubHome.OpenDay(
            occurrence: today, isStar: true, joinedLater: false, addTarget: nil,
            holdsCards: false)
        let calendar = FakeCalendar(home: [
            .success(home(.waiting(next: nextMonday, recentDays: []))),
            .success(home(.day(open, next: nil, recentDays: []), at: nextMonday.revealAt)),
        ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        let origin = clock.now
        await root.start()
        await parked.reached()
        // 14:41 UTC on 16 November to noon UTC on 23 November: 6 days, 21 hours and 19 minutes.
        #expect(parked.instants == [origin + .seconds(6 * 86_400 + 21 * 3600 + 19 * 60)])
        let timer = root.homeTimer
        parked.release()
        await timer?.value
        guard case .quiet(let quiet) = root.home else {
            Issue.record("\(root.home)")
            return
        }
        #expect(quiet.day == open)
        await parked.reached(2)
        // And again when that day closes, 18 hours after it opened, by the new answer's clock.
        #expect(parked.instants.count == 2)
        #expect(parked.instants.last == clock.now + .seconds(18 * 3600))
    }

    @Test func theWaitRunsFromTheAnswersServerTimeNotTheDevicesSinceThen() async {
        // The answer arrived a minute ago on the device's continuous clock: a minute less to wait.
        let earlier = ServerClock(serverNow: serverNow, receivedAt: clock.now)
        clock.advance(.seconds(60))
        let calendar = FakeCalendar(home: [
            .success(
                ClubHome(
                    serverClock: earlier, club: kitchen.ref,
                    clubToday: LocalDate(year: 2026, month: 11, day: 16)!,
                    mode: .waiting(next: nextMonday, recentDays: [])))
        ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        let now = clock.now
        await root.start()
        await parked.reached()
        #expect(parked.instants == [now + .seconds(6 * 86_400 + 21 * 3600 + 18 * 60)])
    }

    @Test func anAnswerThatStillSaysTheSameWaitsASecondAtLeast() async {
        // The server's clock in the answer is already at the reveal: the next read is a second
        // on, never at once.
        let calendar = FakeCalendar(home: [
            .success(
                home(.waiting(next: nextMonday, recentDays: []), at: nextMonday.revealAt))
        ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        let now = clock.now
        await root.start()
        await parked.reached()
        #expect(parked.instants == [now + .seconds(1)])
    }

    @Test func aRefreshKeepsWhatShowsUntilItsAnswerComes() async {
        let calendar = FakeCalendar(
            home: [
                .success(home(.waiting(next: nextMonday, recentDays: []))),
                .success(home(.noDays)),
            ], schedule: [.success(proposal(.confirmed))])
        let gate = Gate()
        calendar.duringHome = { read in if read == 2 { await gate.wait() } }
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        let refreshing = Task { await root.refreshHome() }
        await gate.reached()
        #expect(root.home == waiting(nextMonday, past: nil))
        // The read out cancelled the timer it replaces.
        #expect(root.homeTimer == nil)
        gate.open()
        await refreshing.value
        #expect(root.home == .noDays)
    }

    @Test func aRefreshChangesNothingWhereHomeIsntAClubsDays() async {
        let calendar = FakeCalendar(home: [.failure(.network)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        #expect(root.home == .failed(.network))
        await root.refreshHome()
        #expect(root.home == .failed(.network))
        #expect(calendar.calls == ["home club_kitchen"])
    }

    @Test func choosingAnotherClubCancelsTheTimer() async {
        let calendar = FakeCalendar(
            home: [
                .success(home(.waiting(next: nextMonday, recentDays: []))),
                .success(home(.noDays, of: sunday)),
            ], schedule: [.success(proposal(.confirmed))])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen, sunday))]),
            calendar: calendar)
        await root.start()
        await parked.reached()
        let timer = root.homeTimer
        #expect(timer != nil)
        await root.select("club_sunday")
        #expect(timer?.isCancelled == true)
        // Let the old wait end: it reads nothing for a club left behind.
        parked.release()
        await timer?.value
        #expect(
            calendar.calls == ["home club_kitchen", "home club_sunday", "schedule club_sunday"])
        #expect(root.home == .noDays)
    }
}
