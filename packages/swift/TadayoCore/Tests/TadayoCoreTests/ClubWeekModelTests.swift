import Foundation
import Testing

@testable import TadayoCore

/// The club's week and its local times (`docs/plans/ios-b2-club-week.md`, sections 2 and 5):
/// what the week's rows say from `current` with and without an open proposal, what the sheet's
/// blocks hold in both zones and across a date line, and how the two reads load, fail and count.
enum Week {
    static let sunday = Days.sunday(as: "ben")
    static let received = ContinuousClock.now
    /// Thursday 5 November 2026, 9:41 AM in New York (`G05-schedule-choose-own`'s moment).
    static let now = ISO8601DateFormatter().date(from: "2026-11-05T14:41:00Z")!
    static let clock = ServerClock(serverNow: now, receivedAt: received)

    static func week(_ days: [(Person, [Weekday])], of club: ClubRef = sunday) -> ClubWeek {
        ClubWeek(
            serverClock: clock, club: club,
            assignments: days.flatMap { person, weekdays in
                weekdays.map { WeekdayAssignment(weekday: $0, person: person) }
            })
    }

    /// The book's week: Ben Monday, Maya Tuesday, Alex Wednesday, Sam Thursday, Debby Friday,
    /// Nina Saturday (`G05-schedule`).
    static let booksWeek = week([
        (Days.ben, [.monday]), (Days.maya, [.tuesday]), (Days.alex, [.wednesday]),
        (Days.sam, [.thursday]), (Days.debby, [.friday]), (Days.nina, [.saturday]),
    ])

    /// `G05-schedule-choose-own`'s week in force: Maya, Alex, Sam and Nina confirmed.
    static let firstDaysWeek = week([
        (Days.maya, [.tuesday]), (Days.alex, [.wednesday]), (Days.sam, [.thursday]),
        (Days.nina, [.saturday]),
    ])

    static func schedule(_ week: ClubWeek, _ proposal: ScheduleProposal? = nil) -> ClubSchedule {
        ClubSchedule(week: week, proposal: proposal)
    }

    static func summary(_ state: ClubState = .active, club: ClubRef = sunday) -> ClubSummary {
        ClubSummary(
            ref: club, state: state, memberCount: state == .paused ? 1 : 6, openDay: nil,
            nextDay: nil)
    }

    /// An occurrence of Sunday people's on `date` (yyyy-MM-dd): 7 AM in New York, noon UTC in
    /// November, to 1 AM the next morning.
    static func day(_ star: Person, _ date: String, open: Bool = false) -> Occurrence {
        let noon = ISO8601DateFormatter().date(from: "\(date)T12:00:00Z")!
        return Occurrence(
            id: "occ_\(star.displayName.lowercased())_\(date)", clubID: sunday.id, star: star,
            localDate: LocalDate(iso: date)!, revealAt: noon,
            closeAt: noon.addingTimeInterval(18 * 3600), phase: open ? .open : .collecting)
    }

    static func member(_ person: Person, _ position: Int, next: Occurrence?) -> Member {
        Member(person: person, position: position, cover: nil, nextDay: next, nextUp: false)
    }

    /// The roster in its order, each with their next day (FQ79's dates: Nina Saturday 7, Ben
    /// Monday 9, Maya Tuesday 10, Alex Wednesday 11, Sam Thursday 12, Debby Friday 13 November).
    static func members(debby: Occurrence? = day(Days.debby, "2026-11-13")) -> MemberList {
        MemberList(
            serverClock: clock, club: sunday,
            members: [
                member(Days.ben, 1, next: day(Days.ben, "2026-11-09")),
                member(Days.maya, 2, next: day(Days.maya, "2026-11-10")),
                member(Days.alex, 3, next: day(Days.alex, "2026-11-11")),
                member(Days.sam, 4, next: day(Days.sam, "2026-11-12")),
                member(Days.debby, 5, next: debby),
                member(Days.nina, 6, next: day(Days.nina, "2026-11-07")),
            ],
            openRevision: nil)
    }

    static func detail(open: Occurrence? = nil, state: ClubState = .active) -> ClubDetail {
        ClubDetail(
            serverClock: clock,
            club: ClubSummary(
                ref: sunday, state: state, memberCount: 6, openDay: open, nextDay: nil),
            rosterVersion: 3, canPropose: false, openRevisionID: nil)
    }

