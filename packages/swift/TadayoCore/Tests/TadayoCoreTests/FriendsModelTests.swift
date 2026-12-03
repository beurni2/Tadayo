import Foundation
import Testing

@testable import TadayoCore

/// Friends (`docs/plans/ios-b2-friends.md`, sections 2 and 5): the rows from one `listMembers`
/// answer, each row's date lines at home, away and across a date line, and how the roster's read
/// loads, fails and counts.
enum FriendsRoster {
    /// The first days (`F01-friends-first-days`, FQ79's dates): Nina Saturday 7 (Next up), Maya
    /// Tuesday 10, Alex Wednesday 11, Sam Thursday 12 November; Ben and Debby with no day yet.
    static let firstDays = MemberList(
        serverClock: Week.clock, club: Week.sunday,
        members: [
            Week.member(Days.ben, 1, next: nil),
            Week.member(Days.maya, 2, next: Week.day(Days.maya, "2026-11-10")),
            Week.member(Days.alex, 3, next: Week.day(Days.alex, "2026-11-11")),
            Week.member(Days.sam, 4, next: Week.day(Days.sam, "2026-11-12")),
            Week.member(Days.debby, 5, next: nil),
            Member(
                person: Days.nina, position: 6, cover: nil,
                nextDay: Week.day(Days.nina, "2026-11-07"), nextUp: true),
        ],
        openRevision: nil)

    /// Before anyone has confirmed (`F01-friends-unconfirmed`): every member by name only.
    static let unconfirmed = MemberList(
        serverClock: Week.clock, club: Week.sunday,
        members: [Days.ben, Days.maya, Days.alex, Days.sam, Days.debby, Days.nina]
            .enumerated().map { Week.member($0.element, $0.offset + 1, next: nil) },
        openRevision: nil)

    static let auckland = TimeZone(identifier: "Pacific/Auckland")!
    static let toronto = TimeZone(identifier: "America/Toronto")!
    static let labels = DateLabels(locale: Locale(identifier: "en_US"))
}

// MARK: The rows

@Suite struct FriendsShownTests {
    @Test func theRowsKeepTheServersOrderNeverTheDates() {
        // Listed out of order: the rows are `position`'s, and Nina, whose day opens first, stays
        // last, Next up on Nina's row (handoff 12's `Add.firstDaysOrder`, as Friends).
        let shuffled = MemberList(
            serverClock: Week.clock, club: Week.sunday,
            members: FriendsRoster.firstDays.members.reversed(), openRevision: nil)
        let shown = FriendsShown(shuffled, state: .active, deviceZone: Week.newYork)
        #expect(
            shown.rows.map(\.person.displayName) == ["Ben", "Maya", "Alex", "Sam", "Debby", "Nina"])
        #expect(shown.rows.map(\.nextUp) == [false, false, false, false, false, true])
    }

    @Test func aMemberWithNoNextDayHasNoDateNoTargetAndNoNextUp() {
        let shown = FriendsShown(FriendsRoster.firstDays, state: .active, deviceZone: Week.newYork)
        let ben = shown.rows[0]
        #expect(ben.next == nil)
        #expect(!ben.nextUp)
        // Next up from the server on a member it gave no day says nothing (T49).
        let odd = MemberList(
            serverClock: Week.clock, club: Week.sunday,
            members: [
                Member(person: Days.debby, position: 1, cover: nil, nextDay: nil, nextUp: true)
            ],
            openRevision: nil)
        #expect(FriendsShown(odd, state: .active, deviceZone: Week.newYork).rows[0].nextUp == false)
        #expect(!ben.includingYear)
    }

    @Test func aRowOpensItsMembersExactNextOccurrence() {
        let shown = FriendsShown(FriendsRoster.firstDays, state: .active, deviceZone: Week.newYork)
        // The target is the occurrence's id, never a weekday or a date (T4).
        #expect(shown.rows[5].next?.id == "occ_nina_2026-11-07")
        #expect(shown.rows[1].next?.id == "occ_maya_2026-11-10")
    }

    @Test func theViewersOwnRowIsMarkedAndNoOtherIs() {
        let shown = FriendsShown(
            FriendsRoster.unconfirmed, state: .active, deviceZone: Week.newYork)
        #expect(shown.rows.map(\.isViewer) == [true, false, false, false, false, false])
        #expect(shown.rows.allSatisfy { $0.next == nil })
    }

    @Test func aPausedClubSaysSoAndKeepsTheClubsZoneAndTheServersTime() {
        let shown = FriendsShown(FriendsRoster.firstDays, state: .paused, deviceZone: Week.london)
        #expect(shown.paused)
        #expect(shown.clubZone.identifier == "America/New_York")
        #expect(shown.deviceZone.identifier == "Europe/London")
        #expect(shown.serverNow == Week.now)
        #expect(
            !FriendsShown(FriendsRoster.firstDays, state: .active, deviceZone: Week.london).paused)
    }
}

