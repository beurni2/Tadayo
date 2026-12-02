import SwiftUI
import TadayoCore
import XCTest

@testable import Tadayo

/// Friends for an active or paused club and the upcoming day's header (`FriendsClub`,
/// `UpcomingDayScreen`; `docs/plans/ios-b2-friends.md` section 6), each state its frame's own
/// fixture (`FriendsRosters`): handoff 6's `F01-friends` (and handoff 3's `-dark`), 2.1's
/// `F01-friends-xl` and `F01-long-names`, handoff 6's `F01-friends-travelling` and
/// `F01-friends-first-days`, handoff 12's `F01-friends-unconfirmed` (frame 11) and `F01-paused`
/// (frame 13), and, built from spec, Friends loading and failed. Friends is the tab view the app
/// shows, its roster read by the model the tabs hold (`FriendsModel`, answered by `RosterOnly`);
/// the upcoming day is pushed onto a stack, as a row pushes it, so the system's Back shows. Then
/// what VoiceOver finds on each, where a row and See schedule lead, and the rows' geometry.
@MainActor
final class FriendsSnapshotTests: XCTestCase {
    func testF01Friends() async {
        await snap(FriendsRosters.book, named: "F01-friends", endXL: true)
    }

    func testF01LongNames() async {
        await snap(FriendsRosters.longNames, named: "F01-long-names", variants: [.light, .xl])
    }

    func testF01FriendsTravelling() async {
        // Ben in Auckland, 18 hours ahead of New York.
        await snap(
            FriendsRosters.book, device: FriendsRosters.auckland, named: "F01-friends-travelling",
            variants: [.light, .xl])
    }

    func testF01FriendsFirstDays() async {
        await snap(FriendsRosters.firstDays, named: "F01-friends-first-days", variants: [.light])
    }

    func testF01FriendsUnconfirmed() async {
        await snap(FriendsRosters.unconfirmed, named: "F01-friends-unconfirmed", variants: [.light])
    }

    func testF01Paused() async {
        await snap(
            FriendsRosters.paused, club: ClubFixtures.kitchenPaused, home: .paused,
            named: "F01-paused", variants: [.light, .dark])
    }

    func testF01Loading() {
        // The roster's read never answers: the tab's loading form, Friends' words.
        let model = FriendsModel(
            club: ClubFixtures.sundayActive, clubs: RosterOnly(.hangs),
            deviceZone: FriendsRosters.newYork)
        ScreenSnapshot.assert(
            tabs(model, club: ClubFixtures.sundayActive, home: ClubFixtures.waitingSaturday),
            named: "F01-loading", busy: true, variants: [.light])
    }

    func testF01Error() async {
        await snapFailed(.network, named: "F01-error")
    }

    func testF01ErrorRefused() async {
        await snapFailed(.notAllowed, named: "F01-error-refused")
    }

    func testF02UpcomingHeader() {
        // `F02-upcoming`'s top: Debby's Friday 13 November, from Debby's row on `F01-friends`.
        ScreenSnapshot.assert(upcoming(FriendsRosters.debbysFriday), named: "F02-upcoming-header")
    }

    func testF02UpcomingOwnHeader() {
        ScreenSnapshot.assert(
            upcoming(FriendsRosters.bensMonday), named: "F02-upcoming-own-header",
            variants: [.light])
    }

    func testF02UpcomingTravellingHeader() {
        // In Auckland, Debby's Friday opens at 1 AM on Saturday 14 November.
        ScreenSnapshot.assert(
            upcoming(FriendsRosters.debbysFriday, device: FriendsRosters.auckland),
            named: "F02-upcoming-travelling-header", variants: [.light, .xl])
    }

    // MARK: What VoiceOver finds on Friends

