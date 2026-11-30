import SwiftUI
import TadayoCore
import UIKit
import XCTest

@testable import Tadayo

/// The day picker, G04 (`DayPickerScreen`; `docs/plans/ios-b2-choose-days.md` section 6), in each
/// of its states, each its frame's own fixture (`ClubFixtures.picking`): handoff 6's redraws of
/// the picker and its contests, handoff 12's frames 1 to 6 (the receipt, the reopened picker, the
/// day just taken, the confirmation with no answer, a new member's pick and a freed day's), handoff
/// 5's week after confirming with a contest, and the busy Confirm (built from spec). Each is
/// pushed onto a stack, as Home pushes it, so the system's Back shows as the frames draw it. Then
/// what VoiceOver finds on each, and the rows' geometry.
@MainActor
final class DayPickerSnapshotTests: XCTestCase {
    func testG04OneDay() {
        snap(picker(ClubFixtures.pickOneDay), named: "G04-one-day")
    }

    func testG04TwoDays() {
        snap(picker(ClubFixtures.pickTwoDays), named: "G04-two-days")
    }

    func testG04TwoDaysOneChosen() {
        snap(picker(ClubFixtures.pickTwoDaysOneChosen), named: "G04-two-days-one-chosen")
    }

    func testG04Conflict() {
        snap(picker(ClubFixtures.pickConflict), named: "G04-conflict")
    }

    func testG04ConflictThree() {
        snap(picker(ClubFixtures.pickConflictThree), named: "G04-conflict-three")
    }

    func testG04ContestedOther() {
        snap(picker(ClubFixtures.pickContestedOther), named: "G04-contested-other")
    }

    func testG04ConfirmRefused() {
        snap(picker(ClubFixtures.pickConfirmRefused), named: "G04-confirm-refused")
    }

    func testG04ConfirmFailed() {
        snap(picker(ClubFixtures.pickConfirmFailed), named: "G04-confirm-failed")
    }

    func testG04DayTaken() {
        snap(picker(ClubFixtures.pickDayTaken), named: "G04-day-taken")
    }

    func testG04ChooseFailed() {
        snap(picker(ClubFixtures.pickChooseFailed), named: "G04-choose-failed")
    }

    func testG04WeekChanged() {
        snap(picker(ClubFixtures.pickWeekChanged), named: "G04-week-changed")
    }

    func testG04ConfirmTaken() {
        snap(picker(ClubFixtures.pickConfirmTaken), named: "G04-confirm-taken")
    }

    func testG04Confirming() {
        snap(picker(ClubFixtures.pickConfirming), named: "G04-confirming", busy: true)
    }

    func testG04Confirmed() {
        snap(picker(ClubFixtures.pickConfirmed), named: "G04-confirmed")
    }

    func testG04ConfirmedMany() {
        snap(picker(ClubFixtures.pickConfirmedMany), named: "G04-confirmed-many")
    }

    func testG04ConfirmedOthers() {
        snap(picker(ClubFixtures.pickConfirmedOthers), named: "G04-confirmed-others")
    }

    func testG04OwnConfirmed() {
        snap(picker(ClubFixtures.pickOwnConfirmed), named: "G04-own-confirmed")
    }

    func testG04Change() {
        // Its `-dark` and `-xl` are handoff 12's frames 19 and 20.
        snap(picker(ClubFixtures.pickChange), named: "G04-change")
    }

    func testG04ChangeFreed() {
        snap(picker(ClubFixtures.pickChangeFreed), named: "G04-change-freed")
    }

    // MARK: What VoiceOver finds