    static let newYork = TimeZone(identifier: "America/New_York")!
    static let london = TimeZone(identifier: "Europe/London")!
}

// MARK: The week's rows

@Suite struct ClubWeekShownTests {
    typealias Row = ClubWeekShown.Row

    func names(_ shown: ClubWeekShown) -> [String] {
        shown.rows.map { row in
            switch row.kind {
            case .member(let person, let isViewer):
                isViewer ? "\(person.displayName) · You" : person.displayName
            case .contested: "Contested"
            case .empty: "-"
            }
        }
    }

    @Test func theWeekInForceNamesEachMembersDayAndTheViewersAsTheirs() {
        let shown = ClubWeekShown(Week.schedule(Week.booksWeek), state: .active)
        #expect(shown.club == Week.sunday)
        #expect(shown.rows.map(\.weekday) == Array(Weekday.allCases))
        #expect(names(shown) == ["Ben · You", "Maya", "Alex", "Sam", "Debby", "Nina"])
        // With no open proposal, nothing to choose or reopen.
        #expect(shown.chooseOwn == nil)
        #expect(shown.proposal == nil)
        #expect(shown.rows.allSatisfy { !$0.opensPicker })
        #expect(shown.paused == false)
    }

    @Test func inTheFirstDaysTheViewerChoosesAndNoUnconfirmedDayIsNamed() {
        // `G05-schedule-choose-own`: Ben's proposed Monday and Debby's held Friday, neither
        // confirmed, read "No reveal scheduled" with no name (handoff 12's `firstDays`).
        let shown = ClubWeekShown(Week.schedule(Week.firstDaysWeek, Days.firstDays), state: .active)
        #expect(names(shown) == ["-", "Maya", "Alex", "Sam", "-", "Nina"])
        #expect(shown.chooseOwn == .one)
        #expect(shown.proposal == Days.firstDays)
        #expect(shown.rows.allSatisfy { !$0.opensPicker })
    }

    @Test func aContestedDayNobodyHoldsInTheWeekSaysSoWithNoNames() {
        // Ben holds Friday with Alex and Debby (`clash`), or sees it held by others
        // (`no_reveal`): "Contested", with no names or count (FQ46).
        for proposal in [Days.conflictThree, Days.conflictThreeHolding(.monday)] {
            let shown = ClubWeekShown(Week.schedule(Week.week([]), proposal), state: .active)
            #expect(names(shown) == ["-", "-", "-", "-", "Contested", "-"])
        }
        // A day the week in force names keeps its name, whatever the proposal says of it (a
        // restarted club's first days: FQ124).
        let earlier = Week.week([(Days.debby, [.friday])])
        let shown = ClubWeekShown(Week.schedule(earlier, Days.conflictThree), state: .active)
        #expect(names(shown) == ["-", "-", "-", "-", "Debby", "-"])
    }

    @Test func onceConfirmedTheViewersOwnRowReopensThePickerAndNoOtherDoes() {
        let week = Week.week([
            (Days.ben, [.monday]), (Days.maya, [.tuesday]), (Days.alex, [.wednesday]),
            (Days.sam, [.thursday]), (Days.nina, [.saturday]),
        ])
        let shown = ClubWeekShown(Week.schedule(week, Days.firstDaysBenConfirmed), state: .active)
        #expect(names(shown) == ["Ben · You", "Maya", "Alex", "Sam", "-", "Nina"])
        #expect(shown.chooseOwn == nil)
        #expect(shown.rows.filter(\.opensPicker).map(\.weekday) == [.monday])
        // Confirmed, but not in the week in force yet (it can trail: `CurrentSchedule`): no row
        // to open it from.
        let trailing = ClubWeekShown(
            Week.schedule(Week.firstDaysWeek, Days.firstDaysBenConfirmed), state: .active)
        #expect(trailing.rows.allSatisfy { !$0.opensPicker })
        #expect(trailing.proposal == Days.firstDaysBenConfirmed)
        // A restarted club's first days (FQ124): the earlier week in force gives Ben Wednesday,
        // and he has confirmed Monday. Only a day the proposal holds as his opens the picker,
        // so no row says "View your confirmed Wednesday." for a day he didn't confirm.
        let earlier = Week.week([(Days.ben, [.wednesday]), (Days.maya, [.tuesday])])
        let restarted = ClubWeekShown(
            Week.schedule(earlier, Days.firstDaysBenConfirmed), state: .active)
        #expect(names(restarted) == ["-", "Maya", "Ben · You", "-", "-", "-"])
        #expect(restarted.rows.allSatisfy { !$0.opensPicker })
    }