// MARK: Each row's dates

@Suite struct FriendDatesTests {
    let space = "\u{202F}"
    var nina: Occurrence { Week.day(Days.nina, "2026-11-07") }

    /// The lines of a row whose member's next day is `occurrence`, as the screen writes them:
    /// the year where the row, made from the server's answer at `now`, says so.
    func dates(_ occurrence: Occurrence, device: TimeZone, now: Date = Week.now) -> FriendDates {
        let members = MemberList(
            serverClock: ServerClock(serverNow: now, receivedAt: Week.received),
            club: Week.sunday, members: [Week.member(occurrence.star, 1, next: occurrence)],
            openRevision: nil)
        let row = FriendsShown(members, state: .active, deviceZone: device).rows[0]
        return FriendDates(
            date: occurrence.localDate, opensAt: occurrence.revealAt, clubZone: Week.newYork,
            deviceZone: device, includingYear: row.includingYear, labels: FriendsRoster.labels)
    }

    @Test func atHomeOneLineTheClubsDateAndOpening() {
        let home = dates(nina, device: Week.newYork)
        #expect(home.local == nil)
        #expect(home.clubDate == "Saturday, November 7")
        #expect(home.clubTime == "7\(space)AM")
        #expect(home.clubZoneName == "New York")
        // Spoken, always with the year.
        #expect(home.clubSpokenDate == "Saturday, November 7, 2026")
        #expect(home.clubSpokenDateTime == "Saturday, November 7, 2026 at 7\(space)AM")
    }

    @Test func awayWithTheSameDateThePhonesOpeningFirstAndTheClubsWithoutItsDate() {
        let away = dates(nina, device: Week.london)
        #expect(away.local?.date == "Saturday, November 7")
        #expect(away.local?.time == "12\(space)PM")
        #expect(away.local?.zoneName == "London")
        #expect(away.local?.spokenDateTime == "Saturday, November 7, 2026 at 12\(space)PM")
        #expect(away.clubDate == nil)
        #expect(away.clubTime == "7\(space)AM")
        #expect(away.clubZoneName == "New York")
        #expect(away.clubSpokenDate == "Saturday, November 7, 2026")
        #expect(away.clubSpokenDateTime == "Saturday, November 7, 2026 at 7\(space)AM")
    }

    @Test func acrossTheDateLineEachLineHasItsOwnDate() {
        // 7 AM Saturday in New York is 1 AM Sunday in Auckland (`H01-travelling-dateline`).
        let away = dates(nina, device: FriendsRoster.auckland)
        #expect(away.local?.date == "Sunday, November 8")
        #expect(away.local?.time == "1\(space)AM")
        #expect(away.local?.zoneName == "Auckland")
        #expect(away.local?.spokenDateTime == "Sunday, November 8, 2026 at 1\(space)AM")
        #expect(away.clubDate == "Saturday, November 7")
        #expect(away.clubTime == "7\(space)AM")
    }

    @Test func theYearShowsOnlyWhereTheYearRuleAsks() {
        // A day in the next year, by the server's clock in the club's zone, shows its year.
        let newYear = Week.day(Days.ben, "2027-01-04")
        #expect(dates(newYear, device: Week.newYork).clubDate == "Monday, January 4, 2027")
        let away = dates(newYear, device: Week.london)
        #expect(away.local?.date == "Monday, January 4, 2027")
        #expect(away.clubDate == nil)
        // On New Year's Eve in New York, Auckland is already in the new year: the phone's
        // date and the club's fall in different years, so both show it.
        let eve = Week.day(Days.ben, "2026-12-31")
        let crossing = dates(eve, device: FriendsRoster.auckland)
        #expect(crossing.local?.date == "Friday, January 1, 2027")
        #expect(crossing.clubDate == "Thursday, December 31, 2026")
    }