    func testEachDatedRowIsOneButtonReadInFullAndHintedWithItsOccasion() {
        let elements = AccessibilityElements.of(content(FriendsRosters.book))
        XCTAssertTrue(elements.contains { $0.label == "Friends" && $0.isHeader }, "\(elements)")
        XCTAssertTrue(elements.contains { $0.label == "Choose who it’s for." }, "\(elements)")
        let rows: [(String, String)] = [
            (
                "Ben, you. Monday, November 9, 2026. Opens at 7\u{202F}AM, New York.",
                "Open captions for your Monday."
            ),
            (
                "Maya. Tuesday, November 10, 2026. Opens at 7\u{202F}AM, New York.",
                "Open captions for Maya’s Tuesday."
            ),
            (
                "Alex. Wednesday, November 11, 2026. Opens at 7\u{202F}AM, New York.",
                "Open captions for Alex’s Wednesday."
            ),
            (
                "Sam. Thursday, November 12, 2026. Opens at 7\u{202F}AM, New York.",
                "Open captions for Sam’s Thursday."
            ),
            (
                "Debby. Friday, November 13, 2026. Opens at 7\u{202F}AM, New York.",
                "Open captions for Debby’s Friday."
            ),
            (
                "Nina. Saturday, November 7, 2026. Opens at 7\u{202F}AM, New York. Next up.",
                "Open captions for Nina’s Saturday."
            ),
        ]
        // The server's order, never the dates': Nina's Saturday, the soonest, stays last (spec
        // 09, FQ26).
        let read = elements.map(\.label).filter { label in rows.contains { $0.0 == label } }
        XCTAssertEqual(read, rows.map(\.0), "\(elements)")
        for (label, hint) in rows {
            let row = elements.first { $0.label == label }
            XCTAssertTrue(row?.traits.contains(.button) ?? false, "\(label): \(elements)")
            XCTAssertEqual(row?.hint, hint, "\(label): \(elements)")
        }
        // Nothing counts anyone (T33).
        XCTAssertFalse(elements.contains { $0.label.contains("member") }, "\(elements)")
    }

    func testTheFooterNamesTheClubsZoneAndSeeScheduleSaysWhereItLeads() {
        let elements = AccessibilityElements.of(content(FriendsRosters.book))
        XCTAssertTrue(elements.contains { $0.label == "New York" }, "\(elements)")
        let schedule = elements.first { $0.label == "See schedule" }
        XCTAssertTrue(schedule?.traits.contains(.button) ?? false, "\(elements)")
        XCTAssertEqual(schedule?.hint, "Open the club’s week.", "\(elements)")
    }

    func testTravellingRowsReadThePhonesOpeningFirstThenTheClubs() {
        let elements = AccessibilityElements.of(
            content(FriendsRosters.book, device: FriendsRosters.auckland))
        XCTAssertTrue(
            elements.contains {
                $0.label
                    == "Ben, you. Tuesday, November 10, 2026 at 1\u{202F}AM, Auckland; Monday, "
                    + "November 9, 2026 at 7\u{202F}AM, New York."
            }, "\(elements)")
        XCTAssertTrue(
            elements.contains {
                $0.label
                    == "Nina. Next up. Sunday, November 8, 2026 at 1\u{202F}AM, Auckland; "
                    + "Saturday, November 7, 2026 at 7\u{202F}AM, New York."
            }, "\(elements)")
        // The footer keeps the club's zone: the week it opens is the club's.
        XCTAssertTrue(elements.contains { $0.label == "New York" }, "\(elements)")
    }

    func testAMemberWithNoDateIsTheirNameAloneWithNothingToTap() {
        // T15, T49: no date, no reason, no hint and no button; Nina still Next up on Nina's row.
        let elements = AccessibilityElements.of(content(FriendsRosters.firstDays))
        for name in ["Ben, you", "Debby"] {
            let row = elements.first { $0.label == name }
            XCTAssertNotNil(row, "\(name): \(elements)")
            XCTAssertFalse(row?.traits.contains(.button) ?? true, "\(name): \(elements)")
            XCTAssertEqual(row?.hint ?? "", "", "\(name): \(elements)")
        }
        XCTAssertTrue(
            elements.contains {
                $0.label
                    == "Nina. Saturday, November 7, 2026. Opens at 7\u{202F}AM, New York. Next up."
            }, "\(elements)")
        XCTAssertFalse(
            elements.contains { $0.label.contains("confirm") || $0.label.contains("choos") },
            "\(elements)")
    }

