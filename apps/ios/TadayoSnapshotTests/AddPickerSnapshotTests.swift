import SwiftUI
import TadayoCore
import XCTest

@testable import Tadayo

/// What + Add opens (`AddPicker`; `docs/plans/ios-b2-add-picker.md` section 6), each state its
/// frame's own fixture (`FriendsRosters`, Friends' rosters, as the picker lists Friends' rows):
/// 2.1's `C01-picker`, every member dated; handoff 12's `C01-picker-first-days` (frame 18) and
/// its `-xl` (frame 22), Ben and Debby by name alone; handoff 12's `C01-drafts-only` (frame 17);
/// and, built from spec, the picker while its roster loads and after the read failed. Each draws
/// the sheet's content on its own, from the sheet's top: `ScreenSnapshot` draws the host's own
/// view, which a presented sheet isn't part of, so the dimmed tab behind it and the sheet's
/// corners, which the system draws, are a known difference, as for the switcher
/// (`ClubSwitcherSnapshotTests`). Then what VoiceOver finds on each, where each row and button
/// leads, and the picker's geometry.
@MainActor
final class AddPickerSnapshotTests: XCTestCase {
    func testC01Picker() {
        ScreenSnapshot.assert(picker(people(FriendsRosters.book)), named: "C01-picker", endXL: true)
    }

    func testC01PickerFirstDays() {
        ScreenSnapshot.assert(
            picker(people(FriendsRosters.firstDays)), named: "C01-picker-first-days",
            variants: [.light, .xl])
    }

    func testC01DraftsOnly() {
        ScreenSnapshot.assert(picker(.draftsOnly), named: "C01-drafts-only", variants: [.light])
    }

    func testC01PickerLoading() {
        ScreenSnapshot.assert(
            picker(.loading), named: "C01-picker-loading", busy: true, variants: [.light])
    }

    func testC01PickerFailed() {
        ScreenSnapshot.assert(
            picker(.failed(.network)), named: "C01-picker-failed", variants: [.light])
    }

    // MARK: What VoiceOver finds

    func testTheHeadingTheDraftsAndTheClubComeFirstEachSayingWhatItDoes() {
        let elements = AccessibilityElements.of(picker(people(FriendsRosters.book)))
        XCTAssertTrue(elements.contains { $0.label == "Add a drop" }, "\(elements)")
        XCTAssertTrue(
            elements.contains { $0.label == "Who is it for?" && $0.isHeader }, "\(elements)")
        let buttons: [(String, String)] = [
            ("Cancel", ""),
            ("Private draft", "Start a private draft. Only you can see this."),
            ("Open my drafts", ""),
            ("Sunday people", "Choose a club."),
        ]
        for (label, hint) in buttons {
            let button = elements.first { $0.label == label }
            XCTAssertTrue(button?.traits.contains(.button) ?? false, "\(label): \(elements)")
            XCTAssertEqual(button?.hint ?? "", hint, "\(label): \(elements)")
        }
        // The heading, Private draft, Open my drafts, the club, then the roster, in that order.
        let order = [
            "Who is it for?", "Private draft", "Open my drafts", "Sunday people",
            "Ben, you. Monday, November 9, 2026. Opens at 7\u{202F}AM, New York.",
        ].map { label in elements.firstIndex { $0.label == label } ?? -1 }
        XCTAssertEqual(order, order.sorted(), "\(elements)")
        XCTAssertFalse(order.contains(-1), "\(elements)")
    }

    func testEachDatedRowIsOneButtonReadInFullAndHintedThatItChooses() {
        let elements = AccessibilityElements.of(picker(people(FriendsRosters.book)))
        let rows = [
            "Ben, you. Monday, November 9, 2026. Opens at 7\u{202F}AM, New York.",
            "Maya. Tuesday, November 10, 2026. Opens at 7\u{202F}AM, New York.",
            "Alex. Wednesday, November 11, 2026. Opens at 7\u{202F}AM, New York.",
            "Sam. Thursday, November 12, 2026. Opens at 7\u{202F}AM, New York.",
            "Debby. Friday, November 13, 2026. Opens at 7\u{202F}AM, New York.",
            "Nina. Saturday, November 7, 2026. Opens at 7\u{202F}AM, New York. Next up.",
        ]
        // The server's order, never the dates': Nina's Saturday, the soonest, stays last, Next up
        // where Nina is (handoff 12's frame 18; spec 09, FQ26).
        let read = elements.map(\.label).filter { rows.contains($0) }
        XCTAssertEqual(read, rows, "\(elements)")
        for label in rows {
            let row = elements.first { $0.label == label }
            XCTAssertTrue(row?.traits.contains(.button) ?? false, "\(label): \(elements)")
            XCTAssertEqual(row?.hint, "Choose this person and date.", "\(label): \(elements)")
        }
        // Nothing counts anyone or says who hasn't confirmed (T33, T15).
        XCTAssertFalse(
            elements.contains {
                $0.label.contains("member") || $0.label.contains("confirm")
                    || $0.label.contains("choos")
            }, "\(elements)")
    }