    func testEachKindOfRowReadsAsTheContractsSay() {
        // Handoff 6's G04-conflict: Ben's contest, Ben's proposed Monday, the others' days taken.
        var elements = AccessibilityElements.of(picker(ClubFixtures.pickConflict))
        XCTAssertTrue(
            elements.contains { $0.label == "Choose your day" && $0.isHeader }, "\(elements)")
        XCTAssertTrue(
            elements.contains {
                $0.label == "Sunday people. New York. 7\u{202F}AM to 1\u{202F}AM the next morning."
            }, "\(elements)")
        XCTAssertTrue(elements.contains { $0.label == "Friday is contested." }, "\(elements)")
        XCTAssertTrue(
            elements.contains { $0.label == "Choose another day to confirm, or keep your choice." },
            "\(elements)")
        let friday = row("Friday. Contested. Ben, you. Debby. Your choice.", in: elements)
        XCTAssertTrue(friday?.traits.contains(.button) ?? false, "\(elements)")
        XCTAssertTrue(friday?.traits.contains(.selected) ?? false, "\(elements)")
        XCTAssertEqual(
            friday?.hint, "Your current choice is contested. Choose another day to change it.")
        let monday = row("Monday. Available. Proposed for you.", in: elements)
        XCTAssertTrue(monday?.traits.contains(.button) ?? false, "\(elements)")
        XCTAssertFalse(monday?.traits.contains(.selected) ?? true, "\(elements)")
        XCTAssertEqual(monday?.hint, "Choose Monday.")
        let tuesday = row("Tuesday. Maya. Confirmed. Taken.", in: elements)
        XCTAssertFalse(tuesday?.traits.contains(.button) ?? true, "\(elements)")
        XCTAssertEqual(tuesday?.hint, "This day is already confirmed and can’t be chosen.")
        XCTAssertNotNil(row("Sunday. Revisit. No reveal scheduled.", in: elements))
        let confirm = row("Confirm Friday", in: elements)
        XCTAssertTrue(confirm?.traits.contains(.notEnabled) ?? false, "\(elements)")
        XCTAssertEqual(confirm?.hint, "Friday is contested. Choose another day to confirm.")

        // Handoff 6's G04-one-day: Ben's own day, which a tap leaves as it is, and the days the
        // others hold, each with the Proposed tag.
        elements = AccessibilityElements.of(picker(ClubFixtures.pickOneDay))
        let own = row("Monday. Ben, you. Your choice.", in: elements)
        XCTAssertTrue(own?.traits.contains(.selected) ?? false, "\(elements)")
        XCTAssertEqual(own?.hint, "Your current choice. Choose another day to change it.")
        XCTAssertEqual(
            row("Tuesday. Maya. Proposed. Can be chosen.", in: elements)?.hint, "Choose Tuesday.")
        let confirmMonday = row("Confirm Monday", in: elements)
        XCTAssertFalse(confirmMonday?.traits.contains(.notEnabled) ?? true, "\(elements)")
        XCTAssertEqual(confirmMonday?.hint, "Confirm your chosen day.")
        XCTAssertTrue(
            elements.contains { $0.label == "Choose a day that works for you, then confirm." },
            "\(elements)")
        XCTAssertTrue(
            elements.contains { $0.label == "You can change your choice before confirming." },
            "\(elements)")
    }

