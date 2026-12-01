import SwiftUI
import TadayoCore
import UIKit
import XCTest

@testable import Tadayo

/// The club's week and its local-times sheet (`ClubWeekScreen`, `LocalTimesSheet`;
/// `docs/plans/ios-b2-club-week.md` section 6), each state its frame's own fixture (`Weeks`):
/// handoff 6's `G05-schedule` and `G05-schedule-choose-own`, and, built from spec, the viewer's
/// own confirmed row, a paused club's week and the loading and failure forms; handoff 6's
/// `G05-local-times` at handoff 12's moment (travelling, Debby's Friday open) and
/// `G05-local-times-same-zone`, and, built from spec, the sheet travelling with no day open
/// (handoff 5's frame), at home with a day open, loading and failed. The week is pushed onto a
/// stack, as Club details pushes it, so the system's Back shows as the frames draw it; the sheet
/// is drawn as its content, with its own bar. Then what VoiceOver finds on each, and the card's
/// and rows' geometry.
@MainActor
final class ClubWeekSnapshotTests: XCTestCase {
    func testG05Schedule() {
        snap(week(.loaded(Weeks.book)), named: "G05-schedule")
    }

    func testG05ScheduleChooseOwn() {
        snap(week(.loaded(Weeks.firstDays)), named: "G05-schedule-choose-own")
    }

    func testG05ScheduleOwnConfirmed() {
        snap(
            week(.loaded(Weeks.ownConfirmed)), named: "G05-schedule-own-confirmed",
            variants: [.light])
    }

    func testG05SchedulePaused() {
        snap(week(.loaded(Weeks.paused)), named: "G05-schedule-paused", variants: [.light])
    }

    func testG05ScheduleLoading() {
        snap(week(.loading), named: "G05-schedule-loading", busy: true, variants: [.light])
    }

    func testG05ScheduleFailed() {
        snap(week(.failed(.network)), named: "G05-schedule-failed", variants: [.light])
    }

    func testG05LocalTimes() {
        snap(sheet(.loaded(Weeks.travellingOpen)), named: "G05-local-times", endXL: true)
    }

    func testG05LocalTimesSameZone() {
        snap(sheet(.loaded(Weeks.atHome)), named: "G05-local-times-same-zone", endXL: true)
    }

    func testG05LocalTimesNext() {
        snap(sheet(.loaded(Weeks.travelling)), named: "G05-local-times-next", variants: [.light])
    }

    func testG05LocalTimesSameZoneOpen() {
        snap(
            sheet(.loaded(Weeks.atHomeOpen)), named: "G05-local-times-same-zone-open",
            variants: [.light])
    }

    func testG05LocalTimesEmpty() {
        snap(sheet(.loaded(Weeks.nobodyNext)), named: "G05-local-times-empty", variants: [.light])
    }

    func testG05LocalTimesLoading() {
        snap(sheet(.loading), named: "G05-local-times-loading", busy: true, variants: [.light])
    }

    func testG05LocalTimesFailed() {
        snap(sheet(.failed(.refused)), named: "G05-local-times-failed", variants: [.light])
    }

    // MARK: What VoiceOver finds on the week

    func testTheWeekReadsItsHeadingTheClubAndEachDay() {
        let elements = AccessibilityElements.of(week(.loaded(Weeks.book)))
        XCTAssertTrue(
            elements.contains { $0.label == "The club’s week" && $0.isHeader }, "\(elements)")
        XCTAssertTrue(
            elements.contains {
                $0.label == "Sunday people. New York. 7\u{202F}AM to 1\u{202F}AM the next morning."
            }, "\(elements)")
        for label in [
            "Monday. Ben, you. Confirmed.", "Tuesday. Maya. Confirmed.",
            "Wednesday. Alex. Confirmed.", "Thursday. Sam. Confirmed.",
            "Friday. Debby. Confirmed.", "Saturday. Nina. Confirmed.",
            "Sunday. Revisit. No reveal scheduled.",
        ] {
            let row = elements.first { $0.label == label }
            XCTAssertNotNil(row, "\(label): \(elements)")
            XCTAssertFalse(row?.traits.contains(.button) ?? true, "\(label): \(elements)")
        }
        let local = elements.first { $0.label == "View local times" }
        XCTAssertTrue(local?.traits.contains(.button) ?? false, "\(elements)")
        XCTAssertEqual(
            local?.hint, "Show dated opening and closing times in New York.", "\(elements)")
        XCTAssertFalse(elements.contains { $0.label.hasPrefix("Choose your") }, "\(elements)")
    }

