import Foundation
import Testing

@testable import TadayoCore

/// What + Add offers (`docs/plans/ios-b2-add-picker.md`, sections 2 and 5): the form for each club
/// state, the members' order and targets, and a member with no day never choosable.
@Suite struct AddDestinationsTests {
    private func loaded(_ list: MemberList, _ state: ClubState = .active) -> FriendsModel.Roster {
        .loaded(FriendsShown(list, state: state, deviceZone: Week.newYork))
    }

    @Test func withNoClubAddOffersOnlyTheDrafts() {
        // The no-club header's Add (handoff 7's `noClubRootHeader.addRoute`), whatever roster was
        // left behind.
        #expect(AddDestinations(club: nil, roster: nil) == .draftsOnly)
        #expect(AddDestinations(club: nil, roster: loaded(Rosters.week)) == .draftsOnly)
        #expect(!AddDestinations.readsRoster(of: nil))
    }

    @Test func aClubThatHasntStartedOrIsSuspendedOffersOnlyTheDraftsAndReadsNothing() {
        for state in [ClubState.proposed, .suspended] {
            let club = Week.summary(state)
            #expect(!AddDestinations.readsRoster(of: club), "\(state)")
            #expect(
                AddDestinations(club: club, roster: loaded(Rosters.week)) == .draftsOnly,
                "\(state)")
        }
    }

    @Test func anActiveOrPausedClubReadsItsRosterAndWithoutOneOffersOnlyTheDrafts() {
        for state in [ClubState.active, .paused] {
            let club = Week.summary(state)
            #expect(AddDestinations.readsRoster(of: club), "\(state)")
            // None made yet, or the one made closed on a not found: nothing of the club (T9).
            #expect(AddDestinations(club: club, roster: nil) == .draftsOnly, "\(state)")
        }
    }

    @Test func whileTheRosterLoadsOrHasFailedTheDraftsStayWithItsForm() {
        let club = Week.summary()
        #expect(AddDestinations(club: club, roster: .loading) == .loading)
        #expect(AddDestinations(club: club, roster: .failed(.network)) == .failed(.network))
        #expect(AddDestinations(club: club, roster: .failed(.refused)) == .failed(.refused))
    }

    @Test func theFirstDaysOfferTheDatedMembersInTheServersOrderAndNameTheOthersAlone() {
        // Handoff 12's frame 18: Ben · You and Debby by name and photograph, inert; Maya, Alex,
        // Sam and Nina with their dates, Nina Next up in place, never sorted to the top.
        guard
            case .people(let shown) = AddDestinations(
                club: Week.summary(), roster: loaded(FriendsRoster.firstDays))
        else {
            Issue.record("the first days offer their members")
            return
        }
        #expect(
            shown.rows.map(\.person.displayName) == ["Ben", "Maya", "Alex", "Sam", "Debby", "Nina"])
        #expect(shown.rows.map(\.isViewer) == [true, false, false, false, false, false])
        // Each target is the member's next occurrence, by its id (T4); a member with none has
        // none (T49).
        #expect(
            shown.rows.map(\.next?.id) == [
                nil, "occ_maya_2026-11-10", "occ_alex_2026-11-11", "occ_sam_2026-11-12", nil,
                "occ_nina_2026-11-07",
            ])
        #expect(shown.rows.map(\.nextUp) == [false, false, false, false, false, true])
    }

    @Test func everyMemberWithADayIsATargetTheViewersOwnToo() {
        guard
            case .people(let shown) = AddDestinations(
                club: Week.summary(), roster: loaded(Rosters.week))
        else {
            Issue.record("the book's week offers its members")
            return
        }
        #expect(shown.rows.allSatisfy { $0.next != nil })
        // Ben adds to Ben's own Monday like everyone else (spec 08; addendum 4).
        #expect(shown.rows[0].isViewer)
        #expect(shown.rows[0].next?.id == "occ_ben_2026-11-09")
    }

    @Test func nobodyWithADayOffersOnlyTheDrafts() {
        // Before anyone confirms, or with no day coming (`no_days`): frame 17's two destinations.
        #expect(
            AddDestinations(club: Week.summary(), roster: loaded(FriendsRoster.unconfirmed))
                == .draftsOnly)
    }

    @Test func aPausedClubOffersTheViewersOwnAnnouncedDayUntilItOpensThenOnlyTheDrafts() {
        // FQ50: the server sends the viewer's own announced day as `next_day` until it opens.
        let paused = Week.summary(.paused)
        guard
            case .people(let shown) = AddDestinations(
                club: paused, roster: loaded(Rosters.pausedWithOwnDay, .paused))
        else {
            Issue.record("a paused club offers the viewer's own announced day")
            return
        }
        #expect(shown.rows.map(\.next?.id) == ["occ_ben_2026-11-09"])
        #expect(shown.paused)
        #expect(
            AddDestinations(club: paused, roster: loaded(Rosters.pausedAlone, .paused))
                == .draftsOnly)
    }

    /// The picker's club (`AddDestinations.club(_:chosen:)`): the selected club only while it is
    /// the one the picker opened on or the person chose in the picker's own switcher. A club the
    /// list falls back to while the picker shows, once the chosen one has gone, is never offered
    /// in its place: handoff 3's "never substitute another club" and handoff 6's "another
    /// eligible club only by explicit authorized choice" (`deniedHeader.Add`).
    @Test func thePickerOffersOnlyTheClubItOpenedOnOrThePersonChoseThere() {
        let sunday = Week.summary()
        let kitchen = Week.summary(club: Days.kitchen)
        #expect(AddDestinations.club(sunday, chosen: sunday.id) == sunday)
        #expect(AddDestinations.club(kitchen, chosen: sunday.id) == nil)
        #expect(AddDestinations.club(sunday, chosen: nil) == nil)
        #expect(AddDestinations.club(nil, chosen: sunday.id) == nil)
        // Its state may change under it: still the same club.
        #expect(AddDestinations.club(Week.summary(.paused), chosen: sunday.id)?.state == .paused)
    }

    /// The picker's own model (`init(club:model:)`): its answer counts only for the club and
    /// state it was read for (T9, T14). One made for another club, or before the club's state
    /// changed, shows the loading form while the offered club's own is made; one closed by a not
    /// found shows only the drafts.
    @MainActor @Test func aRosterForAnotherClubOrStateIsLoadingAndAClosedOneOffersOnlyTheDrafts()
        async
    {
        let sunday = Week.summary()
        let kitchen = Week.summary(club: Days.kitchen)
        func model(_ club: ClubSummary, _ answer: Result<MemberList, APIFailure>) -> FriendsModel {
            FriendsModel(
                club: club, clubs: FakeClubs(members: [answer]), deviceZone: Week.newYork,
                current: { true }, relisting: false, gone: {}, signedOut: {})
        }
        let read = model(sunday, .success(Rosters.week))
        await read.load()
        guard case .people = AddDestinations(club: sunday, model: read) else {
            Issue.record("the offered club's own answer is offered")
            return
        }
        #expect(AddDestinations(club: kitchen, model: read) == .loading)
        #expect(AddDestinations(club: Week.summary(.paused), model: read) == .loading)
        #expect(AddDestinations(club: sunday, model: nil) == .draftsOnly)
        #expect(AddDestinations(club: nil, model: read) == .draftsOnly)
        let gone = model(sunday, .failure(.notFound))
        await gone.load()
        #expect(gone.closed)
        #expect(AddDestinations(club: sunday, model: gone) == .draftsOnly)
    }
}

