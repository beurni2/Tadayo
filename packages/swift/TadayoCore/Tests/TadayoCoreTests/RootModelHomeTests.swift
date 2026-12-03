import Foundation
import Testing

@testable import TadayoCore

/// A `CalendarService` whose Home and schedule answers come from a script, recording every call
/// in order. With no answer left, a read fails as the network would; a choice or a confirmation
/// is refused, since Home makes neither. A read made from a cancelled task fails as the network
/// would too, as the app's transport does (URLSession's `data(for:)` throws, and
/// `TadayoAPIClient` reads a cancellation as `.network`), and is recorded as cancelled.
final class FakeCalendar: CalendarService, @unchecked Sendable {
    private let lock = NSLock()
    private var homeAnswers: [Result<ClubHome, APIFailure>]
    private var scheduleAnswers: [Result<ClubSchedule, APIFailure>]
    private(set) var calls: [String] = []
    private var homeReads = 0
    /// Run inside each read of Home, given which read it is (1 for the first), before it
    /// answers: a slow network, say.
    var duringHome: @Sendable (Int) async -> Void = { _ in }
    /// The day picker's choices' answers, in order; refused once they run out.
    var chooseAnswers: [Result<ScheduleProposal, APIFailure>] = []
    /// The day picker's confirmations' answers, in order; refused once they run out.
    var confirmAnswers: [Result<ScheduleProposal, APIFailure>] = []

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
        let cancelled = Task.isCancelled
        return try lock.withLock { () -> Result<ClubHome, APIFailure> in
            guard !cancelled else {
                calls.append("home \(clubID) cancelled")
                return .failure(.network)
            }
            calls.append("home \(clubID)")
            return next(&homeAnswers)
        }.get()
    }

    func clubSchedule(of clubID: String) async throws(APIFailure) -> ClubSchedule {
        let cancelled = Task.isCancelled
        return try lock.withLock { () -> Result<ClubSchedule, APIFailure> in
            guard !cancelled else {
                calls.append("schedule \(clubID) cancelled")
                return .failure(.network)
            }
            calls.append("schedule \(clubID)")
            return next(&scheduleAnswers)
        }.get()
    }

    func choose(
        _ weekdays: [Weekday], in proposalID: String, expectedVersion: Int, key: IdempotencyKey
    ) async throws(APIFailure) -> ScheduleProposal {
        let answer = lock.withLock { () -> Result<ScheduleProposal, APIFailure> in
            calls.append("choose")
            return chooseAnswers.isEmpty ? .failure(.refused) : chooseAnswers.removeFirst()
        }
        return try answer.get()
    }

    func confirm(
        _ weekdays: [Weekday], in proposalID: String, expectedVersion: Int, key: IdempotencyKey
    ) async throws(APIFailure) -> ScheduleProposal {
        let answer = lock.withLock { () -> Result<ScheduleProposal, APIFailure> in
            calls.append("confirm")
            return confirmAnswers.isEmpty ? .failure(.refused) : confirmAnswers.removeFirst()
        }
        return try answer.get()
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

/// Counts calls from any task, 1 for the first.
final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    func next() -> Int {
        lock.withLock {
            count += 1
            return count
        }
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
        _ accounts: FakeAccounts, calendar: FakeCalendar, clubs: any ClubService = FakeClubs(),
        auth: FakeAuth = FakeAuth(),
        keepRoster: @escaping @MainActor (MemberList, String) -> Void = { _, _ in },
        forgetRoster: @escaping @MainActor () -> Void = {}
    ) -> RootModel {
        RootModel(
            session: SessionManager(
                auth: auth, store: InMemorySessionStore(stored), now: { [start] in start }),
            auth: auth, accounts: accounts, clubs: clubs, calendar: calendar,
            selection: InMemoryClubSelection(), now: { [clock] in clock.now },
            sleep: { [parked] in await parked.sleep(until: $0) }, keepRoster: keepRoster,
            forgetRoster: forgetRoster)
    }

    /// No-days Home for `club` (Kitchen table unless named), with its newest past day, if any.
    func noDays(of club: ClubSummary? = nil, past: Occurrence? = nil) -> RootModel.Home {
        .noDays(clubDays(club, past: past))
    }

    /// No-days Home asking the caller to choose their two days in `proposal(.choosing)`, which
    /// it keeps for the day picker, with no past day: handoff 12's `pastDayCard.scope` names
    /// no-days Home, whose frame 7 has no own choice, so this Home waits for the next brief
    /// (`docs/design/handoff-7/ios-lane-needs.md`, item 88).
    var choosing: RootModel.Home {
        .confirmDays(
            RootModel.ChoosingHome(club: kitchen.ref, proposal: proposal(.choosing).proposal!))
    }

    func clubDays(_ club: ClubSummary?, past: Occurrence?) -> RootModel.ClubDaysHome {
        RootModel.ClubDaysHome(
            serverClock: ServerClock(serverNow: serverNow, receivedAt: clock.now),
            club: (club ?? kitchen).ref, pastDay: past)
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

    @Test func aPausedClubsOwnDayOpenWithNothingAddedIsQuietAndSaysSo() async {
        // Handoff 12's `home.pausedOwn`: the own day wins over the paused Home until it closes,
        // with "New days are paused." below its actions. Paused by the list, as the waiting
        // card's note is.
        let paused = summary("club_kitchen", "Kitchen table", .paused)
        let open = ClubHome.OpenDay(
            occurrence: day("occ_mon16", "Ben", "2026-11-16", .open), isStar: true,
            joinedLater: false, addTarget: nil, holdsCards: false)
        let calendar = FakeCalendar(home: [
            .success(home(.day(open, next: nil, recentDays: [])))
        ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(paused))]),
            calendar: calendar)
        await root.start()
        #expect(
            root.home
                == .quiet(
                    RootModel.QuietHome(
                        serverClock: ServerClock(serverNow: serverNow, receivedAt: clock.now),
                        club: kitchen.ref, day: open, next: nil, paused: true)))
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
                                club: kitchen.ref, day: open, next: tomorrow, paused: false)))
            }
        }
    }

    @Test func anEmptyPageForAMemberWhoJoinedLaterIsntCalledQuiet() async {
        // Drops added before Ben joined aren't his to see (spec 07, T15): "Nothing added for
        // this day." could be untrue, so the day keeps FQ90's form until B4 and B5 build
        // H01-first-drop and R01-joined-later.
        let today = day("occ_mon16", "Debby", "2026-11-16", .open)
        let open = ClubHome.OpenDay(
            occurrence: today, isStar: false, joinedLater: true, addTarget: nil,
            holdsCards: false)
        let calendar = FakeCalendar(home: [
            .success(home(.day(open, next: nil, recentDays: [])))
        ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        #expect(root.home == .notInThisBuild)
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
            (proposal(.choosing), choosing),
            (proposal(.confirmed), noDays()),
            (proposal(.choosing, state: .applied), noDays()),
            (proposal(.choosing, state: .superseded), noDays()),
            (
                ClubSchedule(
                    week: ClubWeek(
                        serverClock: ServerClock(serverNow: serverNow, receivedAt: clock.now),
                        club: kitchen.ref, assignments: []), proposal: nil), noDays()
            ),
        ] {
            let calendar = FakeCalendar(
                home: [.success(home(.noDays(recentDays: [])))], schedule: [.success(schedule)])
            let root = root(
                FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
                calendar: calendar)
            await root.start()
            #expect(root.home == shown)
            #expect(calendar.calls == ["home club_kitchen", "schedule club_kitchen"])
            #expect(root.homeTimer == nil)
        }
    }

    @Test func noDaysHomeCarriesTheNewestPastDayAndAHomeThatAsksToChooseNone() async {
        // #164's `recent_days`, newest first: no-days Home carries the first (handoff 12's
        // `home.pastDayCard.scope`), and none when the server sends none; the Home that asks the
        // caller to choose carries none until the next brief says where (needs list, item 88).
        for (schedule, recent, shown) in [
            (proposal(.confirmed), [lastFriday, lastThursday], noDays(past: lastFriday)),
            (proposal(.choosing), [lastFriday, lastThursday], choosing),
            (proposal(.confirmed), [], noDays()),
            (proposal(.choosing), [], choosing),
        ] {
            let calendar = FakeCalendar(
                home: [.success(home(.noDays(recentDays: recent)))],
                schedule: [.success(schedule)])
            let root = root(
                FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
                calendar: calendar)
            await root.start()
            #expect(root.home == shown)
            #expect(root.homeTimer == nil)
        }
    }

    @Test func aScheduleReadThatFailsFailsHomeAndRetryReadsBothAgain() async {
        let calendar = FakeCalendar(
            home: [
                .success(home(.noDays(recentDays: []))), .success(home(.noDays(recentDays: []))),
            ],
            schedule: [.failure(.network), .success(proposal(.choosing))])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        #expect(root.home == .failed(.network))
        await root.loadHome()
        #expect(root.home == choosing)
        #expect(calendar.calls.count == 4)
    }

    // MARK: The day picker (`docs/plans/ios-b2-choose-days.md` section 1)

    /// The schedule of Kitchen table's no-days Home, its open proposal `first_days` as Ben, who
    /// still chooses.
    var firstDays: ClubSchedule { Days.schedule(Days.firstDays, of: kitchen.ref) }

    @Test func theDayPickerOpensOnTheProposalHomeReadWithNoReadOfItsOwn() async {
        let calendar = FakeCalendar(
            home: [.success(home(.noDays(recentDays: [])))], schedule: [.success(firstDays)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        #expect(
            root.home == .confirmDays(.init(club: kitchen.ref, proposal: Days.firstDays)))
        let picker = root.dayPicker()
        #expect(picker?.club == kitchen.ref)
        #expect(picker?.proposal == Days.firstDays)
        #expect(picker?.viewerName == "Ben")
        #expect(picker?.phase == .choosing)
        #expect(calendar.calls == ["home club_kitchen", "schedule club_kitchen"])
    }

    @Test func aPickerWithSomethingToSettleOrALaterAnswerOpensAgainAndOtherwiseANewOne() async {
        let another = Days.proposal(Days.firstDays.slots, id: "spr_sp_2")
        let calendar = FakeCalendar(
            home: Array(repeating: .success(home(.noDays(recentDays: []))), count: 3),
            schedule: [
                .success(firstDays), .success(firstDays),
                .success(Days.schedule(another, of: kitchen.ref)),
            ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        // A choice the server may have carried out: the same picker opens again, so its key is
        // settled before anything else is sent (T19).
        calendar.chooseAnswers = [.failure(.unavailable)]
        let first = root.dayPicker()
        await first?.choose(.friday)
        #expect(first?.isSettled == false)
        #expect(root.dayPicker() === first)
        // Settled, with a later answer than Home's read, at the same version (a choice never
        // moves it, T33): that picker still, not one on Home's older proposal.
        calendar.chooseAnswers = [.success(Days.firstDaysBensFriday)]
        await first?.choose(.friday)
        #expect(first?.isSettled == true)
        #expect(first?.proposal == Days.firstDaysBensFriday)
        #expect(root.dayPicker() === first)
        // Once Home has read again after that answer: a new picker on what Home read.
        await root.refreshHome()
        let second = root.dayPicker()
        #expect(second !== first)
        #expect(second?.proposal == Days.firstDays)
        // One answer to it since Home's read, as many as the earlier picker had then: still this
        // one, whose answers Home hasn't seen.
        calendar.chooseAnswers = [.success(Days.firstDaysBensFriday)]
        await second?.choose(.friday)
        #expect(root.dayPicker() === second)
        // Home now on another proposal: a new picker on it, whatever the last one held.
        calendar.chooseAnswers = [.failure(.unavailable)]
        await second?.choose(.monday)
        #expect(second?.isSettled == false)
        await root.refreshHome()
        let third = root.dayPicker()
        #expect(third !== second)
        #expect(third?.proposal == another)
        #expect(
            calendar.calls == [
                "home club_kitchen", "schedule club_kitchen", "choose", "choose",
                "home club_kitchen", "schedule club_kitchen", "choose", "choose",
                "home club_kitchen", "schedule club_kitchen",
            ])
    }

    @Test func aPickerAnswerThatLandsWhileHomeReadsOpensAgain() async {
        // Home's read may have read the schedule before Friday was chosen, so Home knows less
        // than the picker: what Home saw is taken as its read starts, not as it lands.
        let calendar = FakeCalendar(
            home: Array(repeating: .success(home(.noDays(recentDays: []))), count: 2),
            schedule: [.success(firstDays), .success(firstDays)])
        let gate = Gate()
        calendar.duringHome = { read in if read == 2 { await gate.wait() } }
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        let picker = root.dayPicker()
        let refreshing = Task { await root.refreshHome() }
        await gate.reached()
        calendar.chooseAnswers = [.success(Days.firstDaysBensFriday)]
        await picker?.choose(.friday)
        gate.open()
        await refreshing.value
        #expect(root.home == .confirmDays(.init(club: kitchen.ref, proposal: Days.firstDays)))
        #expect(root.dayPicker() === picker)
        #expect(picker?.proposal == Days.firstDaysBensFriday)
        #expect(
            calendar.calls == [
                "home club_kitchen", "schedule club_kitchen", "choose", "home club_kitchen",
                "schedule club_kitchen",
            ])
    }

    @Test func eachClubKeepsItsPickerSoAnotherClubsNeverDropsACommandToSettle() async {
        let sundays = Days.proposal(Days.firstDays.slots, id: "spr_su_1")
        let calendar = FakeCalendar(
            home: [
                .success(home(.noDays(recentDays: []))),
                .success(home(.noDays(recentDays: []), of: sunday)),
                .success(home(.noDays(recentDays: []))),
            ],
            schedule: [
                .success(firstDays), .success(Days.schedule(sundays, of: sunday.ref)),
                .success(firstDays),
            ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen, sunday))]),
            calendar: calendar)
        await root.start()
        // Kitchen table's choice may have gone through: its key stays with it.
        calendar.chooseAnswers = [.failure(.unavailable)]
        let kitchens = root.dayPicker()
        await kitchens?.choose(.friday)
        #expect(kitchens?.isSettled == false)
        // Sunday people's picker opened meanwhile, then Kitchen table's again: the same one,
        // so the kept choice is settled before anything else is sent there (T19).
        await root.select("club_sunday")
        let sundayPicker = root.dayPicker()
        #expect(sundayPicker?.club == sunday.ref)
        await root.select("club_kitchen")
        #expect(root.dayPicker() === kitchens)
        #expect(
            calendar.calls == [
                "home club_kitchen", "schedule club_kitchen", "choose", "home club_sunday",
                "schedule club_sunday", "home club_kitchen", "schedule club_kitchen",
            ])
    }

    @Test func leaveSignInForgetsTheDayPickers() async {
        let calendar = FakeCalendar(
            home: [.success(home(.noDays(recentDays: [])))], schedule: [.success(firstDays)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        weak var picker = root.dayPicker()
        #expect(picker != nil)
        await root.leave()
        // Nothing of the account stays in memory, a key still to settle included (T11).
        #expect(picker == nil)
    }

    @Test func aReceiptOpensAgainWhileHomeHasntReadSince() async {
        let calendar = FakeCalendar(
            home: [.success(home(.noDays(recentDays: [])))], schedule: [.success(firstDays)])
        calendar.confirmAnswers = [.success(Days.firstDaysBenConfirmed)]
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        let picker = root.dayPicker()
        await picker?.confirm()
        #expect(picker?.phase == .receipt)
        // Home's read again fails, so it still says Choose your day: the receipt, never the
        // choices again (handoff 12).
        await root.refreshHome()
        #expect(root.home == .confirmDays(.init(club: kitchen.ref, proposal: Days.firstDays)))
        #expect(root.dayPicker() === picker)
        #expect(
            calendar.calls == [
                "home club_kitchen", "schedule club_kitchen", "confirm",
                "home club_kitchen",
            ])
    }

    @Test func noDayPickerWhileHomeAsksForNoDays() async {
        let calendar = FakeCalendar(
            home: [.success(home(.noDays(recentDays: [])))],
            schedule: [.success(proposal(.confirmed))])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        #expect(root.dayPicker() == nil)
        await root.start()
        #expect(root.home == noDays())
        #expect(root.dayPicker() == nil)
    }

    @Test func theDayPickersAnswersStopCountingOnceAnotherClubIsSelected() async {
        let calendar = FakeCalendar(
            home: [
                .success(home(.noDays(recentDays: []))),
                .success(home(.noDays(recentDays: []), of: sunday)),
            ],
            schedule: [.success(firstDays), .success(proposal(.confirmed))])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen, sunday))]),
            calendar: calendar)
        await root.start()
        let picker = root.dayPicker()
        await root.select("club_sunday")
        // Its choice is refused by the fake, and the refusal counts for nothing now: no read.
        await picker?.choose(.friday)
        #expect(
            calendar.calls == [
                "home club_kitchen", "schedule club_kitchen", "home club_sunday",
                "schedule club_sunday", "choose",
            ])
        #expect(picker?.proposal == Days.firstDays)
        #expect(picker?.line == nil)
    }

    @Test func theDayPickersEndedSessionEndsTheSession() async {
        let calendar = FakeCalendar(
            home: [.success(home(.noDays(recentDays: [])))],
            schedule: [.success(firstDays), .failure(.signedOut)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        let picker = root.dayPicker()
        // Refused by the fake, then the schedule read again answers signed out.
        await picker?.choose(.friday)
        #expect(picker?.phase == .closed)
        #expect(root.route == .signIn)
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
                .failure(.notFound), .success(home(.noDays(recentDays: []), of: sunday)),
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
        #expect(root.home == noDays(of: sunday))
    }

    @Test func aLostClubStaysLostWhenTheListFailsAndRetryReadsIt() async {
        // Retry after the list failed reads it again, and the club still isn't in it: lost, as
        // before, never another club put in its place (handoff 6's `deniedHeader.selectedId`).
        let accounts = FakeAccounts(
            me: [.success(ben)],
            clubs: [.success(list(kitchen, sunday)), .failure(.network), .success(list(sunday))])
        let calendar = FakeCalendar(home: [.failure(.notFound)])
        let root = root(accounts, calendar: calendar)
        await root.start()
        #expect(root.clubs == .failed(.network))
        await root.retry()
        #expect(root.home == .lost)
        #expect(root.selectedClubID == nil)
        #expect(calendar.calls == ["home club_kitchen"])
    }

    @Test func aClubChosenAfterALostOneIsTheOneTheNextListReadKeeps() async {
        let accounts = FakeAccounts(
            me: [.success(ben)],
            clubs: [
                .success(list(kitchen, sunday)), .success(list(sunday)), .success(list(sunday)),
            ])
        let calendar = FakeCalendar(
            home: [
                .failure(.notFound), .success(home(.noDays(recentDays: []), of: sunday)),
                .success(home(.noDays(recentDays: []), of: sunday)),
            ], schedule: [.success(proposal(.confirmed)), .success(proposal(.confirmed))])
        let root = root(accounts, calendar: calendar)
        await root.start()
        #expect(root.home == .lost)
        await root.select("club_sunday")
        await root.loadClubs()
        #expect(root.selectedClubID == "club_sunday")
        #expect(root.home == noDays(of: sunday))
    }

    @Test func aClubMadeWhileALostOneShowsIsTheOneTheTabsShow() async {
        // Making a club is a choice: the list read after it shows the new club, not the lost one
        // again.
        let garden = summary("club_garden", "Garden", .proposed)
        let made = ClubDetail(
            serverClock: ServerClock(serverNow: serverNow, receivedAt: clock.now), club: garden,
            rosterVersion: 0, canPropose: true, openRevisionID: nil)
        let clubs = FakeClubs(club: [.success(made)], create: [.success(made)])
        let accounts = FakeAccounts(
            me: [.success(ben)],
            clubs: [
                .success(list(kitchen, sunday)), .success(list(sunday)),
                .success(list(sunday, garden)),
            ])
        let root = root(
            accounts, calendar: FakeCalendar(home: [.failure(.notFound)]), clubs: clubs)
        await root.start()
        #expect(root.home == .lost)
        let create = root.createClub()
        create?.name = "Garden"
        await create?.create()
        #expect(root.selectedClubID == "club_garden")
        #expect(root.home == .awaiting(review: false))
    }

    @Test func aClubJoinedWhileALostOneShowsIsTheOneHomeOpensOn() async {
        // Joining a club is a choice too: Home opens on it, and the invitation closes.
        let garden = summary("club_garden", "Garden", .active)
        let clubs = ScriptedClubs()
        clubs.previewAnswers = [.success(.joined(garden.ref))]
        let accounts = FakeAccounts(
            me: [.success(ben)],
            clubs: [
                .success(list(kitchen, sunday)), .success(list(sunday)),
                .success(list(sunday, garden)),
            ])
        let calendar = FakeCalendar(
            home: [.failure(.notFound), .success(home(.noDays(recentDays: []), of: garden))],
            schedule: [.success(proposal(.confirmed))])
        let root = root(accounts, calendar: calendar, clubs: clubs)
        await root.start()
        #expect(root.home == .lost)
        await root.open(Kitchen.token(1))
        #expect(root.invitation == nil)
        #expect(root.selectedClubID == "club_garden")
        #expect(root.home == noDays(of: garden))
        #expect(
            calendar.calls == ["home club_kitchen", "home club_garden", "schedule club_garden"])
    }

    @Test func aLostClubTheListHoldsAgainIsReadAndNoLongerKeptLost() async {
        // Retry after the list failed finds Kitchen table listed again: its Home is read. From
        // then on it isn't the lost club: a later list that doesn't hold it gives way to the
        // first club, as B1 does, rather than the lost screen.
        let accounts = FakeAccounts(
            me: [.success(ben)],
            clubs: [
                .success(list(kitchen, sunday)), .failure(.network),
                .success(list(kitchen, sunday)),
                .success(list(sunday)),
            ])
        let calendar = FakeCalendar(
            home: [
                .failure(.notFound), .success(home(.noDays(recentDays: []))),
                .success(home(.noDays(recentDays: []), of: sunday)),
            ], schedule: [.success(proposal(.confirmed)), .success(proposal(.confirmed))])
        let root = root(accounts, calendar: calendar)
        await root.start()
        #expect(root.clubs == .failed(.network))
        await root.retry()
        #expect(root.selectedClubID == "club_kitchen")
        #expect(root.home == noDays())
        await root.loadClubs()
        #expect(root.selectedClubID == "club_sunday")
        #expect(root.home == noDays(of: sunday))
    }

    @Test func aClubListedAgainWhoseHomeStillAnswersNotFoundIsLostOnHomesRetry() async {
        // The list and Home disagree: the list holds Kitchen table again, its Home still answers
        // not found, and Home fails. Home's Retry reads Home again, then the list, losing it:
        // lost, never another club in its place.
        let accounts = FakeAccounts(
            me: [.success(ben)],
            clubs: [
                .success(list(kitchen, sunday)), .failure(.network),
                .success(list(kitchen, sunday)),
                .success(list(sunday)),
            ])
        let calendar = FakeCalendar(home: [
            .failure(.notFound), .failure(.notFound), .failure(.notFound),
        ])
        let root = root(accounts, calendar: calendar)
        await root.start()
        await root.retry()
        #expect(root.home == .failed(.other))
        await root.loadHome()
        #expect(root.home == .lost)
        #expect(root.selectedClubID == nil)
        #expect(calendar.calls == ["home club_kitchen", "home club_kitchen", "home club_kitchen"])
    }

    @Test func aLostClubIsForgottenWhenNoClubIsLeft() async {
        // The list holds no club at all: the no-club root. A club listed later, joined after
        // Back, say, is shown, never the lost screen for the club before.
        let accounts = FakeAccounts(
            me: [.success(ben)],
            clubs: [.success(list(kitchen)), .success(list()), .success(list(sunday))])
        let calendar = FakeCalendar(
            home: [.failure(.notFound), .success(home(.noDays(recentDays: []), of: sunday))],
            schedule: [.success(proposal(.confirmed))])
        let root = root(accounts, calendar: calendar)
        await root.start()
        #expect(root.clubs == .noClub)
        await root.loadClubs()
        #expect(root.selectedClubID == "club_sunday")
        #expect(root.home == noDays(of: sunday))
    }

    @Test func aLostClubIsForgottenWithTheSession() async throws {
        // Leave sign-in, then sign in again: a list that doesn't hold Kitchen table selects as B1
        // does, never the lost screen from the session before (T11).
        let accounts = FakeAccounts(
            me: [.success(ben), .success(ben)],
            clubs: [
                .success(list(kitchen, sunday)), .success(list(sunday)), .success(list(sunday)),
            ])
        let calendar = FakeCalendar(
            home: [.failure(.notFound), .success(home(.noDays(recentDays: []), of: sunday))],
            schedule: [.success(proposal(.confirmed))])
        let root = root(
            accounts, calendar: calendar, auth: FakeAuth(verify: [.success(stored)]))
        await root.start()
        #expect(root.home == .lost)
        await root.leave()
        let signIn = try #require(root.signIn)
        signIn.email = "ben@example.com"
        await signIn.sendCode()
        signIn.code = "529614"
        await signIn.verify()
        #expect(root.route == .tabs)
        #expect(root.selectedClubID == "club_sunday")
        #expect(root.home == noDays(of: sunday))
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
                .success(home(.noDays(recentDays: []), of: sunday)),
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
        #expect(root.home == noDays(of: sunday))
        gate.open()
        await started.value
        #expect(root.selectedClubID == "club_sunday")
        #expect(root.home == noDays(of: sunday))
        #expect(root.homeTimer == nil)
    }

    @Test func aHomeAnswerFromBeforeAListReadIsDropped() async {
        let today = day("occ_mon16", "Ben", "2026-11-16", .open)
        let open = ClubHome.OpenDay(
            occurrence: today, isStar: true, joinedLater: false, addTarget: nil,
            holdsCards: false)
        let calendar = FakeCalendar(home: [
            .success(home(.waiting(next: nextMonday, recentDays: []))),
            .success(home(.day(open, next: nil, recentDays: []))),
        ])
        let gate = Gate()
        calendar.duringHome = { read in if read == 2 { await gate.wait() } }
        let root = root(
            FakeAccounts(
                me: [.success(ben)], clubs: [.success(list(kitchen)), .failure(.network)]),
            calendar: calendar)
        await root.start()
        let refreshing = Task { await root.refreshHome() }
        await gate.reached()
        // Retry, or a club made or joined, reads the list again while the refresh is out.
        await root.loadClubs()
        gate.open()
        await refreshing.value
        #expect(root.clubs == .failed(.network))
        #expect(root.home == .loading)
        #expect(root.homeTimer == nil)
    }

    @Test func aListAnswerOvertakenByALaterReadIsDropped() async {
        let accounts = FakeAccounts(
            me: [.success(ben)],
            clubs: [
                .success(list(kitchen, sunday)),
                // The later read's answer, then the earlier one's, held until after it.
                .success(list(kitchen)), .success(list(sunday)),
            ])
        let calendar = FakeCalendar(
            home: [
                .success(home(.noDays(recentDays: []))), .success(home(.noDays(recentDays: []))),
            ],
            schedule: [.success(proposal(.confirmed)), .success(proposal(.confirmed))])
        let root = root(accounts, calendar: calendar)
        await root.start()
        #expect(root.selectedClubID == "club_kitchen")
        let gate = Gate()
        let reads = Counter()
        accounts.duringClubs = { if reads.next() == 1 { await gate.wait() } }
        let earlier = Task { await root.loadClubs() }
        await gate.reached()
        await root.loadClubs()
        #expect(root.selectedClubID == "club_kitchen")
        gate.open()
        await earlier.value
        // The earlier read's list, without Kitchen table, changes nothing.
        #expect(root.selectedClubID == "club_kitchen")
        #expect(root.home == noDays())
        #expect(
            calendar.calls == [
                "home club_kitchen", "schedule club_kitchen", "home club_kitchen",
                "schedule club_kitchen",
            ])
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
        // The read the timer starts isn't cancelled by it: a cancelled read fails on a phone.
        #expect(calendar.calls == ["home club_kitchen", "home club_kitchen"])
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
                .success(home(.noDays(recentDays: []))),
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
        #expect(root.home == noDays())
    }

    @Test func aRefreshThatFailsKeepsAHomeStillTrueAndItsReadAtTheOpening() async {
        let calendar = FakeCalendar(home: [
            .success(home(.waiting(next: nextMonday, recentDays: []))),
            .failure(.network),
        ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        let origin = clock.now
        await root.start()
        await parked.reached()
        #expect(root.home == waiting(nextMonday, past: nil))
        clock.advance(.seconds(60))
        await root.refreshHome()
        // The waiting card is true until the day opens: it stays, and Home is still read then.
        #expect(
            root.home
                == .waiting(
                    RootModel.WaitingHome(
                        serverClock: ServerClock(
                            serverNow: serverNow, receivedAt: origin),
                        club: kitchen.ref, clubToday: LocalDate(year: 2026, month: 11, day: 16)!,
                        next: nextMonday, pastDay: nil, paused: false)))
        #expect(root.homeTimer != nil)
        await parked.reached(2)
        let opening = origin + .seconds(6 * 86_400 + 21 * 3600 + 19 * 60)
        #expect(parked.instants == [opening, opening])
    }

    @Test func aRefreshThatFailsKeepsAHomeWithNoInstantOfItsOwn() async {
        let paused = summary("club_kitchen", "Kitchen table", .paused)
        let calendar = FakeCalendar(home: [
            .success(home(.paused(recentDays: []))), .failure(.refused),
        ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(paused))]),
            calendar: calendar)
        await root.start()
        await root.refreshHome()
        #expect(root.home == .paused)
        #expect(root.homeTimer == nil)
    }

    @Test func aRefreshWhoseHomeSaysNoDaysKeepsNoWaitingCardWhenTheScheduleFails() async {
        // The server has just said there's no day: the waiting card is no longer true, though
        // its day hasn't opened, so the failure shows, with Retry (T49).
        let calendar = FakeCalendar(home: [
            .success(home(.waiting(next: nextMonday, recentDays: []))),
            .success(home(.noDays(recentDays: []))),
        ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        await parked.reached()
        await root.refreshHome()
        #expect(root.home == .failed(.network))
        #expect(root.homeTimer == nil)
        #expect(
            calendar.calls == ["home club_kitchen", "home club_kitchen", "schedule club_kitchen"])
    }

    @Test func aRefreshWhoseHomeSaysNoDaysAgainKeepsAHomeWithNoDay() async {
        // Home agrees there's still no day; only whether the caller still chooses went
        // unanswered: what shows stays, until an answer says otherwise.
        for (state, shown) in [
            (ScheduleProposal.MyState.confirmed, noDays()),
            (.choosing, choosing),
        ] {
            let calendar = FakeCalendar(
                home: [
                    .success(home(.noDays(recentDays: []))),
                    .success(home(.noDays(recentDays: []))),
                ],
                schedule: [.success(proposal(state)), .failure(.network)])
            let root = root(
                FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
                calendar: calendar)
            await root.start()
            #expect(root.home == shown)
            await root.refreshHome()
            #expect(root.home == shown)
            #expect(root.homeTimer == nil)
        }
    }

    @Test func aRefreshWhoseHomeSaysNoDaysAgainShowsItsNewPastDayWhenTheScheduleFails() async {
        // The past day shown is the newest answer's, even when the schedule read after it fails:
        // a day the server no longer sends (its drops removed, say) never stays on the card (T24,
        // T49; `handoff12.home.pastDayCard.empty`). Whether the caller chooses went unanswered,
        // so the Home stays no-days.
        let calendar = FakeCalendar(
            home: [
                .success(home(.noDays(recentDays: [lastFriday, lastThursday]))),
                .success(home(.noDays(recentDays: [lastThursday]))),
                .success(home(.noDays(recentDays: []))),
            ],
            schedule: [.success(proposal(.confirmed)), .failure(.network), .failure(.network)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        #expect(root.home == noDays(past: lastFriday))
        await root.refreshHome()
        #expect(root.home == noDays(past: lastThursday))
        await root.refreshHome()
        #expect(root.home == noDays())
        #expect(root.homeTimer == nil)
    }

    @Test func aRefreshThatFailsKeepsAQuietDayUntilItCloses() async {
        // Ben's own Monday, open with nothing added: a refresh that fails keeps it, with its read
        // at the close; after the close, a failed read says so.
        let today = day("occ_mon16", "Ben", "2026-11-16", .open)
        let open = ClubHome.OpenDay(
            occurrence: today, isStar: true, joinedLater: false, addTarget: nil,
            holdsCards: false)
        let calendar = FakeCalendar(home: [
            .success(home(.day(open, next: nil, recentDays: []))), .failure(.network),
            .failure(.network),
        ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        guard case .quiet = root.home else {
            Issue.record("\(root.home)")
            return
        }
        let shown = root.home
        await root.refreshHome()
        #expect(root.home == shown)
        #expect(root.homeTimer != nil)
        // The close is 1 AM, 06:00 UTC on 17 November: 15 h 19 min after the answer's server time.
        clock.advance(.seconds(15 * 3600 + 19 * 60 + 1))
        await root.refreshHome()
        #expect(root.home == .failed(.network))
        #expect(root.homeTimer == nil)
    }

    @Test func aReadAtTheOpeningThatFailsSaysSoAndAsksNoMore() async {
        let calendar = FakeCalendar(home: [
            .success(home(.waiting(next: nextMonday, recentDays: []))),
            .failure(.network),
        ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        await parked.reached()
        let timer = root.homeTimer
        // The day has opened: the waiting card is no longer true, so the failure shows, with
        // Retry, and nothing is asked again on its own.
        clock.advance(.seconds(6 * 86_400 + 21 * 3600 + 19 * 60))
        parked.release()
        await timer?.value
        #expect(root.home == .failed(.network))
        #expect(root.homeTimer == nil)
        #expect(parked.instants.count == 1)
        #expect(calendar.calls == ["home club_kitchen", "home club_kitchen"])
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
                .success(home(.noDays(recentDays: []), of: sunday)),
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
        #expect(root.home == noDays(of: sunday))
    }
}