    func testViewLocalTimesNamesThePhonesZoneFirstWhenTravelling() {
        let elements = AccessibilityElements.of(
            week(.loaded(Weeks.book), device: Weeks.london))
        XCTAssertEqual(
            elements.first { $0.label == "View local times" }?.hint,
            "Show dated opening and closing times in London and New York.", "\(elements)")
    }

    func testInTheFirstDaysChooseYourDayOpensThePickerAndNoUnconfirmedDayIsNamed() {
        var opened = 0
        let view = week(.loaded(Weeks.firstDays), openPicker: { opened += 1 })
        let elements = AccessibilityElements.of(view)
        let choose = elements.first { $0.label == "Choose your day" }
        XCTAssertTrue(choose?.traits.contains(.button) ?? false, "\(elements)")
        XCTAssertEqual(choose?.hint ?? "", "", "\(elements)")
        XCTAssertTrue(
            elements.contains { $0.label == "Monday. No reveal scheduled." }, "\(elements)")
        XCTAssertTrue(
            elements.contains { $0.label == "Friday. No reveal scheduled." }, "\(elements)")
        XCTAssertFalse(elements.contains { $0.label.contains("Debby") }, "\(elements)")
        XCTAssertFalse(elements.contains { $0.label.contains("Ben") }, "\(elements)")
        XCTAssertTrue(AccessibilityElements.activate("Choose your day", in: view))
        XCTAssertEqual(opened, 1)
    }

    func testWithTwoDaysEachItSaysChooseYourDays() {
        let elements = AccessibilityElements.of(week(.loaded(Weeks.firstDaysPair)))
        XCTAssertTrue(elements.contains { $0.label == "Choose your days" }, "\(elements)")
    }

    func testAContestedDayReadsContestedAndNamesNobody() {
        let elements = AccessibilityElements.of(week(.loaded(Weeks.contested)))
        XCTAssertTrue(
            elements.contains { $0.label == "Friday. Contested. No reveal scheduled." },
            "\(elements)")
        XCTAssertFalse(elements.contains { $0.label.contains("Debby") }, "\(elements)")
        XCTAssertFalse(elements.contains { $0.label.contains("Nina") }, "\(elements)")
    }

    func testOnceConfirmedOnlyTheViewersOwnRowOpensThePicker() {
        var opened = 0
        let view = week(.loaded(Weeks.ownConfirmed), openPicker: { opened += 1 })
        let elements = AccessibilityElements.of(view)
        let own = elements.first { $0.label == "Monday. Ben, you. Confirmed." }
        XCTAssertTrue(own?.traits.contains(.button) ?? false, "\(elements)")
        XCTAssertEqual(own?.hint, "View your confirmed Monday.", "\(elements)")
        let maya = elements.first { $0.label == "Tuesday. Maya. Confirmed." }
        XCTAssertFalse(maya?.traits.contains(.button) ?? true, "\(elements)")
        XCTAssertFalse(elements.contains { $0.label.hasPrefix("Choose your") }, "\(elements)")
        XCTAssertTrue(AccessibilityElements.activate("Monday. Ben, you. Confirmed.", in: view))
        XCTAssertEqual(opened, 1)
    }

    func testAPausedClubsWeekSaysNewDaysArePaused() {
        let elements = AccessibilityElements.of(week(.loaded(Weeks.paused)))
        XCTAssertTrue(elements.contains { $0.label == "New days are paused." }, "\(elements)")
        XCTAssertTrue(
            elements.contains { $0.label == "Monday. Ben, you. Confirmed." }, "\(elements)")
        let active = AccessibilityElements.of(week(.loaded(Weeks.book)))
        XCTAssertFalse(active.contains { $0.label == "New days are paused." }, "\(active)")
    }

    func testTheLoadingAndFailureFormsSayWhatTheyRead() {
        var elements = AccessibilityElements.of(week(.loading))
        XCTAssertTrue(elements.contains { $0.label == "Loading the club’s week…" }, "\(elements)")
        elements = AccessibilityElements.of(week(.failed(.network)))
        XCTAssertTrue(
            elements.contains { $0.label == "Couldn’t load the club’s week." }, "\(elements)")
        let retry = elements.first { $0.label == "Retry" }
        XCTAssertEqual(retry?.hint, "Try loading the club’s week again.", "\(elements)")
    }

    // MARK: What VoiceOver finds on the sheet