    func testTwoDaysEachRemoveAHeldDayAndChooseNoThird() {
        var elements = AccessibilityElements.of(picker(ClubFixtures.pickTwoDaysOneChosen))
        XCTAssertTrue(
            elements.contains { $0.label == "Choose your days" && $0.isHeader }, "\(elements)")
        XCTAssertEqual(
            row("Monday. Ben, you. Your choice.", in: elements)?.hint,
            "Remove Monday from your choices.")
        XCTAssertEqual(
            row("Thursday. Available. Proposed for you.", in: elements)?.hint, "Choose Thursday.")
        let incomplete = row("Confirm two days", in: elements)
        XCTAssertTrue(incomplete?.traits.contains(.notEnabled) ?? false, "\(elements)")
        XCTAssertEqual(incomplete?.hint, "Choose two days before confirming.")

        // Two of two held: the other days can't be chosen until one is removed (the needs
        // list's item 92): read, but no button and no hint.
        elements = AccessibilityElements.of(picker(ClubFixtures.pickTwoDays))
        let wednesday = row("Wednesday. Available.", in: elements)
        XCTAssertNotNil(wednesday, "\(elements)")
        XCTAssertFalse(wednesday?.traits.contains(.button) ?? true, "\(elements)")
        XCTAssertEqual(wednesday?.hint, "")
        let confirm = row("Confirm Monday and Thursday", in: elements)
        XCTAssertFalse(confirm?.traits.contains(.notEnabled) ?? true, "\(elements)")
        XCTAssertEqual(confirm?.hint, "Confirm your recurring day choices.")

        // Two of two held, one contested: the days that can't be chosen don't say they can, and
        // the contested day's tap removes it, as any held day's does (the needs list's item 95).
        elements = AccessibilityElements.of(picker(ClubFixtures.pickTwoDaysFull))
        for label in ["Tuesday. Debby. Proposed.", "Wednesday. Contested. No reveal scheduled."] {
            let held = row(label, in: elements)
            XCTAssertNotNil(held, "\(label) \(elements)")
            XCTAssertFalse(held?.traits.contains(.button) ?? true, "\(label) \(elements)")
            XCTAssertEqual(held?.hint, "", label)
        }
        XCTAssertEqual(
            row("Friday. Contested. Ben, you. Maya. Your choice.", in: elements)?.hint,
            "Remove Friday from your choices.")
        XCTAssertFalse(
            elements.contains { $0.label.hasSuffix("Can be chosen.") }, "\(elements)")
    }

    func testAContestTheViewerIsntInNamesNobody() {
        // FQ46: Sam sees Friday contested with no names and no count, and can still choose it.
        let elements = AccessibilityElements.of(picker(ClubFixtures.pickContestedOther))
        let friday = row("Friday. Contested. No reveal scheduled. Can be chosen.", in: elements)
        XCTAssertTrue(friday?.traits.contains(.button) ?? false, "\(elements)")
        XCTAssertEqual(
            friday?.hint,
            "Choose Friday to see the names of the people choosing it. Your name will be visible "
                + "to those people.")
        for name in ["Ben", "Alex", "Debby"] {
            XCTAssertFalse(
                elements.contains { $0.label.contains(name) || $0.hint.contains(name) },
                "\(name) \(elements)")
        }
        XCTAssertNotNil(row("Thursday. Sam, you. Your choice.", in: elements), "\(elements)")
    }

    func testEachLineReadsOnceInItsPlace() {
        var elements = AccessibilityElements.of(picker(ClubFixtures.pickDayTaken))
        XCTAssertTrue(
            elements.contains {
                $0.label
                    == "Couldn’t choose Wednesday. Wednesday is now Alex’s day. Your other "
                    + "choices are unchanged."
            }, "\(elements)")
        XCTAssertTrue(
            elements.contains { $0.label == "You can change your choice before confirming." },
            "\(elements)")
        XCTAssertNotNil(row("Wednesday. Alex. Confirmed. Taken.", in: elements), "\(elements)")

        // Handoff 6's G04-confirm-refused: the refusal in the help's place.
        elements = AccessibilityElements.of(picker(ClubFixtures.pickConfirmRefused))
        XCTAssertTrue(
            elements.contains {
                $0.label == "Couldn’t confirm Friday. This day is contested. Your choice is kept."
            }, "\(elements)")
        XCTAssertFalse(
            elements.contains { $0.label == "Choose another day to confirm, or keep your choice." },
            "\(elements)")
        XCTAssertNotNil(
            row("Friday. Contested. Ben. Debby, you. Your choice.", in: elements), "\(elements)")
    }