    func testAPausedClubSaysNewDaysArePausedInTheSubtitlesPlace() {
        let elements = AccessibilityElements.of(
            content(FriendsRosters.paused, club: ClubFixtures.kitchenPaused, home: .paused))
        XCTAssertTrue(elements.contains { $0.label == "New days are paused." }, "\(elements)")
        XCTAssertFalse(elements.contains { $0.label == "Choose who it’s for." }, "\(elements)")
        XCTAssertTrue(elements.contains { $0.label == "Ben, you" }, "\(elements)")
        XCTAssertTrue(elements.contains { $0.label == "See schedule" }, "\(elements)")
    }

    func testAFailureOffersFriendsOwnRetry() {
        let view = TabContent(
            tab: .friends, clubs: ClubFixtures.listed(ClubFixtures.sundayActive),
            selected: ClubFixtures.sundayActive, home: ClubFixtures.waitingSaturday, name: "Ben",
            retry: {}, goHome: {}, friends: .failed(.network))
        let elements = AccessibilityElements.of(view)
        XCTAssertTrue(
            elements.contains {
                $0.label == "Couldn’t load Friends. Check your connection and try again."
                    && $0.isHeader
            }, "\(elements)")
        let retry = elements.first { $0.label == "Retry" && $0.traits.contains(.button) }
        XCTAssertEqual(retry?.hint, "Load Friends again.", "\(elements)")
        XCTAssertFalse(elements.contains { $0.label == "See schedule" }, "\(elements)")
    }

    // MARK: Where a row and See schedule lead

    func testARowOpensItsExactOccurrenceAndSeeScheduleTheWeek() {
        // T4: the row's own occurrence, by its id, never one worked out from a weekday.
        var opened: [UpcomingDay] = []
        var schedules = 0
        let view = content(
            FriendsRosters.book, open: { opened.append($0) }, openSchedule: { schedules += 1 })
        XCTAssertTrue(
            AccessibilityElements.activate(
                "Nina. Saturday, November 7, 2026. Opens at 7\u{202F}AM, New York. Next up.",
                in: view))
        XCTAssertEqual(opened.map(\.occurrence.id), ["occ_nina_2026-11-07"])
        XCTAssertEqual(opened.first?.club.id, "club_sunday")
        XCTAssertTrue(AccessibilityElements.activate("See schedule", in: view))
        XCTAssertEqual(schedules, 1)
        // A row with no date opens nothing.
        let firstDays = content(FriendsRosters.firstDays, open: { opened.append($0) })
        _ = AccessibilityElements.activate("Debby", in: firstDays)
        XCTAssertEqual(opened.count, 1)
    }

    /// Home's See captions opens the upcoming day for the occurrence Home's answer names as next,
    /// Nina's Saturday 7 November, by its id: never the past day beside it, Debby's Friday 6
    /// November (T4), and with the server's time that answer carried (T1).
    func testHomesSeeCaptionsOpensTheNextOccurrenceHomeNamed() {
        var opened: [UpcomingDay] = []
        let view = TabContent(
            tab: .home, clubs: ClubFixtures.listed(ClubFixtures.sundayActive),
            selected: ClubFixtures.sundayActive, home: ClubFixtures.waitingSaturday, name: "Ben",
            retry: {}, goHome: {}, openUpcoming: { opened.append($0) }
        )
        .environment(\.deviceZone, FriendsRosters.newYork)
        .environment(\.locale, Locale(identifier: "en_US"))
        XCTAssertTrue(AccessibilityElements.activate("See captions", in: view))
        XCTAssertEqual(opened.map(\.occurrence.id), ["occ_club_sunday_2026-11-07"])
        XCTAssertEqual(opened.first?.occurrence.star.displayName, "Nina")
        XCTAssertEqual(opened.first?.club.id, "club_sunday")
        XCTAssertEqual(
            opened.first?.serverNow, Date(timeIntervalSince1970: 1_794_031_260),
            "the server's time in Home's answer")
    }