    @Test func withTwoDaysEachItSaysDaysAndBothOfTheViewersRowsReopen() {
        let pair = ClubRef(
            id: "club_pair", name: "The pair", timezone: "America/New_York",
            myMembershipID: "mem_pr_ben")
        let ben = Days.person("Ben", in: "pr")
        let choosing = ClubWeekShown(
            Week.schedule(
                Week.week([(Days.pairDebby, [.tuesday, .friday])], of: pair), Days.pair()),
            state: .active)
        #expect(choosing.chooseOwn == .many)
        let confirmed = Days.proposal(
            Days.pair(holding: [.monday, .thursday]).slots, id: "spr_pr_1", daysPerMember: 2,
            myState: .confirmed)
        let week = Week.week(
            [(ben, [.monday, .thursday]), (Days.pairDebby, [.tuesday, .friday])], of: pair)
        let shown = ClubWeekShown(Week.schedule(week, confirmed), state: .active)
        #expect(shown.chooseOwn == nil)
        #expect(shown.rows.filter(\.opensPicker).map(\.weekday) == [.monday, .thursday])
    }

    @Test func aProposalNoLongerOpenAddsNothing() {
        for state in [ScheduleProposal.State.applied, .superseded] {
            let ended = Days.proposal(Days.conflictThree.slots, state: state)
            let shown = ClubWeekShown(Week.schedule(Week.week([]), ended), state: .active)
            #expect(shown.proposal == nil, "\(state)")
            #expect(shown.chooseOwn == nil, "\(state)")
            #expect(names(shown) == ["-", "-", "-", "-", "-", "-"], "\(state)")
        }
    }

    @Test func aPausedClubSaysNewDaysArePausedOverTheWeekAsItIs() {
        let alone = Week.week([(Days.ben, [.monday])])
        let shown = ClubWeekShown(Week.schedule(alone), state: .paused)
        #expect(shown.paused == true)
        #expect(names(shown) == ["Ben · You", "-", "-", "-", "-", "-"])
    }
}

// MARK: The local-times sheet

@Suite struct LocalTimesTests {
    func titles(_ times: LocalTimes) -> [String] {
        times.blocks.map {
            ($0.isOpen ? "open " : "") + ($0.isViewer ? "you" : $0.occurrence.star.displayName)
                + " " + $0.occurrence.localDate.iso
        }
    }