    func testTravellingEachBlockReadsYourTimeThenClubTimeTheOpenDayFirst() {
        let elements = AccessibilityElements.of(sheet(.loaded(Weeks.travellingOpen)))
        let blocks = elements.filter { $0.label.contains(". Opens ") }
        XCTAssertEqual(
            blocks.map { String($0.label.prefix { $0 != "." }) },
            [
                "Open now", "Nina’s Saturday", "Your Monday", "Maya’s Tuesday", "Alex’s Wednesday",
                "Sam’s Thursday",
            ], "\(elements)")
        XCTAssertEqual(
            blocks.first?.label,
            "Open now. Debby’s Friday. Your time, London. "
                + "Opens Friday, November 6, 2026 at 12\u{202F}PM. "
                + "Closes Saturday, November 7, 2026 at 6\u{202F}AM. Club time, New York. "
                + "Opens Friday, November 6, 2026 at 7\u{202F}AM. "
                + "Closes Saturday, November 7, 2026 at 1\u{202F}AM.", "\(elements)")
        XCTAssertTrue(
            elements.contains { $0.label == "Times in your time zone" && $0.isHeader },
            "\(elements)")
        XCTAssertTrue(elements.contains { $0.label == "Sunday people" }, "\(elements)")
        XCTAssertTrue(elements.contains { $0.label == "Done" }, "\(elements)")
    }

    func testAtHomeEachBlockReadsOneZone() {
        let elements = AccessibilityElements.of(sheet(.loaded(Weeks.atHome)))
        let blocks = elements.filter { $0.label.contains(". Opens ") }
        XCTAssertEqual(blocks.count, 6, "\(elements)")
        XCTAssertEqual(
            blocks.first?.label,
            "Nina’s Saturday. Club and your time, New York. "
                + "Opens Saturday, November 7, 2026 at 7\u{202F}AM. "
                + "Closes Sunday, November 8, 2026 at 1\u{202F}AM.", "\(elements)")
        XCTAssertEqual(
            blocks.last.map { String($0.label.prefix { $0 != "." }) }, "Debby’s Friday",
            "\(elements)")
    }

    func testWithNoDayToShowTheSheetSaysNoRevealIsScheduled() {
        let elements = AccessibilityElements.of(sheet(.loaded(Weeks.nobodyNext)))
        XCTAssertTrue(elements.contains { $0.label == "No reveal scheduled" }, "\(elements)")
        XCTAssertFalse(elements.contains { $0.label.contains("Opens ") }, "\(elements)")
        // A sheet with days says nothing of the kind.
        let full = AccessibilityElements.of(sheet(.loaded(Weeks.atHome)))
        XCTAssertFalse(full.contains { $0.label == "No reveal scheduled" }, "\(full)")
    }

    func testTheSheetsLoadingAndFailureFormsSayWhatTheyRead() {
        var elements = AccessibilityElements.of(sheet(.loading))
        XCTAssertTrue(elements.contains { $0.label == "Loading times…" }, "\(elements)")
        elements = AccessibilityElements.of(sheet(.failed(.refused)))
        XCTAssertTrue(elements.contains { $0.label == "Couldn’t load times." }, "\(elements)")
        XCTAssertEqual(
            elements.first { $0.label == "Retry" }?.hint, "Try loading times again.",
            "\(elements)")
    }

    // MARK: Geometry

