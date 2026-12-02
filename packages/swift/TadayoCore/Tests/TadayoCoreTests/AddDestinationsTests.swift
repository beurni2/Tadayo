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