    @Test func atHomeEachMembersNextDayInTimeOrder() {
        // `G05-local-times-same-zone`: Saturday 7 November 2026, no day open, Ben at home.
        let times = LocalTimes(members: Week.members(), openDay: nil, deviceZone: Week.newYork)
        #expect(times.sameZone)
        #expect(times.club == Week.sunday)
        #expect(
            titles(times) == [
                "Nina 2026-11-07", "you 2026-11-09", "Maya 2026-11-10", "Alex 2026-11-11",
                "Sam 2026-11-12", "Debby 2026-11-13",
            ])
    }

    @Test func travellingTheOpenDayComesFirstAndItsMembersNextDayIsLeftOut() {
        // `G05-local-times`: Debby's Friday 6 November open, Ben in London (FQ83).
        let open = Week.day(Days.debby, "2026-11-06", open: true)
        let times = LocalTimes(members: Week.members(), openDay: open, deviceZone: Week.london)
        #expect(!times.sameZone)
        #expect(
            titles(times) == [
                "open Debby 2026-11-06", "Nina 2026-11-07", "you 2026-11-09", "Maya 2026-11-10",
                "Alex 2026-11-11", "Sam 2026-11-12",
            ])
    }

    @Test func theZonesAreComparedByTheirIdentifiersNotTheirOffsets() {
        // Toronto keeps New York's offset all year, and is still another zone.
        let toronto = TimeZone(identifier: "America/Toronto")!
        let times = LocalTimes(members: Week.members(), openDay: nil, deviceZone: toronto)
        #expect(!times.sameZone)
    }

    @Test func aMemberWithNoNextDayHasNoBlock() {
        let times = LocalTimes(
            members: Week.members(debby: nil), openDay: nil, deviceZone: Week.newYork)
        #expect(!titles(times).contains { $0.hasPrefix("Debby") })
        #expect(times.blocks.count == 5)
    }

    @Test func anOpenDayOfSomeoneWhoLeftIsStillFirstUnderTheirName() {
        // FQ132: a leaver's open day stays open until it closes, named as theirs.
        let leila = Days.person("Leila")
        let open = Week.day(leila, "2026-11-06", open: true)
        let times = LocalTimes(members: Week.members(), openDay: open, deviceZone: Week.newYork)
        #expect(titles(times).first == "open Leila 2026-11-06")
        #expect(times.blocks.count == 7)
    }

    @Test func eachZonesDateIsTheInstantsOwnThereWithItsYear() {
        let labels = DateLabels(locale: Locale(identifier: "en_US"))
        // ICU writes a narrow no-break space before the period of the day, as `DateLabelsTests`
        // reads it.
        let space = "\u{202F}"
        let nina = LocalTimes.Block(
            occurrence: Week.day(Days.nina, "2026-11-07"), isViewer: false, isOpen: false)
        let club = nina.times(in: Week.newYork, labels: labels)
        #expect(club.zoneName == "New York")
        #expect(club.opensDate == "Saturday, November 7, 2026")
        #expect(club.opensTime == "7\(space)AM")
        #expect(club.closesDate == "Sunday, November 8, 2026")
        #expect(club.closesTime == "1\(space)AM")
        #expect(club.opensSpoken == "Saturday, November 7, 2026 at 7\(space)AM")
        // Across the date line: 7 AM Saturday in New York is 1 AM Sunday in Auckland.
        let auckland = nina.times(in: TimeZone(identifier: "Pacific/Auckland")!, labels: labels)
        #expect(auckland.zoneName == "Auckland")
        #expect(auckland.opensDate == "Sunday, November 8, 2026")
        #expect(auckland.opensTime == "1\(space)AM")
        #expect(auckland.closesDate == "Sunday, November 8, 2026")
        #expect(auckland.closesTime == "7\(space)PM")
        #expect(auckland.closesSpoken == "Sunday, November 8, 2026 at 7\(space)PM")
        // London, handoff 12's moment: noon and 6 AM.
        let london = nina.times(in: Week.london, labels: labels)
        #expect(london.opensTime == "12\(space)PM")
        #expect(london.closesTime == "6\(space)AM")
    }
}

// MARK: The model's reads

@MainActor @Suite struct ClubWeekModelTests {
    func model(
        _ calendar: ScriptedDays = ScriptedDays(), clubs: FakeClubs = FakeClubs(),
        state: ClubState = .active, current: @escaping @MainActor () -> Bool = { true },
        gone: @escaping @MainActor () async -> Void = {},
        signedOut: @escaping @MainActor () async -> Void = {}
    ) -> ClubWeekModel {
        ClubWeekModel(
            club: Week.summary(state), clubs: clubs, calendar: calendar,
            deviceZone: Week.london, current: current, gone: gone, signedOut: signedOut)
    }

    var booksWeek: ClubWeekShown { ClubWeekShown(Week.schedule(Week.booksWeek), state: .active) }

    @Test func theWeekLoadsUntilItAnswers() async {
        let calendar = ScriptedDays()
        calendar.scheduleAnswers = [.success(Week.schedule(Week.booksWeek))]
        let week = model(calendar)
        #expect(week.week == .loading)
        await week.load()
        #expect(week.week == .loaded(booksWeek))
        #expect(calendar.calls == ["schedule club_sunday_people"])
    }

    @Test func aFailedReadShowsItsLineUntilRetried() async {
        let calendar = ScriptedDays()
        calendar.scheduleAnswers = [
            .failure(.network), .failure(.unavailable), .success(Week.schedule(Week.booksWeek)),
        ]
        let week = model(calendar)
        await week.load()
        #expect(week.week == .failed(.network))
        await week.load()
        #expect(week.week == .failed(.refused))
        await week.load()
        #expect(week.week == .loaded(booksWeek))
    }

    @Test func aPausedClubsWeekSaysSo() async {
        let calendar = ScriptedDays()
        calendar.scheduleAnswers = [.success(Week.schedule(Week.booksWeek))]
        let week = model(calendar, state: .paused)
        await week.load()
        guard case .loaded(let shown) = week.week else {
            Issue.record("not loaded")
            return
        }
        #expect(shown.paused)
    }

    @Test func aNotFoundClosesTheScreensAndHasTheListReadAgain() async {
        let calendar = ScriptedDays()
        calendar.scheduleAnswers = [.failure(.notFound)]
        var listed = 0
        let week = model(calendar, gone: { listed += 1 })
        await week.load()
        #expect(week.closed)
        #expect(listed == 1)
        #expect(week.week == .loading)
    }

