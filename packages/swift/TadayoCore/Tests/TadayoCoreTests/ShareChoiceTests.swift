import Foundation
import Testing

@testable import TadayoCore

/// The workbench's choice (`docs/plans/ios-b2-spike-share.md` sections 0.5 and 3): the first frame
/// from the cache, then the extension's own `listMembers` answer in its place, said when it moved
/// what's shown, so the person and the date shown are the ones Add targets (T4, T31).
@Suite struct ShareChoiceTests {
    static func roster(
        debbyDay: (String, LocalDate)? = ("occ_fri", LocalDate(year: 2026, month: 12, day: 4)!),
        ninaName: String = "Nina"
    ) -> ShareRoster {
        ShareRoster(
            list: ShareRosterTests.list(debbyDay: debbyDay, ninaName: ninaName),
            accountID: "acc_ben")
    }

    static func chosenDebby() -> ShareChoice {
        var choice = ShareChoice(roster: roster())
        choice.choose("mem_debby")
        return choice
    }

    @Test func onlyPeopleWithANextDayCanBeChosenInTheServersOrder() {
        var choice = ShareChoice(roster: Self.roster())
        #expect(choice.choosable.map(\.memberID) == ["mem_debby", "mem_nina"])
        #expect(choice.target == nil)
        choice.choose("mem_ben")
        #expect(choice.chosenMemberID == nil)
        choice.choose("mem_debby")
        #expect(
            choice.target
                == ShareTarget(
                    occurrenceID: "occ_fri", starName: "Debby",
                    localDate: LocalDate(year: 2026, month: 12, day: 4)!))
    }

    @Test func theSameAnswerChangesNothing() {
        var choice = Self.chosenDebby()
        choice.replace(with: Self.roster())
        #expect(choice.change == nil)
        #expect(choice.target?.occurrenceID == "occ_fri")
    }

    @Test func anAnswerThatMovesTheChosenDayShowsTheNewDateAndSaysSo() {
        var choice = Self.chosenDebby()
        let later = LocalDate(year: 2026, month: 12, day: 11)!
        choice.replace(with: Self.roster(debbyDay: ("occ_fri_next", later)))
        #expect(choice.change == .chosenDayMoved)
        #expect(choice.chosenMemberID == "mem_debby")
        #expect(
            choice.target
                == ShareTarget(occurrenceID: "occ_fri_next", starName: "Debby", localDate: later))
    }

    @Test func aChosenPersonWithNoDayLeftIsUnchosen() {
        var choice = Self.chosenDebby()
        choice.replace(with: Self.roster(debbyDay: nil))
        #expect(choice.change == .chosenDayGone)
        #expect(choice.chosenMemberID == nil)
        #expect(choice.target == nil)
        #expect(choice.choosable.map(\.memberID) == ["mem_nina"])
    }

    @Test func anyOtherChangeIsSaidAndKeepsTheChoice() {
        var choice = Self.chosenDebby()
        choice.replace(with: Self.roster(ninaName: "Nina K."))
        #expect(choice.change == .updated)
        #expect(choice.target?.occurrenceID == "occ_fri")
        #expect(choice.roster.members[2].name == "Nina K.")
        // With nobody chosen, a change is said too.
        var unchosen = ShareChoice(roster: Self.roster())
        unchosen.replace(with: Self.roster(ninaName: "Nina K."))
        #expect(unchosen.change == .updated)
    }

    @Test func choosingAgainClearsWhatWasSaid() {
        var choice = Self.chosenDebby()
        choice.replace(with: Self.roster(debbyDay: nil))
        choice.choose("mem_nina")
        #expect(choice.change == nil)
        #expect(choice.target?.starName == "Nina")
    }
}