    // MARK: What VoiceOver finds on the upcoming day

    func testTheUpcomingDayReadsItsOpeningAndNamesWhatShowsWhen() {
        let elements = AccessibilityElements.of(upcoming(FriendsRosters.debbysFriday))
        XCTAssertTrue(
            elements.contains {
                $0.label == "Opens Friday, November 13, 2026 at 7\u{202F}AM, New York."
                    && $0.isHeader
            }, "\(elements)")
        XCTAssertTrue(
            elements.contains {
                $0.label == "Captions now. Photos and videos open for this club on Friday."
            }, "\(elements)")
        XCTAssertTrue(elements.contains { $0.label == "Shared with Sunday people" }, "\(elements)")
        let add = elements.first { $0.label == "Add for Debby" }
        XCTAssertTrue(add?.traits.contains(.button) ?? false, "\(elements)")
        XCTAssertEqual(
            add?.hint,
            "Add to Debby’s Friday, opening Friday, November 13, 2026 at 7\u{202F}AM in "
                + "New York.",
            "\(elements)")
        for label in ["Your drops", "Private drafts"] {
            XCTAssertTrue(
                elements.contains { $0.label == label && $0.traits.contains(.button) },
                "\(label): \(elements)")
        }
    }

    func testTheViewersOwnUpcomingDayIsYourMonday() {
        let elements = AccessibilityElements.of(upcoming(FriendsRosters.bensMonday))
        // Handoff 6's `selfName`: the viewer's own day is theirs, never a name or a pronoun.
        XCTAssertTrue(elements.contains { $0.label == "Add to your Monday" }, "\(elements)")
        XCTAssertFalse(elements.contains { $0.label.contains("Ben") }, "\(elements)")
    }

    func testTheUpcomingDayAwayReadsThePhonesOpeningThenTheClubs() {
        let elements = AccessibilityElements.of(
            upcoming(FriendsRosters.debbysFriday, device: FriendsRosters.auckland))
        XCTAssertTrue(
            elements.contains {
                $0.label
                    == "Opens Saturday, November 14, 2026 at 1\u{202F}AM, Auckland; Friday, "
                    + "November 13, 2026 at 7\u{202F}AM, New York." && $0.isHeader
            }, "\(elements)")
        XCTAssertEqual(
            elements.first { $0.label == "Add for Debby" }?.hint,
            "Add to Debby’s Friday, opening Saturday, November 14, 2026 at 1\u{202F}AM in "
                + "Auckland; Friday, November 13, 2026 at 7\u{202F}AM in New York.",
            "\(elements)")
    }

    // MARK: Geometry

