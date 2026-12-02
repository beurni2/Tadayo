import TadayoCore
import XCTest

@testable import Tadayo

/// What VoiceOver says as what the selected tab shows changes (`TabsView.announcement`): one
/// polite loading label, "Home updated." once on Home, and a failure's words, or a suspended
/// club's denial, at once (handoff 3's `loadingAndCutoffFocus`); and across a screen pushed over
/// the tab (`TabAnnouncer`), nothing while it shows and what changed under it once it closes. A
/// hosted test can't hear VoiceOver, so the TestFlight notes ask for it on the iPhone too.
@MainActor
final class TabsAnnouncementTests: XCTestCase {
    /// The club list's states, with no club selected.
    private func said(
        _ old: RootModel.Clubs?, _ new: RootModel.Clubs, on tab: ClubTab?
    ) -> [String] {
        let shown = { (clubs: RootModel.Clubs) in
            TabShown(clubs, selected: nil, home: .loading, on: tab ?? .home)
        }
        return heard(old.map(shown), shown(new), on: tab)
    }

    /// What a tab shows, with or without a club.
    private func heard(_ old: TabShown?, _ new: TabShown, on tab: ClubTab?) -> [String] {
        guard let said = TabsView.announcement(from: old, to: new, on: tab) else { return [] }
        return [said.words, said.politely ? "politely" : "at once"]
    }

    func testTheLoadingLabelIsSaidPolitelyWhenTheTabsShow() {
        XCTAssertEqual(said(nil, .loading, on: .home), ["Loading Home…", "politely"])
        XCTAssertEqual(said(nil, .loading, on: .friends), ["Loading Friends…", "politely"])
        XCTAssertEqual(said(nil, .loading, on: .memories), ["Loading Memories…", "politely"])
    }

    func testHomeUpdatedIsSaidOnlyOnHomeWhenTheListComesBack() {
        XCTAssertEqual(said(.loading, .noClub, on: .home), ["Home updated.", "politely"])
        XCTAssertEqual(said(.loading, .noClub, on: .friends), [])
        XCTAssertEqual(said(.loading, .noClub, on: .memories), [])
        // Shown already settled, nothing came back to announce.
        XCTAssertEqual(said(nil, .noClub, on: .home), [])
    }

    func testAFailureIsSaidAtOnceWithItsLine() {
        XCTAssertEqual(
            said(.loading, .failed(.network), on: .friends),
            ["Couldn’t load Friends. Check your connection and try again.", "at once"])
        XCTAssertEqual(
            said(.loading, .failed(.other), on: .home),
            ["Couldn’t load Home. Try again.", "at once"])
        // A selected club's tab this build has no screen for.
        XCTAssertEqual(
            heard(.loading, .notInThisBuild, on: .memories),
            ["This version of Tadayo can’t show clubs yet.", "at once"])
    }

    func testRetrySaysTheLoadingLabelAgain() {
        XCTAssertEqual(
            said(.failed(.network), .loading, on: .memories), ["Loading Memories…", "politely"])
    }

    func testTheLabSaysNothing() {
        XCTAssertEqual(said(nil, .loading, on: nil), [])
        XCTAssertEqual(said(.loading, .failed(.network), on: nil), [])
    }

    // MARK: With a club selected

    func testTheListsAnswerSaysNothingWhileTheClubsHomeIsStillRead() {
        // The list's loading label was said; the list answers with Sunday people selected, and
        // Home's reads follow under the same label.
        let club = ClubFixtures.sunday
        let listLoading = TabShown(.loading, selected: nil, home: .loading, on: .home)
        let homeLoading = TabShown(
            ClubFixtures.listed(club), selected: club, home: .loading, on: .home)
        XCTAssertEqual(homeLoading, .loading)
        XCTAssertEqual(heard(listLoading, homeLoading, on: .home), [])
    }

    func testHomeUpdatedIsSaidWhenHomeBeforeTheClubStartsComesBack() {
        XCTAssertEqual(
            heard(.loading, .awaiting(review: false), on: .home), ["Home updated.", "politely"])
        XCTAssertEqual(
            heard(.loading, .awaiting(review: true), on: .home), ["Home updated.", "politely"])
        XCTAssertEqual(heard(nil, .awaiting(review: false), on: .home), [])
    }

    func testHomesFailureIsSaidAtOnce() {
        XCTAssertEqual(
            heard(.loading, .homeFailed(.network), on: .home),
            ["Couldn’t load Home. Check your connection and try again.", "at once"])
    }