    @Test func theZonesAreComparedByTheirIdentifiersNotTheirOffsets() {
        // Toronto keeps New York's offset all year, but it's another zone: the travelling form.
        let away = dates(nina, device: FriendsRoster.toronto)
        #expect(away.local?.zoneName == "Toronto")
        #expect(away.local?.time == "7\(space)AM")
        #expect(away.clubDate == nil)
        #expect(away.clubZoneName == "New York")
    }
}

// MARK: The roster's read

@MainActor @Suite struct FriendsModelTests {
    func model(
        _ clubs: FakeClubs, state: ClubState = .active,
        current: @escaping @MainActor () -> Bool = { true },
        relisting: Bool = false,
        gone: @escaping @MainActor () async -> Void = {},
        signedOut: @escaping @MainActor () async -> Void = {}
    ) -> FriendsModel {
        FriendsModel(
            club: Week.summary(state), clubs: clubs, deviceZone: Week.london, current: current,
            relisting: relisting, gone: gone, signedOut: signedOut)
    }

    func shown(_ members: MemberList, _ state: ClubState = .active) -> FriendsShown {
        FriendsShown(members, state: state, deviceZone: Week.london)
    }

    @Test func theRosterLoadsUntilItAnswers() async {
        let clubs = FakeClubs(members: [.success(FriendsRoster.firstDays)])
        let friends = model(clubs)
        #expect(friends.roster == .loading)
        await friends.load()
        #expect(friends.roster == .loaded(shown(FriendsRoster.firstDays)))
        #expect(clubs.calls == ["members club_sunday_people"])
    }

    @Test func aFailedReadShowsItsLineUntilRetried() async {
        let clubs = FakeClubs(
            members: [
                .failure(.network), .failure(.unavailable), .success(FriendsRoster.firstDays),
            ])
        let friends = model(clubs)
        await friends.load()
        #expect(friends.roster == .failed(.network))
        await friends.load()
        #expect(friends.roster == .failed(.refused))
        await friends.load()
        #expect(friends.roster == .loaded(shown(FriendsRoster.firstDays)))
    }

    @Test func aPausedClubsRosterSaysSo() async {
        let friends = model(FakeClubs(members: [.success(FriendsRoster.firstDays)]), state: .paused)
        await friends.load()
        #expect(friends.roster == .loaded(shown(FriendsRoster.firstDays, .paused)))
    }

    @Test func aNotFoundClosesItAndHasTheListReadAgain() async {
        var listed = 0
        let friends = model(FakeClubs(members: [.failure(.notFound)]), gone: { listed += 1 })
        await friends.load()
        #expect(friends.closed)
        #expect(listed == 1)
        #expect(friends.roster == .loading)
    }

    /// Made once the list, read again for a not found, still held the club: a second not found
    /// shows a failure, reads nothing else and keeps the roster open, as Home does when relisting
    /// (`RootModel.loadHome(relisting:)`), until a read answers.
    @Test func aRelistingRostersNotFoundFailsRatherThanReadingTheListAgain() async {
        var listed = 0
        let clubs = FakeClubs(
            members: [
                .failure(.notFound), .failure(.notFound), .success(FriendsRoster.firstDays),
                .failure(.notFound),
            ])
        let friends = model(clubs, relisting: true, gone: { listed += 1 })
        await friends.load()
        #expect(friends.roster == .failed(.refused))
        #expect(!friends.closed)
        await friends.load()
        #expect(friends.roster == .failed(.refused))
        #expect(listed == 0)
        // Once a read answers, a later not found is a new one: closed, the list read again.
        await friends.load()
        #expect(friends.roster == .loaded(shown(FriendsRoster.firstDays)))
        await friends.refresh()
        #expect(friends.closed)
        #expect(listed == 1)
    }

    /// The quiet read's own not found and signed out: closed with the list read again, and the
    /// session ended, as a first read's are.
    @Test func theQuietReadsNotFoundClosesItAndItsSignedOutEndsTheSession() async {
        var listed = 0
        let gone = model(
            FakeClubs(members: [.success(FriendsRoster.firstDays), .failure(.notFound)]),
            gone: { listed += 1 })
        await gone.load()
        await gone.refresh()
        #expect(gone.closed)
        #expect(listed == 1)
        var ended = 0
        let signedOut = model(
            FakeClubs(members: [.success(FriendsRoster.firstDays), .failure(.signedOut)]),
            signedOut: { ended += 1 })
        await signedOut.load()
        await signedOut.refresh()
        #expect(ended == 1)
        #expect(!signedOut.closed)
    }