    func testTheRowsSitUnderPrivateDraftsAcrossTheColumn() {
        // Handoff 6's `friendsRow`: 353 wide, 20 in, at least 68 high, one under another; a row
        // with no date at least 52 high (`friendsRow.noOccurrence`).
        var layout = AccessibilityElements.layout(of: content(FriendsRosters.book))
        let ben = frame(
            "Ben, you. Monday, November 9, 2026. Opens at 7\u{202F}AM, New York.", in: layout)
        let maya = frame(
            "Maya. Tuesday, November 10, 2026. Opens at 7\u{202F}AM, New York.", in: layout)
        XCTAssertEqual(ben.minX, 20, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(ben.width, 353, accuracy: 0.5, "\(layout.elements)")
        XCTAssertGreaterThanOrEqual(ben.height, 68, "\(layout.elements)")
        XCTAssertEqual(maya.minY, ben.maxY, accuracy: 0.5, "\(layout.elements)")

        layout = AccessibilityElements.layout(of: content(FriendsRosters.unconfirmed))
        let named = frame("Ben, you", in: layout)
        XCTAssertGreaterThanOrEqual(named.height, 52, "\(layout.elements)")
        XCTAssertEqual(named.width, 353, accuracy: 0.5, "\(layout.elements)")
    }

    // MARK: Helpers

    private func frame(_ label: String, in layout: AccessibilityElements.Layout) -> CGRect {
        guard let found = layout.elements.first(where: { $0.label == label }) else {
            XCTFail("\(label) not found: \(layout.elements)")
            return .zero
        }
        return found.frame
    }

    /// Friends as the tab draws `list`'s roster, without the tab bar, for VoiceOver's reading.
    private func content(
        _ list: MemberList, club: ClubSummary = ClubFixtures.sundayActive,
        home: RootModel.Home = ClubFixtures.waitingSaturday,
        device: TimeZone = FriendsRosters.newYork,
        open: @escaping (UpcomingDay) -> Void = { _ in }, openSchedule: @escaping () -> Void = {}
    ) -> some View {
        TabContent(
            tab: .friends, clubs: ClubFixtures.listed(club), selected: club, home: home,
            name: "Ben", retry: {}, goHome: {},
            friends: .loaded(FriendsShown(list, state: club.state, deviceZone: device)),
            openUpcoming: open, openSchedule: openSchedule
        )
        .environment(\.deviceZone, device)
        .environment(\.locale, Locale(identifier: "en_US"))
    }

    /// The tab view the app shows, on Friends, with `model` the roster the tabs hold.
    private func tabs(
        _ model: FriendsModel, club: ClubSummary, home: RootModel.Home,
        device: TimeZone = FriendsRosters.newYork
    ) -> some View {
        TabsView(
            clubs: ClubFixtures.listed(club), selected: club, home: home, name: "Ben",
            selection: .friends, showsLab: false, retry: {}, friends: { model }, logOut: {}
        )
        // The simulator's own zone isn't the frames': each frame names the phone's.
        .environment(\.deviceZone, device)
    }

    /// `list`'s roster, read by the model before it's drawn, on the tab view.
    private func snap(
        _ list: MemberList, club: ClubSummary = ClubFixtures.sundayActive,
        home: RootModel.Home = ClubFixtures.waitingSaturday,
        device: TimeZone = FriendsRosters.newYork,
        named state: String, variants: [ScreenSnapshot.Variant] = ScreenSnapshot.Variant.allCases,
        endXL: Bool = false, testName: String = #function, line: UInt = #line
    ) async {
        let model = FriendsModel(
            club: club, clubs: RosterOnly(.answers(list)), deviceZone: device)
        await model.load()
        guard case .loaded = model.roster else {
            return XCTFail("the roster didn't load: \(model.roster)", line: line)
        }
        ScreenSnapshot.assert(
            tabs(model, club: club, home: home, device: device), named: state,
            variants: variants, endXL: endXL, testName: testName, line: line)
    }

    /// Friends after its read failed with `failure`: the failure stays until Retry
    /// (`FriendsModel.refresh`).
    private func snapFailed(
        _ failure: APIFailure, named state: String, testName: String = #function,
        line: UInt = #line
    ) async {
        let model = FriendsModel(
            club: ClubFixtures.sundayActive, clubs: RosterOnly(.fails(failure)),
            deviceZone: FriendsRosters.newYork)
        await model.load()
        guard case .failed = model.roster else {
            return XCTFail("the roster didn't fail: \(model.roster)", line: line)
        }
        ScreenSnapshot.assert(
            tabs(model, club: ClubFixtures.sundayActive, home: ClubFixtures.waitingSaturday),
            named: state, variants: [.light], testName: testName, line: line)
    }

    /// The upcoming day pushed onto a stack, as a Friends row pushes it.
    private func upcoming(_ day: UpcomingDay, device: TimeZone = FriendsRosters.newYork)
        -> some View
    {
        NavigationStack(path: .constant([ClubRoute.upcoming(day)])) {
            Color.clear
                .navigationDestination(for: ClubRoute.self) { _ in
                    UpcomingDayScreen(day: day)
                }
        }
        .environment(\.deviceZone, device)
        .environment(\.locale, Locale(identifier: "en_US"))
    }
}

/// The rosters the snapshots draw, each its frame's own fixture (book p12), Sunday people's members
/// in the server's order, Ben the viewer. The book's moment, 1:01 AM on Saturday 7 November 2026
/// in New York (`F01-friends-travelling`'s, and `F01-friends`' week): Ben's Monday 9, Maya's
/// Tuesday 10, Alex's Wednesday 11, Sam's Thursday 12 and Debby's Friday 13 November, and Nina's
/// Saturday 7, Next up (`F01-friends`, `F01-long-names` with 2.1's long names); its first days as
/// `G05-schedule-choose-own` has them, Ben and Debby by name alone (`F01-friends-first-days`);
/// before anyone has confirmed, everyone by name alone (`F01-friends-unconfirmed`); and Kitchen
/// table paused with Ben alone and no day announced, at 9:41 AM on Monday 16 November
/// (`F01-paused`). Each day opens at 7 AM in New York (noon UTC in November).
enum FriendsRosters {
    static let newYork = TimeZone(identifier: "America/New_York")!
    static let auckland = TimeZone(identifier: "Pacific/Auckland")!
    private static let saturday = Date(timeIntervalSince1970: 1_794_031_260)
    private static let monday = Date(timeIntervalSince1970: 1_794_840_060)
    private static let sunday = ClubFixtures.sundayActive.ref
    private static let kitchen = ClubFixtures.kitchenPaused.ref