    @Test func aSignedOutAnswerEndsTheSession() async {
        let calendar = ScriptedDays()
        calendar.scheduleAnswers = [.failure(.signedOut)]
        var ended = 0
        let week = model(calendar, signedOut: { ended += 1 })
        await week.load()
        #expect(ended == 1)
        #expect(week.week == .loading)
        #expect(!week.closed)
    }

    @Test func anAnswerOnceTheSessionOrClubHasChangedChangesNothing() async {
        let calendar = ScriptedDays()
        calendar.scheduleAnswers = [.success(Week.schedule(Week.booksWeek))]
        let week = model(calendar, current: { false })
        await week.load()
        #expect(week.week == .loading)
    }

    @Test func aLaterReadDropsAnEarlierOnesAnswer() async {
        let calendar = ScriptedDays()
        let gate = Gate()
        let first = Week.schedule(Week.firstDaysWeek, Days.firstDays)
        calendar.scheduleAnswers = [.success(first), .success(Week.schedule(Week.booksWeek))]
        let reads = Counter()
        calendar.duringRead = { if reads.next() == 1 { await gate.wait() } }
        let week = model(calendar)
        let earlier = Task { await week.load() }
        await gate.reached()
        await week.load()
        gate.open()
        await earlier.value
        // The later read answered first, with the first answer; the earlier read's answer, the
        // book's week, came after it and is dropped.
        #expect(week.week == .loaded(ClubWeekShown(first, state: .active)))
        #expect(calendar.calls.count == 2)
    }

    @Test func aCancelledReadShowsNothing() async {
        let calendar = ScriptedDays()
        let gate = Gate()
        calendar.scheduleAnswers = [.success(Week.schedule(Week.booksWeek))]
        calendar.duringRead = { await gate.wait() }
        let week = model(calendar)
        let reading = Task { await week.load() }
        await gate.reached()
        reading.cancel()
        gate.open()
        await reading.value
        #expect(week.week == .loading)
    }