    func testAMemberWithNoDateIsTheirNameAloneWithNothingToChoose() {
        // T15, T49: no date, no reason, no hint and no button (handoff 12's
        // `rootTabs.Add.missingDate`).
        let elements = AccessibilityElements.of(picker(people(FriendsRosters.firstDays)))
        for name in ["Ben, you", "Debby"] {
            let row = elements.first { $0.label == name }
            XCTAssertNotNil(row, "\(name): \(elements)")
            XCTAssertFalse(row?.traits.contains(.button) ?? true, "\(name): \(elements)")
            XCTAssertEqual(row?.hint ?? "", "", "\(name): \(elements)")
        }
        let nina = elements.first {
            $0.label == "Nina. Saturday, November 7, 2026. Opens at 7\u{202F}AM, New York. Next up."
        }
        XCTAssertTrue(nina?.traits.contains(.button) ?? false, "\(elements)")
    }

    func testAwayTheRowsReadThePhonesOpeningFirstThenTheClubs() {
        let elements = AccessibilityElements.of(
            picker(people(FriendsRosters.book, device: FriendsRosters.auckland)))
        let nina = elements.first {
            $0.label
                == "Nina. Next up. Sunday, November 8, 2026 at 1\u{202F}AM, Auckland; Saturday, "
                + "November 7, 2026 at 7\u{202F}AM, New York."
        }
        XCTAssertEqual(nina?.hint, "Choose this person and date.", "\(elements)")
    }

    func testWithNothingToAddToOnlyTheDraftsShow() {
        // Handoff 12's frame 17: "no blank person list, disabled club panel or invitation task".
        let elements = AccessibilityElements.of(picker(.draftsOnly))
        XCTAssertTrue(elements.contains { $0.label == "Private draft" }, "\(elements)")
        XCTAssertTrue(elements.contains { $0.label == "Open my drafts" }, "\(elements)")
        XCTAssertFalse(elements.contains { $0.label == "Sunday people" }, "\(elements)")
        XCTAssertFalse(elements.contains { $0.label.hasPrefix("Ben") }, "\(elements)")
        XCTAssertFalse(elements.contains { $0.label == "Retry" }, "\(elements)")
    }

    func testWhileTheRosterLoadsFriendsWordsShowUnderTheDrafts() {
        let elements = AccessibilityElements.of(picker(.loading))
        XCTAssertTrue(elements.contains { $0.label == "Private draft" }, "\(elements)")
        XCTAssertTrue(elements.contains { $0.label == "Loading Friends…" }, "\(elements)")
        XCTAssertFalse(elements.contains { $0.label == "Sunday people" }, "\(elements)")
    }

    func testAFailureSaysWhyUnderTheDraftsAndOffersFriendsRetry() {
        for (failure, line) in [
            (FriendsModel.Failure.network, "Check your connection and try again."),
            (.refused, "Try again."),
        ] {
            let elements = AccessibilityElements.of(picker(.failed(failure)))
            XCTAssertTrue(
                elements.contains { $0.label == "Couldn’t load Friends. \(line)" },
                "\(failure): \(elements)")
            let retry = elements.first { $0.label == "Retry" && $0.traits.contains(.button) }
            XCTAssertEqual(retry?.hint, "Load Friends again.", "\(failure): \(elements)")
            XCTAssertTrue(
                elements.contains { $0.label == "Private draft" }, "\(failure): \(elements)")
            // No club panel while there's no roster to offer (the needs list's item 115).
            XCTAssertFalse(
                elements.contains { $0.label == "Sunday people" }, "\(failure): \(elements)")
        }
    }

    // MARK: Where each row and button leads