    private static let week: [(name: String, day: Int)] = [
        ("Ben", 9), ("Maya", 10), ("Alex", 11), ("Sam", 12), ("Debby", 13), ("Nina", 7),
    ]

    private static func person(_ name: String, in club: ClubRef) -> Person {
        Person(
            membershipID: name.hasPrefix("Ben") ? club.myMembershipID : "mem_\(name.lowercased())",
            displayName: name, avatarVersion: nil)
    }

    /// `name`'s day on `day` November 2026, opening at 7 AM in New York.
    private static func day(_ name: String, _ day: Int, in club: ClubRef = sunday) -> Occurrence {
        let reveal = DateComponents(
            calendar: Calendar(identifier: .gregorian), timeZone: .gmt, year: 2026, month: 11,
            day: day, hour: 12
        ).date!
        let date = LocalDate(year: 2026, month: 11, day: day)!
        return Occurrence(
            id: "occ_\(name.lowercased())_\(date.iso)", clubID: club.id,
            star: person(name, in: club), localDate: date, revealAt: reveal,
            closeAt: reveal.addingTimeInterval(18 * 3600), phase: .collecting)
    }

    /// The members `names` in that order, each with the day `days` gives them, if any, and
    /// `nextUp` marked Next up.
    private static func list(
        _ names: [String], days: [String: Int], nextUp: String? = nil, club: ClubRef = sunday,
        at now: Date = saturday
    ) -> MemberList {
        MemberList(
            serverClock: ServerClock(serverNow: now, receivedAt: .now), club: club,
            members: names.enumerated().map { index, name in
                Member(
                    person: person(name, in: club), position: index + 1, cover: nil,
                    nextDay: days[name].map { day(name, $0, in: club) }, nextUp: name == nextUp)
            }, openRevision: nil)
    }

    static var book: MemberList {
        list(week.map(\.name), days: Dictionary(uniqueKeysWithValues: week), nextUp: "Nina")
    }