    func testEveryLineHasItsWords() {
        let words = DayPickerWords(
            club: ClubFixtures.pickOneDay.club, viewerName: "Ben",
            labels: DateLabels(locale: Locale(identifier: "en_US")), daysPerMember: 2)
        let lines: [(DayPickerModel.Line, String)] = [
            (
                .chooseTaken(.wednesday, owner: "Alex"),
                "Couldn’t choose Wednesday. Wednesday is now Alex’s day. Your other choices are "
                    + "unchanged."
            ),
            (.chooseTaken(.wednesday, owner: nil), "Couldn’t choose Wednesday. Try again."),
            (
                .chooseFailed(.friday, .network),
                "Couldn’t choose Friday. Check your connection and try again."
            ),
            (.chooseFailed(.friday, .other), "Couldn’t choose Friday. Try again."),
            (
                .confirmTaken(.friday, owner: "Debby"),
                "Couldn’t confirm Friday. Friday is now Debby’s day. Your other choices are "
                    + "unchanged."
            ),
            (.confirmTaken(.friday, owner: nil), "Couldn’t confirm Friday. Try again."),
            (
                .confirmContested(.friday),
                "Couldn’t confirm Friday. This day is contested. Your choice is kept."
            ),
            (
                .weekChanged,
                "Couldn’t confirm these days because the proposed week changed. Review the "
                    + "updated week."
            ),
            (
                .confirmFailed([.monday, .thursday], .network),
                "Couldn’t confirm Monday and Thursday. Check your connection and try again."
            ),
            (.confirmFailed([.monday], .other), "Couldn’t confirm Monday. Try again."),
        ]
        for (line, said) in lines {
            XCTAssertEqual(words.line(line), said, "\(line)")
        }
        XCTAssertEqual(words.confirmingSpoken([.monday]), "Confirming your Monday.")
        XCTAssertEqual(
            words.confirmingLabel([.monday, .thursday]), "Confirming Monday and Thursday")
    }

    func testConfirmingSaysWhatIsOutAndWaitsForTheAnswer() {
        let elements = AccessibilityElements.of(picker(ClubFixtures.pickConfirming))
        let confirming = row("Confirming Monday", in: elements)
        XCTAssertEqual(confirming?.value, "In progress", "\(elements)")
        XCTAssertTrue(confirming?.traits.contains(.notEnabled) ?? false, "\(elements)")
        // Nothing else can be sent meanwhile.
        let tuesday = row("Tuesday. Maya. Proposed. Can be chosen.", in: elements)
        XCTAssertTrue(tuesday?.traits.contains(.notEnabled) ?? false, "\(elements)")
    }

    func testTheReceiptShowsTheServersFirstDateAndTheWeekReadOnly() {
        var elements = AccessibilityElements.of(picker(ClubFixtures.pickConfirmed))
        XCTAssertTrue(
            elements.contains { $0.label == "Your day is confirmed." && $0.isHeader },
            "\(elements)")
        XCTAssertTrue(
            elements.contains { $0.label == "Your Monday starts on November 9, 2026." },
            "\(elements)")
        for label in [
            "Monday. Ben, you.", "Tuesday. Maya.", "Friday. No reveal scheduled.",
            "Sunday. Revisit. No reveal scheduled.",
        ] {
            let found = row(label, in: elements)
            XCTAssertNotNil(found, "\(label) \(elements)")
            XCTAssertFalse(found?.traits.contains(.button) ?? true, "\(label) \(elements)")
        }
        XCTAssertNotNil(row("Done", in: elements), "\(elements)")
        XCTAssertFalse(elements.contains { $0.label.hasPrefix("Confirm") }, "\(elements)")

        // Two days, each with its date.
        elements = AccessibilityElements.of(picker(ClubFixtures.pickConfirmedMany))
        XCTAssertTrue(
            elements.contains { $0.label == "Your days are confirmed." && $0.isHeader },
            "\(elements)")
        for label in [
            "Your Monday starts on November 9, 2026.", "Your Thursday starts on November 12, 2026.",
        ] {
            XCTAssertTrue(elements.contains { $0.label == label }, "\(label) \(elements)")
        }

        // A contest in the week: no date, no names (FQ46).
        elements = AccessibilityElements.of(picker(ClubFixtures.pickConfirmedOthers))
        XCTAssertTrue(
            elements.contains { $0.label == "Confirmed days will go ahead." }, "\(elements)")
        XCTAssertNotNil(row("Friday. Contested. No reveal scheduled.", in: elements))
        XCTAssertFalse(elements.contains { $0.label.contains("starts on") }, "\(elements)")
    }