    @Test func aSignedOutAnswerEndsTheSession() async {
        var ended = 0
        let friends = model(FakeClubs(members: [.failure(.signedOut)]), signedOut: { ended += 1 })
        await friends.load()
        #expect(ended == 1)
        #expect(friends.roster == .loading)
        #expect(!friends.closed)
    }

    @Test func anAnswerOnceTheSessionOrClubHasChangedChangesNothing() async {
        let friends = model(
            FakeClubs(members: [.success(FriendsRoster.firstDays)]), current: { false })
        await friends.load()
        #expect(friends.roster == .loading)
    }

    @Test func aLaterReadDropsAnEarlierOnesAnswer() async {
        let gate = Gate()
        let clubs = FakeClubs(members: [
            .success(FriendsRoster.unconfirmed), .success(FriendsRoster.firstDays),
        ])
        clubs.duringMembers = { if $0 == 1 { await gate.wait() } }
        let friends = model(clubs)
        let earlier = Task { await friends.load() }
        await gate.reached()
        await friends.load()
        gate.open()
        await earlier.value
        // The later read answered first, with the first answer; the earlier read's answer came
        // after it and is dropped.
        #expect(friends.roster == .loaded(shown(FriendsRoster.unconfirmed)))
        #expect(clubs.calls.count == 2)
    }

    @Test func aCancelledReadShowsNothing() async {
        let gate = Gate()
        let clubs = FakeClubs(members: [.success(FriendsRoster.firstDays)])
        clubs.duringMembers = { _ in await gate.wait() }
        let friends = model(clubs)
        let reading = Task { await friends.load() }
        await gate.reached()
        reading.cancel()
        gate.open()
        await reading.value
        #expect(friends.roster == .loading)
    }

    @Test func theQuietReadKeepsWhatsShownWhileItsOutAndIfItFails() async {
        let clubs = FakeClubs(
            members: [
                .success(FriendsRoster.unconfirmed), .failure(.network),
                .success(FriendsRoster.firstDays),
            ])
        let friends = model(clubs)
        await friends.load()
        await friends.refresh()
        #expect(friends.roster == .loaded(shown(FriendsRoster.unconfirmed)))
        await friends.refresh()
        #expect(friends.roster == .loaded(shown(FriendsRoster.firstDays)))
        // A roster never read loads as on Retry.
        let fresh = FakeClubs(members: [.success(FriendsRoster.firstDays)])
        let unread = model(fresh)
        await unread.refresh()
        #expect(unread.roster == .loaded(shown(FriendsRoster.firstDays)))
        #expect(fresh.calls.count == 1)
    }

    /// A failure stays until its Retry, as a failed Home does (`RootModel.refreshHome`): showing
    /// the tab again reads nothing.
    @Test func aFailureStaysUntilItsRetry() async {
        let failing = FakeClubs(members: [.failure(.network), .success(FriendsRoster.firstDays)])
        let friends = model(failing)
        await friends.load()
        #expect(friends.roster == .failed(.network))
        await friends.refresh()
        #expect(friends.roster == .failed(.network))
        #expect(failing.calls.count == 1)
        await friends.load()
        #expect(friends.roster == .loaded(shown(FriendsRoster.firstDays)))
    }
}

// MARK: From the root

extension RootModelHomeTests {
    func kitchenRoster(_ members: [Member]) -> MemberList {
        MemberList(
            serverClock: ServerClock(serverNow: serverNow, receivedAt: clock.now),
            club: kitchen.ref, members: members, openRevision: nil)
    }