    func testASuspendedClubsDenialIsSaidAtOnceOnEveryTab() {
        for tab in ClubTab.allCases {
            XCTAssertEqual(
                heard(.awaiting(review: false), .unavailable, on: tab),
                ["Club unavailable. This club isn’t available right now.", "at once"], "\(tab)")
        }
    }

    func testHomeUpdatedIsSaidWhenAnActiveOrPausedClubsHomeComesBack() {
        // handoff 3's `H01.loading.resolvedVO`, for every Home `getHome` gives.
        let homes: [TabShown] = [
            TabShown(home: ClubFixtures.waitingFriday), TabShown(home: ClubFixtures.quietFriday),
            .paused, .confirmDays(daysPerMember: 1), TabShown(home: ClubFixtures.noDaysMonday),
        ]
        for shown in homes {
            XCTAssertEqual(heard(.loading, shown, on: .home), ["Home updated.", "politely"])
            // Friends and Memories have no such words (FQ90).
            XCTAssertEqual(heard(.loading, shown, on: .friends), [], "\(shown)")
        }
    }

    func testFriendsAndMemoriesSayNothingWhenTheyComeBackAndFriendsFailureAtOnce() {
        // Friends and Memories have no "updated" words (FQ90); the roster's failure is said as
        // the list's is on Friends (handoff 7's `friends.error.title`).
        let roster = MemberList(
            serverClock: ServerClock(serverNow: .now, receivedAt: .now),
            club: ClubFixtures.sundayActive.ref, members: [], openRevision: nil)
        let friends = TabShown.friends(
            FriendsShown(roster, state: .active, deviceZone: TimeZone(identifier: "UTC")!))
        XCTAssertEqual(heard(.loading, friends, on: .friends), [])
        XCTAssertEqual(heard(.loading, .friendsNotStarted, on: .friends), [])
        XCTAssertEqual(heard(.loading, .memories(.firstDays), on: .memories), [])
        XCTAssertEqual(
            heard(.loading, .friendsFailed(.network), on: .friends),
            ["Couldn’t load Friends. Check your connection and try again.", "at once"])
        XCTAssertEqual(
            heard(.loading, .friendsFailed(.other), on: .friends),
            ["Couldn’t load Friends. Try again.", "at once"])
    }

    func testARefreshThatShowsHomeAgainSaysNothing() {
        // At 7 AM, at 1 AM or on returning to the app, Home is read again without its loading
        // shell (handoff 3's `loadingHome.cutoffTransitions`): the waiting card becomes the quiet
        // day, and the quiet day the next waiting card, in silence.
        let waiting = TabShown(home: ClubFixtures.waitingFriday)
        let quiet = TabShown(home: ClubFixtures.quietFriday)
        XCTAssertEqual(heard(waiting, quiet, on: .home), [])
        XCTAssertEqual(heard(quiet, TabShown(home: ClubFixtures.waitingSaturday), on: .home), [])
        XCTAssertEqual(heard(waiting, .paused, on: .home), [])
    }

    func testALostClubIsSaidAtOnceOnEveryTab() {
        // handoff 6's `denied.group.vo`, as a suspended club's denial is.
        for tab in ClubTab.allCases {
            XCTAssertEqual(
                heard(TabShown(home: ClubFixtures.waitingFriday), .lost, on: tab),
                ["This club is no longer available. Choose a club to continue.", "at once"],
                "\(tab)")
        }
    }

    func testChoosingAnotherClubSaysTheLoadingLabel() {
        XCTAssertEqual(
            heard(.awaiting(review: false), .loading, on: .home), ["Loading Home…", "politely"])
    }

    // MARK: Under a pushed screen

    /// What `TabAnnouncer` says at each of `seen`, in order, from the tabs' first showing.
    private func told(_ seen: [TabAnnouncer.Seen]) -> [[String]] {
        var announcer = TabAnnouncer()
        var old: TabAnnouncer.Seen?
        return seen.map { new in
            defer { old = new }
            guard let said = announcer.saw(new, after: old) else { return [] }
            return [said.words, said.politely ? "politely" : "at once"]
        }
    }

    private func home(_ shown: TabShown, covered: Bool = false) -> TabAnnouncer.Seen {
        TabAnnouncer.Seen(tab: .home, shown: shown, covered: covered)
    }