    func testWithNoDayHeldConfirmWaitsForOne() {
        // `G04-confirm-taken`: Alex confirmed Monday just before Ben's Confirm Monday.
        let elements = AccessibilityElements.of(picker(ClubFixtures.pickConfirmTaken))
        XCTAssertTrue(
            elements.contains {
                $0.label
                    == "Couldn’t confirm Monday. Monday is now Alex’s day. Your other choices are "
                    + "unchanged."
            }, "\(elements)")
        XCTAssertNotNil(row("Monday. Alex. Confirmed. Taken.", in: elements), "\(elements)")
        XCTAssertEqual(row("Wednesday. Available.", in: elements)?.hint, "Choose Wednesday.")
        let confirm = row("Confirm your day", in: elements)
        XCTAssertEqual(confirm?.hint, "Choose a day before confirming.", "\(elements)")
        XCTAssertTrue(confirm?.traits.contains(.notEnabled) ?? false, "\(elements)")
    }

    func testTheReopenedPickerIsReadOnly() {
        let elements = AccessibilityElements.of(picker(ClubFixtures.pickOwnConfirmed))
        XCTAssertTrue(
            elements.contains { $0.label == "Your Monday stays the same each week." },
            "\(elements)")
        for label in [
            "Monday. Ben, you. Confirmed.", "Tuesday. Maya. Confirmed. Taken.",
            "Friday. No reveal scheduled.",
        ] {
            let found = row(label, in: elements)
            XCTAssertNotNil(found, "\(label) \(elements)")
            XCTAssertFalse(found?.traits.contains(.button) ?? true, "\(label) \(elements)")
            XCTAssertFalse(found?.traits.contains(.selected) ?? true, "\(label) \(elements)")
            XCTAssertEqual(found?.hint, "", "\(label) \(elements)")
        }
        XCTAssertEqual(row("Done", in: elements)?.hint, "Return to the screen you came from.")
    }

    func testANewMembersPickSaysWhenItStarts() {
        let elements = AccessibilityElements.of(picker(ClubFixtures.pickChange))
        XCTAssertTrue(
            elements.contains { $0.label == "Starts in the week after you confirm." },
            "\(elements)")
        XCTAssertNotNil(row("Saturday. Leila, you. Your choice.", in: elements), "\(elements)")
        XCTAssertNotNil(row("Monday. Ben. Confirmed. Taken.", in: elements), "\(elements)")
        XCTAssertTrue(
            elements.contains {
                $0.label == "Kitchen table. New York. 7\u{202F}AM to 1\u{202F}AM the next morning."
            },
            "\(elements)")
    }

    func testARowChoosesItsDayAndConfirmConfirms() {
        var told: [String] = []
        let actions = DayPickerActions(
            choose: { told.append("choose \($0.rawValue)") }, confirm: { told.append("confirm") })
        let view = picker(ClubFixtures.pickOneDay, actions: actions)
        XCTAssertTrue(
            AccessibilityElements.activate("Tuesday. Maya. Proposed. Can be chosen.", in: view))
        XCTAssertTrue(AccessibilityElements.activate("Confirm Monday", in: view))
        XCTAssertEqual(told, ["choose tuesday", "confirm"])
    }

    // MARK: Geometry