    @Test func theQuietReadKeepsWhatsShownWhileItsOutAndIfItFails() async {
        let calendar = ScriptedDays()
        calendar.scheduleAnswers = [
            .success(Week.schedule(Week.booksWeek)), .failure(.network),
            .success(Week.schedule(Week.firstDaysWeek, Days.firstDays)),
        ]
        let week = model(calendar)
        await week.load()
        await week.refresh()
        #expect(week.week == .loaded(booksWeek))
        await week.refresh()
        #expect(
            week.week
                == .loaded(
                    ClubWeekShown(Week.schedule(Week.firstDaysWeek, Days.firstDays), state: .active)
                ))
        // A week not loaded yet loads as on Retry.
        let failing = ScriptedDays()
        failing.scheduleAnswers = [.failure(.network), .success(Week.schedule(Week.booksWeek))]
        let other = model(failing)
        await other.load()
        #expect(other.week == .failed(.network))
        await other.refresh()
        #expect(other.week == .loaded(booksWeek))
    }

    // MARK: The local times

    @Test func theSheetReadsTheMembersAndTheClubTogether() async {
        let open = Week.day(Days.debby, "2026-11-06", open: true)
        let clubs = FakeClubs(
            club: [.success(Week.detail(open: open))], members: [.success(Week.members())])
        let week = model(clubs: clubs)
        #expect(week.times == .loading)
        await week.loadTimes()
        #expect(
            week.times
                == .loaded(
                    LocalTimes(members: Week.members(), openDay: open, deviceZone: Week.london)))
        #expect(clubs.calls.sorted() == ["club club_sunday_people", "members club_sunday_people"])
    }

    @Test func eitherReadFailingFailsTheSheetAndRetryReadsBothAgain() async {
        let clubs = FakeClubs(
            club: [.success(Week.detail()), .success(Week.detail())],
            members: [.failure(.unavailable), .success(Week.members())])
        let week = model(clubs: clubs)
        await week.loadTimes()
        #expect(week.times == .failed(.refused))
        await week.loadTimes()
        #expect(
            week.times
                == .loaded(
                    LocalTimes(members: Week.members(), openDay: nil, deviceZone: Week.london)))
    }

    @Test func aSheetNotFoundClosesTheScreensWhicheverReadSaidIt() async {
        let clubs = FakeClubs(club: [.failure(.notFound)], members: [.failure(.network)])
        var listed = 0
        let week = model(clubs: clubs, gone: { listed += 1 })
        await week.loadTimes()
        #expect(week.closed)
        #expect(listed == 1)
        #expect(week.times == .loading)
    }

    @Test func aSignedOutAnswerToEitherSheetReadEndsTheSessionOverANotFound() async {
        for clubs in [
            FakeClubs(club: [.failure(.signedOut)], members: [.success(Week.members())]),
            FakeClubs(club: [.failure(.notFound)], members: [.failure(.signedOut)]),
        ] {
            var ended = 0
            var listed = 0
            let week = model(clubs: clubs, gone: { listed += 1 }, signedOut: { ended += 1 })
            await week.loadTimes()
            #expect(ended == 1)
            #expect(listed == 0)
            #expect(!week.closed)
            #expect(week.times == .loading)
        }
    }

    @Test func aSheetAnswerOnceTheSessionOrClubHasChangedChangesNothing() async {
        let clubs = FakeClubs(
            club: [.success(Week.detail())], members: [.success(Week.members())])
        let week = model(clubs: clubs, current: { false })
        await week.loadTimes()
        #expect(week.times == .loading)
    }

    @Test func aLaterSheetReadDropsAnEarlierOnesAnswer() async {
        let gate = Gate()
        let withoutDebby = Week.members(debby: nil)
        let clubs = FakeClubs(
            club: [.success(Week.detail()), .success(Week.detail())],
            members: [.success(withoutDebby), .success(Week.members())])
        clubs.duringMembers = { read in if read == 1 { await gate.wait() } }
        let week = model(clubs: clubs)
        let earlier = Task { await week.loadTimes() }
        await gate.reached()
        await week.loadTimes()
        gate.open()
        await earlier.value
        // The later read took the first members answer, with no next day for Debby; the
        // earlier read's, with it, came after and is dropped.
        #expect(
            week.times
                == .loaded(LocalTimes(members: withoutDebby, openDay: nil, deviceZone: Week.london))
        )
    }

    @Test func aCancelledSheetReadShowsNothing() async {
        let gate = Gate()
        let clubs = FakeClubs(
            club: [.success(Week.detail())], members: [.success(Week.members())])
        clubs.duringMembers = { _ in await gate.wait() }
        let week = model(clubs: clubs)
        let reading = Task { await week.loadTimes() }
        await gate.reached()
        reading.cancel()
        gate.open()
        await reading.value
        #expect(week.times == .loading)
    }

    @Test func noOpenDayAndNoNextDayLeavesTheSheetWithNoBlock() async {
        let nobody = MemberList(
            serverClock: Week.clock, club: Week.sunday,
            members: [
                Week.member(Days.ben, 1, next: nil), Week.member(Days.maya, 2, next: nil),
            ],
            openRevision: nil)
        let clubs = FakeClubs(club: [.success(Week.detail())], members: [.success(nobody)])
        let week = model(clubs: clubs)
        await week.loadTimes()
        guard case .loaded(let local) = week.times else {
            Issue.record("the sheet didn't load")
            return
        }
        #expect(local.blocks.isEmpty)
    }
}

// MARK: The root's week and the picker from it

extension RootModelHomeTests {
    /// Kitchen table's week in force in its first days, with `first_days` open for Ben.
    var kitchenFirstDays: ClubSchedule {
        ClubSchedule(
            week: ClubWeek(
                serverClock: ServerClock(serverNow: serverNow, receivedAt: clock.now),
                club: kitchen.ref, assignments: []),
            proposal: Days.firstDays)
    }