    func testTheCardAndTheRowsSitAsTheFrameDrawsThem() {
        // `G05-schedule-choose-own`: the card 50 high across the 353-point column, 20 in; the
        // rows 16 under it, each 48 high with no gap.
        var layout = AccessibilityElements.layout(of: week(.loaded(Weeks.firstDays)))
        let card = frame("Choose your day", in: layout)
        let monday = frame("Monday. No reveal scheduled.", in: layout)
        let tuesday = frame("Tuesday. Maya. Confirmed.", in: layout)
        XCTAssertEqual(card.minX, 20, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(card.width, 353, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(card.height, 50, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(monday.minY - card.maxY, 16, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(monday.height, 48, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(tuesday.minY, monday.maxY, accuracy: 0.5, "\(layout.elements)")

        // The own row with its chevron keeps the row's 48 and the column's width.
        layout = AccessibilityElements.layout(of: week(.loaded(Weeks.ownConfirmed)))
        let own = frame("Monday. Ben, you. Confirmed.", in: layout)
        XCTAssertEqual(own.height, 48, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(own.width, 353, accuracy: 0.5, "\(layout.elements)")
    }

    func testTheSheetsHeadingSitsInItsContentAndWrapsAtTheLargestText() {
        // Handoff 6's frames: the heading under a bar holding only Done, the club's name 16 under
        // it, both 20 in.
        var layout = AccessibilityElements.layout(of: sheet(.loaded(Weeks.atHome)))
        var heading = frame("Times in your time zone", in: layout)
        let name = frame("Sunday people", in: layout)
        let done = frame("Done", in: layout)
        XCTAssertEqual(heading.minX, 20, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(name.minX, 20, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(name.minY - heading.maxY, 16, accuracy: 0.5, "\(layout.elements)")
        XCTAssertGreaterThan(heading.minY, done.maxY, "\(layout.elements)")

        // At the largest text it wraps, whole, inside the column: a native large title cut it
        // to "Times in yo…" (`ios` run 46614099436).
        layout = AccessibilityElements.layout(
            of: sheet(.loaded(Weeks.atHome)).dynamicTypeSize(.accessibility5))
        heading = frame("Times in your time zone", in: layout)
        let line = frame("Sunday people", in: layout).height
        XCTAssertLessThanOrEqual(heading.maxX, 373.5, "\(layout.elements)")
        XCTAssertGreaterThan(heading.height, 2 * line, "\(layout.elements)")
    }

    // MARK: Helpers

    private func frame(_ label: String, in layout: AccessibilityElements.Layout) -> CGRect {
        guard let found = layout.elements.first(where: { $0.label == label }) else {
            XCTFail("\(label) not found: \(layout.elements)")
            return .zero
        }
        return found.frame
    }

    private func week(
        _ state: ClubWeekModel.Week, device: TimeZone = Weeks.newYork,
        openPicker: @escaping () -> Void = {}
    ) -> some View {
        NavigationStack(path: .constant([ClubRoute.schedule])) {
            Color.clear
                .navigationDestination(for: ClubRoute.self) { _ in
                    ClubWeekScreen(
                        week: state, deviceZone: device, retry: {}, openPicker: openPicker)
                }
        }
    }

    private func sheet(_ times: ClubWeekModel.Times) -> some View {
        LocalTimesSheet(times: times, club: "Sunday people", retry: {})
    }

    private func snap(
        _ view: some View, named state: String, busy: Bool = false,
        variants: [ScreenSnapshot.Variant] = ScreenSnapshot.Variant.allCases,
        endXL: Bool = false, testName: String = #function, line: UInt = #line
    ) {
        ScreenSnapshot.assert(
            view, named: state, busy: busy, variants: variants, endXL: endXL, testName: testName,
            line: line)
    }
}

/// The weeks and local times the snapshots draw, each its frame's own fixture (book p12): Sunday
/// people's book week (`G05-schedule`), its first days with Ben and Debby still choosing
/// (`G05-schedule-choose-own`) or Ben confirmed, a contest Ben isn't in, the pair choosing two
/// days each, and Kitchen table paused with Ben alone; and the local times at handoff 12's moment,
/// 2:41 PM on Friday 6 November 2026 in London, Debby's Friday open, and at handoff 6's same-zone
/// moment, 1:01 AM on Saturday 7 November 2026 in New York, no day open. Ben is the viewer.
/// Every fixture's `server_now` is handoff 12's moment, 14:41 UTC on 6 November 2026; neither
/// screen reads it (the week draws `current` as given, and the sheet takes the open day from the
/// club and each next day from the members, as the server sends them), so the same-zone moment
/// lives in its fixtures' data.
private enum Weeks {
    static let newYork = TimeZone(identifier: "America/New_York")!
    static let london = TimeZone(identifier: "Europe/London")!
    private static let now = Date(timeIntervalSince1970: 1_793_976_060)
    private static let names = ["Ben", "Maya", "Alex", "Sam", "Debby", "Nina"]

    private static func person(_ name: String) -> Person {
        Person(membershipID: "mem_\(name.lowercased())", displayName: name, avatarVersion: nil)
    }

    /// The week `current` gives, Monday to Saturday (nil for a day nobody holds), in `club`, with
    /// `picking`'s proposal open, as `state` has the club.
    private static func shown(
        _ current: [String?], picking: ClubFixtures.Picking? = nil,
        club: ClubRef = ClubFixtures.pickOneDay.club, state: ClubState = .active
    ) -> ClubWeekShown {
        let assignments = zip(Weekday.allCases, current).compactMap { day, name in
            name.map { WeekdayAssignment(weekday: day, person: person($0)) }
        }
        let week = ClubWeek(
            serverClock: ServerClock(serverNow: now, receivedAt: .now),
            club: picking?.club ?? club, assignments: assignments)
        return ClubWeekShown(
            ClubSchedule(week: week, proposal: picking?.shown.proposal), state: state)
    }

    /// `G05-schedule`: the book's week, one day each, no proposal open.
    static var book: ClubWeekShown { shown(names) }

    /// `G05-schedule-choose-own`: Maya, Alex, Sam and Nina confirmed; Ben and Debby choosing.
    static var firstDays: ClubWeekShown {
        shown(
            [nil, "Maya", "Alex", "Sam", nil, "Nina"],
            picking: ClubFixtures.picking([
                .yours(suggested: true), .taken("Maya"), .taken("Alex"), .taken("Sam"),
                .held("Debby"), .taken("Nina"),
            ]))
    }

    /// Ben confirmed Monday; Debby still chooses.
    static var ownConfirmed: ClubWeekShown {
        shown(
            ["Ben", "Maya", "Alex", "Sam", nil, "Nina"],
            picking: ClubFixtures.picking(
                [
                    .yours(firstDate: 9), .taken("Maya"), .taken("Alex"), .taken("Sam"),
                    .held("Debby"), .taken("Nina"),
                ], confirmed: true))
    }

    /// Ben chooses Monday; Debby and Nina both hold Friday, which Ben sees contested.
    static var contested: ClubWeekShown {
        shown(
            [nil, "Maya", "Alex", "Sam", nil, nil],
            picking: ClubFixtures.picking([
                .yours(), .taken("Maya"), .taken("Alex"), .taken("Sam"), .noReveal, .free(),
            ]))
    }

    /// The pair's first days, two days each, Ben choosing.
    static var firstDaysPair: ClubWeekShown {
        shown(
            [nil, "Debby", nil, nil, "Debby", nil],
            picking: ClubFixtures.picking(
                [.yours(), .taken("Debby"), .free(), .yours(), .taken("Debby"), .free()], days: 2))
    }

    /// Kitchen table paused, Ben its only member, Ben's Monday the week in force.
    static var paused: ClubWeekShown {
        shown(
            ["Ben", nil, nil, nil, nil, nil],
            club: ClubRef(
                id: "club_kitchen", name: "Kitchen table", timezone: "America/New_York",
                myMembershipID: "mem_ben"), state: .paused)
    }

    // MARK: Local times

    private static let club = ClubRef(
        id: "club_sunday", name: "Sunday people", timezone: "America/New_York",
        myMembershipID: "mem_ben")

    /// `name`'s day on `day` November 2026: 7 AM there in New York to 1 AM the next morning
    /// (12:00 to 06:00 UTC the next day, in November's Eastern Standard Time).
    private static func day(_ name: String, _ day: Int, open: Bool = false) -> Occurrence {
        let reveal = DateComponents(
            calendar: Calendar(identifier: .gregorian), timeZone: .gmt, year: 2026, month: 11,
            day: day, hour: 12
        ).date!
        return Occurrence(
            id: "occ_\(name.lowercased())_\(day)", clubID: club.id, star: person(name),
            localDate: LocalDate(year: 2026, month: 11, day: day)!, revealAt: reveal,
            closeAt: reveal.addingTimeInterval(18 * 3600), phase: open ? .open : .collecting)
    }

    /// The members with their next days, in the roster's order.
    private static func members(_ next: [String: Int]) -> MemberList {
        MemberList(
            serverClock: ServerClock(serverNow: now, receivedAt: .now), club: club,
            members: names.enumerated().map { index, name in
                Member(
                    person: person(name), position: index + 1, cover: index + 1,
                    nextDay: next[name].map { day(name, $0) }, nextUp: false)
            }, openRevision: nil)
    }

    /// Each member's next day, the same at both moments: during Debby's open Friday 6 November
    /// (handoff 12's) and at 1:01 AM on Saturday 7 November in New York (handoff 6's same-zone
    /// one), Nina's Saturday first and Debby's next Friday, 13 November, last.
    private static let roster = members([
        "Ben": 9, "Maya": 10, "Alex": 11, "Sam": 12, "Debby": 13, "Nina": 7,
    ])

    /// Handoff 12's moment, Ben in London: the open Friday first, then the others' next days,
    /// Debby's own next Friday left out (FQ83).
    static var travellingOpen: LocalTimes {
        LocalTimes(members: roster, openDay: day("Debby", 6, open: true), deviceZone: london)
    }

    static var atHomeOpen: LocalTimes {
        LocalTimes(members: roster, openDay: day("Debby", 6, open: true), deviceZone: newYork)
    }

    /// Handoff 6's same-zone moment, Ben at home: each member's next day, Debby's last.
    static var atHome: LocalTimes {
        LocalTimes(members: roster, openDay: nil, deviceZone: newYork)
    }

    static var travelling: LocalTimes {
        LocalTimes(members: roster, openDay: nil, deviceZone: london)
    }

    /// The club's first days before anyone has confirmed: no day open and nobody's next day.
    static var nobodyNext: LocalTimes {
        LocalTimes(members: members([:]), openDay: nil, deviceZone: newYork)
    }
}