    func testADatedRowChoosesItsExactOccurrenceAndANamedRowNothing() {
        // T4: the row's own occurrence, by its id, never one worked out from a weekday.
        var chosen: [Occurrence] = []
        let view = picker(people(FriendsRosters.firstDays), choose: { chosen.append($0) })
        XCTAssertTrue(
            AccessibilityElements.activate(
                "Nina. Saturday, November 7, 2026. Opens at 7\u{202F}AM, New York. Next up.",
                in: view))
        XCTAssertTrue(
            AccessibilityElements.activate(
                "Maya. Tuesday, November 10, 2026. Opens at 7\u{202F}AM, New York.", in: view))
        XCTAssertEqual(chosen.map(\.id), ["occ_nina_2026-11-07", "occ_maya_2026-11-10"])
        _ = AccessibilityElements.activate("Debby", in: view)
        _ = AccessibilityElements.activate("Ben, you", in: view)
        XCTAssertEqual(chosen.count, 2, "a row with no date chooses nothing")
    }

    func testTheClubOpensTheSwitcherAndRetryReadsAgain() async {
        // Cancel, in the system's bar, is `FriendsUITests`' (it closes the sheet).
        var switched = 0
        let view = picker(people(FriendsRosters.book), chooseClub: { switched += 1 })
        XCTAssertTrue(AccessibilityElements.activate("Sunday people", in: view))
        XCTAssertEqual(switched, 1)

        let retried = expectation(description: "Retry reads the roster again")
        let failed = picker(.failed(.network), retry: { retried.fulfill() })
        XCTAssertTrue(AccessibilityElements.activate("Retry", in: failed))
        await fulfillment(of: [retried], timeout: 2)
    }

    // MARK: Geometry

    func testTheColumnKeepsFrame18sGaps() {
        // Handoff 12's frame 18: the heading, 32 to Private draft (353 wide, 20 in, at least 80
        // high), 8 to Open my drafts' 46-high row, 32 to the club panel (at least 72 high), 24 to
        // the first row (`AddGap`).
        let layout = AccessibilityElements.layout(of: picker(people(FriendsRosters.firstDays)))
        let title = frame("Who is it for?", in: layout)
        let draft = frame("Private draft", in: layout)
        let drafts = frame("Open my drafts", in: layout)
        let club = frame("Sunday people", in: layout)
        let ben = frame("Ben, you", in: layout)
        XCTAssertEqual(title.minX, 20, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(draft.minY - title.maxY, 32, accuracy: 1, "\(layout.elements)")
        XCTAssertEqual(draft.minX, 20, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(draft.width, 353, accuracy: 0.5, "\(layout.elements)")
        XCTAssertGreaterThanOrEqual(draft.height, 80, "\(layout.elements)")
        XCTAssertEqual(drafts.minY - draft.maxY, 8, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(drafts.height, 46, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(club.minY - drafts.maxY, 32, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(club.width, 353, accuracy: 0.5, "\(layout.elements)")
        XCTAssertGreaterThanOrEqual(club.height, 72, "\(layout.elements)")
        XCTAssertEqual(ben.minY - club.maxY, 24, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(ben.width, 353, accuracy: 0.5, "\(layout.elements)")
        XCTAssertGreaterThanOrEqual(ben.height, 52, "\(layout.elements)")
    }

    // MARK: Helpers

    private func frame(_ label: String, in layout: AccessibilityElements.Layout) -> CGRect {
        guard let found = layout.elements.first(where: { $0.label == label }) else {
            XCTFail("\(label) not found: \(layout.elements)")
            return .zero
        }
        return found.frame
    }

    /// What + Add offers for Sunday people's roster `list`, read on a phone in `device`.
    private func people(_ list: MemberList, device: TimeZone = FriendsRosters.newYork)
        -> AddDestinations
    {
        AddDestinations(
            club: ClubFixtures.sundayActive,
            roster: .loaded(FriendsShown(list, state: .active, deviceZone: device)))
    }

    /// The picker as + Add presents it for Sunday people, in the frames' locale.
    private func picker(
        _ destinations: AddDestinations, retry: @escaping @MainActor () async -> Void = {},
        chooseClub: @escaping () -> Void = {}, choose: @escaping (Occurrence) -> Void = { _ in }
    ) -> some View {
        AddPicker(
            destinations: destinations, club: ClubFixtures.sundayActive.name, retry: retry,
            chooseClub: chooseClub, choose: choose
        )
        .environment(\.locale, Locale(identifier: "en_US"))
    }
}