    @Test func theClubsWeekIsTheSelectedClubsAndReadsTheWholeSchedule() async {
        let calendar = FakeCalendar(
            home: [.success(home(.noDays(recentDays: [])))],
            schedule: [.success(firstDays), .success(kitchenFirstDays)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        let week = root.clubWeek(deviceZone: TimeZone(identifier: "Europe/London")!)
        #expect(week?.club == kitchen)
        #expect(week?.deviceZone.identifier == "Europe/London")
        await week?.load()
        #expect(week?.week == .loaded(ClubWeekShown(kitchenFirstDays, state: .active)))
        #expect(
            calendar.calls == [
                "home club_kitchen", "schedule club_kitchen", "schedule club_kitchen",
            ])
        // Club details' answer, when it's the selected club's, says the club's state; another
        // club's is never used.
        let paused = summary("club_kitchen", "Kitchen table", .paused)
        #expect(root.clubWeek(paused)?.club == paused)
        #expect(root.clubWeek(sunday)?.club == kitchen)
    }

    @Test func thePickerFromTheWeekIsTheClubsOneWhicheverScreenOpensIt() async {
        let calendar = FakeCalendar(
            home: [.success(home(.noDays(recentDays: [])))],
            schedule: [.success(firstDays), .success(kitchenFirstDays), .success(kitchenFirstDays)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: calendar)
        await root.start()
        let week = root.clubWeek()!
        // Not loaded yet: nothing to open it on.
        #expect(root.dayPicker(from: week) == nil)
        await week.load()
        let first = root.dayPicker(from: week)
        #expect(first?.club == kitchen.ref)
        #expect(first?.proposal == Days.firstDays)
        #expect(first?.viewerName == "Ben")
        // A choice the server may have carried out: the same picker from the week and from
        // Home, so its key is settled before anything else is sent (T19).
        calendar.chooseAnswers = [.failure(.unavailable)]
        await first?.choose(.friday)
        #expect(first?.isSettled == false)
        #expect(root.dayPicker(from: week) === first)
        #expect(root.dayPicker() === first)
        // Settled with a later answer than the week's read: still that one.
        calendar.chooseAnswers = [.success(Days.firstDaysBensFriday)]
        await first?.choose(.friday)
        #expect(first?.isSettled == true)
        #expect(root.dayPicker(from: week) === first)
        // Once the week has read again after that answer: a new picker on what it read.
        await week.refresh()
        let second = root.dayPicker(from: week)
        #expect(second !== first)
        #expect(second?.proposal == Days.firstDays)
    }

    @Test func theWeeksAnswersCountOnlyForTheSessionAndClubItWasMadeFor() async {
        let calendar = FakeCalendar(
            home: [
                .success(home(.noDays(recentDays: []))),
                .success(home(.noDays(recentDays: []), of: sunday)),
            ],
            schedule: [.success(firstDays), .success(firstDays), .success(kitchenFirstDays)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen, sunday))]),
            calendar: calendar)
        await root.start()
        let week = root.clubWeek()!
        await root.select(sunday.id)
        await week.load()
        // Read, and answered, but for a club no longer the selected one: nothing shows.
        #expect(calendar.calls.last == "schedule club_kitchen")
        #expect(week.week == .loading)
        #expect(!week.closed)
    }

    @Test func theWeeksNotFoundHasTheListReadAgainAndItsSignedOutEndsTheSession() async {
        let accounts = FakeAccounts(
            me: [.success(ben)], clubs: [.success(list(kitchen)), .success(list(kitchen))])
        let calendar = FakeCalendar(
            home: [
                .success(home(.noDays(recentDays: []))), .success(home(.noDays(recentDays: []))),
            ],
            schedule: [.success(firstDays), .failure(.notFound)])
        let root = root(accounts, calendar: calendar)
        await root.start()
        let week = root.clubWeek()!
        await week.load()
        #expect(week.closed)
        #expect(accounts.calls.filter { $0 == "clubs" }.count == 2)

        let ending = FakeCalendar(
            home: [.success(home(.noDays(recentDays: [])))],
            schedule: [.success(firstDays), .failure(.signedOut)])
        let other = self.root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: ending)
        await other.start()
        let ended = other.clubWeek()!
        await ended.load()
        #expect(other.route == .signIn)
        #expect(other.clubWeek() == nil)
    }

    @Test func noPickerFromAWeekWithNoOpenProposalOrOfAnotherClub() async {
        let applied = ClubSchedule(week: kitchenFirstDays.week, proposal: nil)
        let calendar = FakeCalendar(
            home: [
                .success(home(.noDays(recentDays: []))),
                .success(home(.noDays(recentDays: []), of: sunday)),
            ],
            schedule: [.success(firstDays), .success(applied), .success(kitchenFirstDays)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen, sunday))]),
            calendar: calendar)
        await root.start()
        let week = root.clubWeek()!
        await week.load()
        #expect(root.dayPicker(from: week) == nil)
        await week.load()
        #expect(root.dayPicker(from: week) != nil)
        // Another club chosen: the week's answers no longer count, and it opens nothing.
        await root.select(sunday.id)
        #expect(root.dayPicker(from: week) == nil)
    }
}