// MARK: From the root

extension RootModelHomeTests {
    /// + Add's roster (`RootModel.addRoster(deviceZone:)`) is Friends' read with its own mark
    /// after a not found: the roster made next for the same reader is relisting (a second not
    /// found fails rather than reading the list again, no loop), and the other reader's isn't, so
    /// neither takes the mark the other needs (`docs/plans/ios-b2-add-picker.md` section 2).
    @Test func addsRosterKeepsItsOwnRelistingApartFromFriends() async {
        let accounts = FakeAccounts(
            me: [.success(ben)],
            clubs: [
                .success(list(kitchen)), .success(list(kitchen)), .success(list(kitchen)),
                .success(list(kitchen)),
            ])
        let root = root(
            accounts,
            calendar: FakeCalendar(
                home: Array(repeating: .success(home(.noDays(recentDays: []))), count: 4)),
            clubs: FakeClubs(
                members: Array(repeating: .failure(.notFound), count: 4)))
        await root.start()
        let listed = { accounts.calls.filter { $0 == "clubs" }.count }

        let add = root.addRoster()!
        #expect(add.club == kitchen)
        await add.load()
        #expect(add.closed)
        #expect(listed() == 2)

        // Friends' roster made after the picker's not found isn't relisting: it reads the list.
        let friends = root.friends()!
        await friends.load()
        #expect(friends.closed)
        #expect(listed() == 3)

        // Each reader's next roster is relisting on its own mark.
        let addAgain = root.addRoster()!
        await addAgain.load()
        #expect(addAgain.roster == .failed(.refused))
        #expect(!addAgain.closed)
        let friendsAgain = root.friends()!
        await friendsAgain.load()
        #expect(friendsAgain.roster == .failed(.refused))
        #expect(listed() == 3)
    }

    @Test func noAddRosterForAClubThatHasntStarted() async {
        let club = summary("club_kitchen", "Kitchen table", .proposed)
        let root = root(
            FakeAccounts(me: [.success(ben)], clubs: [.success(list(club))]),
            calendar: FakeCalendar(), clubs: FakeClubs(club: [.failure(.network)]))
        await root.start()
        #expect(root.addRoster() == nil)
    }
}

/// The rosters + Add reads beyond Friends' (`FriendsRoster`): the book's week, everyone dated
/// (`C01-picker`, 2.1's frame: Ben's Monday 9 to Debby's Friday 13 November and Nina's Saturday
/// 7, Next up), and a paused club with Ben alone, with and without Ben's own announced Monday.
private enum Rosters {
    static let week = MemberList(
        serverClock: Week.clock, club: Week.sunday,
        members: [
            Week.member(Days.ben, 1, next: Week.day(Days.ben, "2026-11-09")),
            Week.member(Days.maya, 2, next: Week.day(Days.maya, "2026-11-10")),
            Week.member(Days.alex, 3, next: Week.day(Days.alex, "2026-11-11")),
            Week.member(Days.sam, 4, next: Week.day(Days.sam, "2026-11-12")),
            Week.member(Days.debby, 5, next: Week.day(Days.debby, "2026-11-13")),
            Member(
                person: Days.nina, position: 6, cover: nil,
                nextDay: Week.day(Days.nina, "2026-11-07"), nextUp: true),
        ],
        openRevision: nil)

    static let pausedWithOwnDay = MemberList(
        serverClock: Week.clock, club: Week.sunday,
        members: [Week.member(Days.ben, 1, next: Week.day(Days.ben, "2026-11-09"))],
        openRevision: nil)

    static let pausedAlone = MemberList(
        serverClock: Week.clock, club: Week.sunday,
        members: [Week.member(Days.ben, 1, next: nil)], openRevision: nil)
}