    @Test func friendsIsTheSelectedClubsAndReadsItsMembers() async {
        let roster = kitchenRoster([
            Member(
                person: Person(
                    membershipID: kitchen.ref.myMembershipID, displayName: "Ben", avatarVersion: nil
                ), position: 1, cover: nil, nextDay: nil, nextUp: false)
        ])
        let clubs = FakeClubs(members: [.success(roster)])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: FakeCalendar(home: [.success(home(.noDays(recentDays: [])))]), clubs: clubs)
        await root.start()
        let friends = root.friends(deviceZone: TimeZone(identifier: "Europe/London")!)
        #expect(friends?.club == kitchen)
        #expect(friends?.deviceZone.identifier == "Europe/London")
        await friends?.load()
        #expect(
            friends?.roster
                == .loaded(
                    FriendsShown(
                        roster, state: .active, deviceZone: TimeZone(identifier: "Europe/London")!))
        )
        #expect(clubs.calls == ["members club_kitchen"])
    }

    @Test func eachCurrentRosterReadIsHandedOnWithItsAccountForTheShareCache() async {
        // `docs/plans/ios-b2-spike-share.md` section 0.5: Friends' and + Add's reads of the
        // selected club, as the server sent them, under the account they were read for; a read
        // that failed, or answered for a club no longer selected, hands on nothing.
        let roster = kitchenRoster([])
        var handed: [(MemberList, String)] = []
        let clubs = FakeClubs(members: [
            .success(roster), .success(roster), .failure(.network), .success(roster),
        ])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen, sunday))]),
            calendar: FakeCalendar(
                home: [
                    .success(home(.noDays(recentDays: []))),
                    .success(home(.noDays(recentDays: []), of: sunday)),
                ]),
            clubs: clubs, keepRoster: { handed.append(($0, $1)) })
        await root.start()
        await root.friends()?.load()
        await root.addRoster()?.load()
        #expect(handed.map(\.0) == [roster, roster])
        #expect(handed.map(\.1) == [ben.id, ben.id])
        await root.friends()?.load()
        #expect(handed.count == 2)
        let stale = root.friends()!
        await root.select(sunday.id)
        await stale.load()
        #expect(clubs.calls.last == "members club_kitchen")
        #expect(handed.count == 2)
    }

    @Test func noFriendsModelForAClubThatHasntStartedOrIsSuspended() async {
        for state in [ClubState.proposed, .suspended] {
            let club = summary("club_kitchen", "Kitchen table", state)
            let root = root(
                FakeAccounts(me: [.success(ben)], clubs: [.success(list(club))]),
                calendar: FakeCalendar(), clubs: FakeClubs(club: [.failure(.network)]))
            await root.start()
            #expect(root.friends() == nil)
        }
        // A paused club has its roster.
        let paused = summary("club_kitchen", "Kitchen table", .paused)
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(paused))]),
            calendar: FakeCalendar(home: [.success(home(.noDays(recentDays: [])))]))
        await root.start()
        #expect(root.friends()?.club == paused)
    }

    @Test func friendsAnswersCountOnlyForTheSessionAndClubItWasMadeFor() async {
        let clubs = FakeClubs(members: [.success(kitchenRoster([]))])
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen, sunday))]),
            calendar: FakeCalendar(
                home: [
                    .success(home(.noDays(recentDays: []))),
                    .success(home(.noDays(recentDays: []), of: sunday)),
                ]),
            clubs: clubs)
        await root.start()
        let friends = root.friends()!
        await root.select(sunday.id)
        await friends.load()
        // Read, and answered, but for a club no longer the selected one: nothing shows.
        #expect(clubs.calls.last == "members club_kitchen")
        #expect(friends.roster == .loading)
        #expect(!friends.closed)
    }

    @Test func friendsNotFoundHasTheListReadAgainAndItsSignedOutEndsTheSession() async {
        let accounts = FakeAccounts(
            me: [.success(ben)],
            clubs: [.success(list(kitchen)), .success(list(kitchen)), .success(list(kitchen))])
        let root = root(
            accounts,
            calendar: FakeCalendar(
                home: [
                    .success(home(.noDays(recentDays: []))),
                    .success(home(.noDays(recentDays: []))),
                    .success(home(.noDays(recentDays: []))),
                ]),
            clubs: FakeClubs(
                members: [.failure(.notFound), .failure(.notFound), .failure(.notFound)]))
        await root.start()
        let friends = root.friends()!
        await friends.load()
        #expect(friends.closed)
        #expect(accounts.calls.filter { $0 == "clubs" }.count == 2)

        // The list still holds the club: the next roster made for it is relisting, so a second
        // not found fails rather than reading the list again (no loop); one for another club, or
        // made after it, isn't.
        let again = root.friends()!
        await again.load()
        #expect(again.roster == .failed(.refused))
        #expect(!again.closed)
        #expect(accounts.calls.filter { $0 == "clubs" }.count == 2)
        let after = root.friends()!
        await after.load()
        #expect(after.closed)
        #expect(accounts.calls.filter { $0 == "clubs" }.count == 3)

        let other = self.root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(kitchen))]),
            calendar: FakeCalendar(home: [.success(home(.noDays(recentDays: [])))]),
            clubs: FakeClubs(members: [.failure(.signedOut)]))
        await other.start()
        let ended = other.friends()!
        await ended.load()
        #expect(other.route == .signIn)
        #expect(other.friends() == nil)
    }
}