    func testRowsAre353WideAnd4ApartAtTheirFramesHeights() {
        // Handoff 6's `dayChoiceRow` and handoff 12's frames: 48 on one line, 64 on two, 76 with
        // the tag, 88 for a contest, 20 in from the screen's edges. Their 64 and 88 take 20 for a
        // 17-point line and 16 for a 13-point one; the system font's are 20.29 and 15.51, each
        // drawn on whole pixels: 20.5 and 16 at the 2x this is read at (64.5 and 89), 20.33 and
        // 15.67 at a phone's 3x (64.33 and 88.33). So those two rows are measured as the frames
        // compose them, 12 above and under the lines and 4 between, from the lines as drawn, to
        // within half a pixel.
        var layout = AccessibilityElements.layout(of: picker(ClubFixtures.pickConflict))
        let monday = frame("Monday. Available. Proposed for you.", in: layout)
        let tuesday = frame("Tuesday. Maya. Confirmed. Taken.", in: layout)
        let friday = frame("Friday. Contested. Ben, you. Debby. Your choice.", in: layout)
        let line = drawnLine(ofSize: 17, weight: .bold)
        let metadata = drawnLine(ofSize: 13, weight: .regular)
        XCTAssertEqual(monday.minX, 20, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(monday.width, 353, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(
            monday.height, 12 + line + 4 + metadata + 12, accuracy: 0.25, "\(layout.elements)")
        XCTAssertEqual(tuesday.minY - monday.maxY, 4, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(
            friday.height, 12 + line + 4 + line + 4 + metadata + 12, accuracy: 0.25,
            "\(layout.elements)")

        layout = AccessibilityElements.layout(of: picker(ClubFixtures.pickDayTaken))
        XCTAssertEqual(
            frame("Tuesday. Maya. Proposed. Can be chosen.", in: layout).height, 76,
            accuracy: 0.5, "\(layout.elements)")

        layout = AccessibilityElements.layout(of: picker(ClubFixtures.pickTwoDays))
        XCTAssertEqual(
            frame("Wednesday. Available.", in: layout).height, 48, accuracy: 0.5,
            "\(layout.elements)")
        // Confirm pinned 8 above the safe area's bottom.
        let confirm = frame("Confirm Monday and Thursday", in: layout)
        XCTAssertEqual(
            layout.size.height - layout.safeArea.bottom - confirm.maxY, 8, accuracy: 0.5,
            "\(layout.elements)")

        // The receipt's week: 48 a row, with no gap.
        layout = AccessibilityElements.layout(of: picker(ClubFixtures.pickConfirmed))
        let first = frame("Monday. Ben, you.", in: layout)
        let second = frame("Tuesday. Maya.", in: layout)
        XCTAssertEqual(first.height, 48, accuracy: 0.5, "\(layout.elements)")
        XCTAssertEqual(second.minY, first.maxY, accuracy: 0.5, "\(layout.elements)")
    }

    // MARK: Helpers

    private func row(
        _ label: String, in elements: [AccessibilityElements.Element]
    ) -> AccessibilityElements.Element? {
        elements.first { $0.label == label }
    }

    /// The height of one line of the system font at `size`, on whole pixels at the scale the
    /// layout is read at (`AccessibilityElements`: 2x, the snapshots' scale).
    private func drawnLine(ofSize size: CGFloat, weight: UIFont.Weight) -> CGFloat {
        let scale: CGFloat = 2
        return (UIFont.systemFont(ofSize: size, weight: weight).lineHeight * scale).rounded(.up)
            / scale
    }

    private func frame(_ label: String, in layout: AccessibilityElements.Layout) -> CGRect {
        guard let found = layout.elements.first(where: { $0.label == label }) else {
            XCTFail("\(label) not found: \(layout.elements)")
            return .zero
        }
        return found.frame
    }

    private func picker(
        _ picking: ClubFixtures.Picking, actions: DayPickerActions = DayPickerActions()
    ) -> some View {
        NavigationStack(path: .constant([ClubRoute.dayPicker])) {
            Color.clear
                .navigationDestination(for: ClubRoute.self) { _ in
                    DayPickerScreen(
                        shown: picking.shown, club: picking.club, viewerName: picking.viewer,
                        actions: actions)
                }
        }
    }

    /// The `-xl` frame's height: at the largest text the picker's week, its header and its
    /// pinned Confirm or Done are taller than `ScreenSnapshot.Variant.xlHeight`, which left the
    /// last rows under Confirm, so the whole column shows here, as it does for the other screens.
    private static let xlHeight: CGFloat = 3400

    private func snap(
        _ view: some View, named state: String, busy: Bool = false, testName: String = #function,
        line: UInt = #line
    ) {
        ScreenSnapshot.assert(
            view, named: state, busy: busy, xlHeight: Self.xlHeight, testName: testName, line: line)
    }
}