    func testAClubJoinedUnderAScreenIsSaidOnceTheScreenCloses() {
        // Home with no club; G03-waiting pushed; the list read again under it, now with the
        // club; Done.
        XCTAssertEqual(
            told([
                home(.noClub), home(.noClub, covered: true), home(.loading, covered: true),
                home(.awaiting(review: false), covered: true), home(.awaiting(review: false)),
            ]),
            [[], [], [], [], ["Home updated.", "politely"]])
    }

    func testAReadThatFailedUnderAScreenIsSaidAtOnceWhenItCloses() {
        XCTAssertEqual(
            told([
                home(.noClub), home(.noClub, covered: true), home(.loading, covered: true),
                home(.homeFailed(.network), covered: true), home(.homeFailed(.network)),
            ]).last,
            ["Couldn’t load Home. Check your connection and try again.", "at once"])
    }

    func testNothingIsSaidWhenHomeShowsWhatItShowedBefore() {
        // The list read again under G03-waiting, still with no club: only the invitation's row,
        // which no announcement names, is new.
        XCTAssertEqual(
            told([
                home(.noClub), home(.noClub, covered: true), home(.loading, covered: true),
                home(.noClub, covered: true), home(.noClub),
            ]),
            [[], [], [], [], []])
    }

    func testAListStillLoadingWhenTheScreenClosesSaysItsLabelThenWhatItLoads() {
        XCTAssertEqual(
            told([
                home(.noClub), home(.noClub, covered: true), home(.loading, covered: true),
                home(.loading), home(.awaiting(review: false)),
            ]),
            [[], [], [], ["Loading Home…", "politely"], ["Home updated.", "politely"]])
    }

    func testAPushOrACloseInTheSameUpdateAsAChangeIsReadOnce() {
        // Pushed as the list is read again, and closed as it answers.
        XCTAssertEqual(
            told([home(.noClub), home(.loading, covered: true), home(.awaiting(review: false))]),
            [[], [], ["Home updated.", "politely"]])
        // A screen that closes as the list is read again: the tab is seen loading.
        XCTAssertEqual(
            told([home(.noClub), home(.noClub, covered: true), home(.loading)]),
            [[], [], ["Loading Home…", "politely"]])
    }

    func testAddsPickerCoversTheTabItWasOpenedOnAsAPushedScreenDoes() {
        // + Add's picker over Home: a club chosen in its switcher loads Home under it, which is
        // said once the picker closes, not while it shows.
        XCTAssertFalse(TabAnnouncer.Seen.covered(.home, paths: [:], adding: false))
        XCTAssertTrue(TabAnnouncer.Seen.covered(.home, paths: [:], adding: true))
        XCTAssertTrue(TabAnnouncer.Seen.covered(.friends, paths: [.home: [.details]], adding: true))
        XCTAssertTrue(TabAnnouncer.Seen.covered(.home, paths: [.home: [.details]], adding: false))
        XCTAssertFalse(
            TabAnnouncer.Seen.covered(
                .home, paths: [.friends: [.details], .home: []], adding: false))
    }

    func testChangesWithNoScreenPushedAreSaidAsTheyCome() {
        XCTAssertEqual(
            told([home(.loading), home(.noClub), home(.loading), home(.failed(.network))]),
            [
                ["Loading Home…", "politely"], ["Home updated.", "politely"],
                ["Loading Home…", "politely"],
                ["Couldn’t load Home. Check your connection and try again.", "at once"],
            ])
    }

    func testChangingTabSaysNothing() {
        let friends = TabAnnouncer.Seen(tab: .friends, shown: .notInThisBuild, covered: false)
        XCTAssertEqual(
            told([home(.awaiting(review: false)), friends, home(.awaiting(review: false))]),
            [[], [], []])
    }

    func testTheLabSaysNothingUnderAScreenEither() {
        let lab = { (shown: TabShown) in TabAnnouncer.Seen(tab: nil, shown: shown, covered: false) }
        XCTAssertEqual(told([lab(.loading), lab(.noClub), lab(.failed(.network))]), [[], [], []])
    }
}

extension TabShown {
    /// What Home shows for active Sunday people with `home`.
    fileprivate init(home: RootModel.Home) {
        self.init(
            ClubFixtures.listed(ClubFixtures.sundayActive), selected: ClubFixtures.sundayActive,
            home: home, on: .home)
    }
}