    static var longNames: MemberList {
        let names = [
            "Ben", "Maya", "Alexandria-Rose Mensah", "Sam", "Deborah-Anne Ouédraogo", "Nina",
        ]
        return list(
            names, days: Dictionary(uniqueKeysWithValues: zip(names, week.map(\.day))),
            nextUp: "Nina")
    }

    static var firstDays: MemberList {
        list(
            week.map(\.name), days: ["Maya": 10, "Alex": 11, "Sam": 12, "Nina": 7],
            nextUp: "Nina")
    }

    static var unconfirmed: MemberList {
        list(week.map(\.name), days: [:])
    }

    static var paused: MemberList {
        list(["Ben"], days: [:], club: kitchen, at: monday)
    }

    /// Debby's Friday 13 November, as Debby's row on `F01-friends` opens it.
    static var debbysFriday: UpcomingDay {
        UpcomingDay(occurrence: day("Debby", 13), club: sunday, serverNow: saturday)
    }

    /// Ben's own Monday 9 November.
    static var bensMonday: UpcomingDay {
        UpcomingDay(occurrence: day("Ben", 9), club: sunday, serverNow: saturday)
    }
}

/// The club calls for Friends' snapshots: the members answer as `Members` says, and every other
/// call is `NoClubs`'.
private struct RosterOnly: ClubService {
    enum Members {
        case answers(MemberList)
        case fails(APIFailure)
        case hangs
    }

    let members: Members
    private let none = UITestLaunch.NoClubs()

    init(_ members: Members) {
        self.members = members
    }

    func members(of clubID: String) async throws(APIFailure) -> MemberList {
        switch members {
        case .answers(let list): return list
        case .fails(let failure): throw failure
        case .hangs:
            try? await Task.sleep(for: .seconds(3600))
            throw .network
        }
    }

    func createClub(name: String, timezone: TimeZone, key: IdempotencyKey)
        async throws(APIFailure) -> ClubDetail
    { try await none.createClub(name: name, timezone: timezone, key: key) }

    func club(_ clubID: String) async throws(APIFailure) -> ClubDetail {
        try await none.club(clubID)
    }

    func schedule(of clubID: String) async throws(APIFailure) -> ClubWeek {
        try await none.schedule(of: clubID)
    }

    func propose(
        _ names: [String], in clubID: String, expectedRosterVersion: Int, key: IdempotencyKey
    ) async throws(APIFailure) -> RosterRevision {
        try await none.propose(
            names, in: clubID, expectedRosterVersion: expectedRosterVersion, key: key)
    }

    func createInvitation(for candidateID: String, in clubID: String, key: IdempotencyKey)
        async throws(APIFailure) -> InvitationLink
    { try await none.createInvitation(for: candidateID, in: clubID, key: key) }

    func revokeInvitation(_ invitationID: String) async throws(APIFailure) {
        try await none.revokeInvitation(invitationID)
    }

    func removeCandidate(_ candidateID: String) async throws(APIFailure) {
        try await none.removeCandidate(candidateID)
    }

    func rosterRevision(_ revisionID: String) async throws(APIFailure) -> RosterRevision {
        try await none.rosterRevision(revisionID)
    }

    func approve(_ revisionID: String, expectedVersion: Int, key: IdempotencyKey)
        async throws(APIFailure) -> RosterRevision
    { try await none.approve(revisionID, expectedVersion: expectedVersion, key: key) }

    func decline(_ revisionID: String, expectedVersion: Int, key: IdempotencyKey)
        async throws(APIFailure) -> RosterRevision
    { try await none.decline(revisionID, expectedVersion: expectedVersion, key: key) }

    func preview(_ token: InvitationToken) async throws(APIFailure) -> InvitationPreview {
        try await none.preview(token)
    }

    func accept(
        _ token: InvitationToken, revisionID: String, expectedVersion: Int, key: IdempotencyKey
    ) async throws(APIFailure) -> InvitationAcceptance {
        try await none.accept(
            token, revisionID: revisionID, expectedVersion: expectedVersion, key: key)
    }
}
