import Foundation
import Testing

@testable import TadayoCore

/// A `CalendarService` whose choices, confirmations and schedule reads answer from a script,
/// recording each call in order with what it sent. With no answer left, a call fails as the
/// network would. `during` runs inside each choice and confirmation before it answers, and
/// `duringRead` inside each schedule read: a slow network, say.
final class ScriptedDays: CalendarService, @unchecked Sendable {
    private let lock = NSLock()
    var chooseAnswers: [Result<ScheduleProposal, APIFailure>] = []
    var confirmAnswers: [Result<ScheduleProposal, APIFailure>] = []
    var scheduleAnswers: [Result<ClubSchedule, APIFailure>] = []
    private(set) var calls: [String] = []
    var during: @Sendable () async -> Void = {}
    /// Runs inside each schedule read before it answers.
    var duringRead: @Sendable () async -> Void = {}

    private func next<T>(_ answers: inout [Result<T, APIFailure>]) -> Result<T, APIFailure> {
        answers.isEmpty ? .failure(.network) : answers.removeFirst()
    }

    private static func days(_ weekdays: [Weekday]) -> String {
        weekdays.map(\.rawValue).joined(separator: "+")
    }

    func home(of clubID: String) async throws(APIFailure) -> ClubHome {
        lock.withLock { calls.append("home \(clubID)") }
        throw .network
    }

    func clubSchedule(of clubID: String) async throws(APIFailure) -> ClubSchedule {
        lock.withLock { calls.append("schedule \(clubID)") }
        await duringRead()
        return try lock.withLock { next(&scheduleAnswers) }.get()
    }

    func choose(
        _ weekdays: [Weekday], in proposalID: String, expectedVersion: Int, key: IdempotencyKey
    ) async throws(APIFailure) -> ScheduleProposal {
        lock.withLock {
            calls.append(
                "choose \(Self.days(weekdays)) \(proposalID) v\(expectedVersion) \(key)")
        }
        await during()
        return try lock.withLock { next(&chooseAnswers) }.get()
    }

    func confirm(
        _ weekdays: [Weekday], in proposalID: String, expectedVersion: Int, key: IdempotencyKey
    ) async throws(APIFailure) -> ScheduleProposal {
        lock.withLock {
            calls.append(
                "confirm \(Self.days(weekdays)) \(proposalID) v\(expectedVersion) \(key)")
        }
        await during()
        return try lock.withLock { next(&confirmAnswers) }.get()
    }
}

/// The contract's `getSchedule` examples as the day picker reads them, and the pair's two-day
/// proposal (`design/reference/INVENTORY.md`, `G04-two-days-one-chosen`).
enum Days {
    static func person(_ name: String, in club: String = "sp", avatar: Bool = false) -> Person {
        Person(
            membershipID: "mem_\(club)_\(name.lowercased())", displayName: name,
            avatarVersion: avatar ? "av_\(name.lowercased())_1" : nil)
    }

    static let ben = person("Ben", avatar: true)
    static let alex = person("Alex")
    static let debby = person("Debby", avatar: true)
    static let maya = person("Maya", avatar: true)
    static let sam = person("Sam")
    static let nina = person("Nina")

    static func sunday(as viewer: String) -> ClubRef {
        ClubRef(
            id: "club_sunday_people", name: "Sunday people", timezone: "America/New_York",
            myMembershipID: "mem_sp_\(viewer)")
    }

    static let kitchen = ClubRef(
        id: "club_kitchen_table", name: "Kitchen table", timezone: "America/New_York",
        myMembershipID: "mem_kt_leila")
    static let pair = ClubRef(
        id: "club_pair", name: "The pair", timezone: "America/New_York",
        myMembershipID: "mem_pr_ben")

    static func date(_ iso: String) -> LocalDate { LocalDate(iso: iso)! }

    static func yours(_ day: Weekday, suggested: Bool = false, first: String? = nil)
        -> ScheduleSlot
    {
        ScheduleSlot(
            weekday: day, state: .yours, owner: nil, holders: [], heldBy: nil,
            firstDate: first.map(date), suggested: suggested)
    }

    static func taken(_ day: Weekday, by owner: Person?, first: String? = nil) -> ScheduleSlot {
        ScheduleSlot(
            weekday: day, state: .taken, owner: owner, holders: [], heldBy: nil,
            firstDate: first.map(date), suggested: false)
    }

    static func available(_ day: Weekday, heldBy: Person? = nil, suggested: Bool = false)
        -> ScheduleSlot
    {
        ScheduleSlot(
            weekday: day, state: .available, owner: nil, holders: [], heldBy: heldBy,
            firstDate: nil, suggested: suggested)
    }

    static func clash(_ day: Weekday, _ holders: [Person], suggested: Bool = false)
        -> ScheduleSlot
    {
        ScheduleSlot(
            weekday: day, state: .clash, owner: nil, holders: holders, heldBy: nil,
            firstDate: nil, suggested: suggested)
    }

    static func noReveal(_ day: Weekday) -> ScheduleSlot {
        ScheduleSlot(
            weekday: day, state: .noReveal, owner: nil, holders: [], heldBy: nil, firstDate: nil,
            suggested: false)
    }

    static func proposal(
        _ slots: [ScheduleSlot], id: String = "spr_sp_1", version: Int = 1,
        reason: ScheduleProposal.Reason = .activation, daysPerMember: Int = 1,
        myState: ScheduleProposal.MyState = .choosing, state: ScheduleProposal.State = .open
    ) -> ScheduleProposal {
        ScheduleProposal(
            id: id, version: version, reason: reason, daysPerMember: daysPerMember,
            slots: slots,
            myDays: slots.filter { $0.state == .yours || $0.state == .clash }.map(\.weekday),
            myState: myState, state: state)
    }

    /// `conflict_three`: Ben, Alex and Debby hold Friday; viewer Ben.
    static let conflictThree = proposal([
        available(.monday, suggested: true), available(.tuesday, heldBy: maya),
        available(.wednesday), available(.thursday, heldBy: sam),
        clash(.friday, [ben, alex, debby]), available(.saturday, heldBy: nina),
    ])

    /// `conflict_three` once Ben moved from Friday to `day`: Friday, still Alex's and Debby's,
    /// shows no names to Ben.
    static func conflictThreeHolding(_ day: Weekday) -> ScheduleProposal {
        proposal(
            conflictThree.slots.map { slot in
                if slot.weekday == day { return yours(day, suggested: slot.suggested) }
                return slot.weekday == .friday ? noReveal(.friday) : slot
            })
    }

    /// `contested_other`: the same week as Sam sees it.
    static let contestedOther = proposal([
        available(.monday), available(.tuesday, heldBy: maya), available(.wednesday),
        yours(.thursday, suggested: true), noReveal(.friday), available(.saturday, heldBy: nina),
    ])

    /// `confirm_refused`: Debby can't confirm Friday while Ben holds it too.
    static let confirmRefused = proposal([
        available(.monday), available(.tuesday, heldBy: maya), available(.wednesday, heldBy: alex),
        available(.thursday, heldBy: sam), clash(.friday, [ben, debby], suggested: true),
        available(.saturday, heldBy: nina),
    ])

    /// `confirm_refused` a moment before, as Debby saw it: Friday Debby's alone.
    static let debbysFriday = proposal([
        available(.monday), available(.tuesday, heldBy: maya), available(.wednesday),
        available(.thursday, heldBy: sam), yours(.friday, suggested: true),
        available(.saturday, heldBy: nina),
    ])

    /// `first_days`: Maya, Alex, Sam and Nina confirmed; Ben holds Monday, Debby Friday.
    static let firstDays = proposal([
        yours(.monday, suggested: true), taken(.tuesday, by: maya, first: "2026-11-10"),
        taken(.wednesday, by: alex, first: "2026-11-11"),
        taken(.thursday, by: sam, first: "2026-11-12"), available(.friday, heldBy: debby),
        taken(.saturday, by: nina, first: "2026-11-07"),
    ])

    /// `first_days`, after Ben's Friday too: contested with Debby.
    static let firstDaysBensFriday = proposal([
        available(.monday, suggested: true), taken(.tuesday, by: maya, first: "2026-11-10"),
        taken(.wednesday, by: alex, first: "2026-11-11"),
        taken(.thursday, by: sam, first: "2026-11-12"), clash(.friday, [ben, debby]),
        taken(.saturday, by: nina, first: "2026-11-07"),
    ])

    /// `first_days` once Debby confirmed Friday: Ben's tap on it is refused.
    static let firstDaysDebbysFriday = proposal([
        yours(.monday, suggested: true), taken(.tuesday, by: maya, first: "2026-11-10"),
        taken(.wednesday, by: alex, first: "2026-11-11"),
        taken(.thursday, by: sam, first: "2026-11-12"),
        taken(.friday, by: debby, first: "2026-11-13"),
        taken(.saturday, by: nina, first: "2026-11-07"),
    ])

    /// `first_days` once Ben confirmed Monday, with its first date.
    static let firstDaysBenConfirmed = proposal(
        [
            yours(.monday, suggested: true, first: "2026-11-09"),
            taken(.tuesday, by: maya, first: "2026-11-10"),
            taken(.wednesday, by: alex, first: "2026-11-11"),
            taken(.thursday, by: sam, first: "2026-11-12"), available(.friday),
            taken(.saturday, by: nina, first: "2026-11-07"),
        ], myState: .confirmed)

    /// `first_days_confirmed`: Maya, having confirmed Tuesday.
    static let firstDaysConfirmed = proposal(
        [
            available(.monday), yours(.tuesday, suggested: true, first: "2026-11-10"),
            taken(.wednesday, by: alex, first: "2026-11-11"),
            taken(.thursday, by: sam, first: "2026-11-12"), available(.friday),
            taken(.saturday, by: nina, first: "2026-11-07"),
        ], myState: .confirmed)

    /// `new_member`: Leila, Kitchen table's new member, with Friday proposed.
    static let newMember = proposal(
        [
            taken(.monday, by: person("Ben", in: "kt", avatar: true)),
            taken(.tuesday, by: person("Alex", in: "kt")),
            taken(.wednesday, by: person("Sam", in: "kt")),
            taken(.thursday, by: person("Nina", in: "kt")), yours(.friday, suggested: true),
            taken(.saturday, by: person("Maya", in: "kt", avatar: true)),
        ], id: "spr_kt_2", reason: .membershipChange)

    static let pairDebby = person("Debby", in: "pr", avatar: true)

    /// The pair, two days each: Debby confirmed Tuesday and Friday; Ben set aside Thursday,
    /// proposed for Ben, and holds `held` (Monday alone in `G04-two-days-one-chosen`).
    static func pair(holding held: [Weekday] = [.monday]) -> ScheduleProposal {
        proposal(
            Weekday.allCases.map { day in
                switch day {
                case .tuesday, .friday: taken(day, by: pairDebby)
                default:
                    held.contains(day)
                        ? yours(day, suggested: day == .thursday)
                        : available(day, suggested: day == .thursday)
                }
            }, id: "spr_pr_1", version: 2, daysPerMember: 2)
    }

    static func schedule(_ proposal: ScheduleProposal?, of club: ClubRef) -> ClubSchedule {
        ClubSchedule(
            week: ClubWeek(
                serverClock: ServerClock(
                    serverNow: Date(timeIntervalSince1970: 1_794_840_060), receivedAt: .now),
                club: club, assignments: []),
            proposal: proposal)
    }
}

/// G04: choosing and confirming your days (`docs/plans/ios-b2-choose-days.md` section 2).
@MainActor @Suite struct DayPickerModelTests {
    typealias Keys = InvitationModelTests.Keys

    @MainActor final class Told {
        var signedOut = 0
    }

    func model(
        _ proposal: ScheduleProposal, club: ClubRef = Days.sunday(as: "ben"),
        viewer: String = "Ben", service: ScriptedDays = ScriptedDays(), keys: Keys = Keys(),
        session: SessionFlag = SessionFlag(), told: Told = Told()
    ) -> DayPickerModel {
        DayPickerModel(
            club: club, viewerName: viewer, proposal: proposal, service: service,
            makeKey: { keys.next() }, current: { session.current },
            signedOut: { told.signedOut += 1 })
    }

    func key(_ n: Int) -> String { Keys.key(n) }

    // MARK: What each viewer sees

    @Test func benSeesFridayContestedWithEveryHolderAndTheOthersNamedOnlyWhereHeld() {
        let picker = model(Days.conflictThree)
        #expect(picker.phase == .choosing)
        #expect(
            picker.rows.map(\.kind) == [
                .available(suggested: true), .heldBy(Days.maya), .available(suggested: false),
                .heldBy(Days.sam), .contested(holders: [Days.ben, Days.alex, Days.debby]),
                .heldBy(Days.nina),
            ])
        #expect(picker.rows.map(\.weekday) == Weekday.allCases)
        #expect(picker.rows.map(\.isSelected) == [false, false, false, false, true, false])
        #expect(picker.rows.allSatisfy { $0.isEnabled })
        #expect(picker.rows.map(\.suggested) == [true, false, false, false, false, false])
        #expect(picker.contested == [.friday])
        // FQ55: a contested day can't be confirmed.
        #expect(!picker.canConfirm)
    }

    @Test func samSeesFridayContestedWithNoNameAndMayChooseIt() {
        let picker = model(Days.contestedOther, club: Days.sunday(as: "sam"), viewer: "Sam")
        #expect(
            picker.rows.map(\.kind) == [
                .available(suggested: false), .heldBy(Days.maya), .available(suggested: false),
                .own, .contestedOther, .heldBy(Days.nina),
            ])
        #expect(picker.rows[4].isEnabled && !picker.rows[4].isSelected)
        #expect(picker.contested.isEmpty)
        #expect(picker.canConfirm)
    }

    @Test func leilaSeesTheOthersDaysTakenByTheirOwnersAndFridayHers() {
        let picker = model(Days.newMember, club: Days.kitchen, viewer: "Leila")
        #expect(
            picker.rows.map(\.kind) == [
                .taken(owner: Days.person("Ben", in: "kt", avatar: true)),
                .taken(owner: Days.person("Alex", in: "kt")),
                .taken(owner: Days.person("Sam", in: "kt")),
                .taken(owner: Days.person("Nina", in: "kt")), .own,
                .taken(owner: Days.person("Maya", in: "kt", avatar: true)),
            ])
        // Taken days are never controls.
        #expect(picker.rows.map(\.isEnabled) == [false, false, false, false, true, false])
        #expect(picker.canConfirm)
    }

    @Test func mayaHavingConfirmedSeesThePickerReadOnly() {
        let picker = model(Days.firstDaysConfirmed, club: Days.sunday(as: "maya"), viewer: "Maya")
        #expect(picker.phase == .reopened)
        #expect(picker.rows[1].kind == .ownConfirmed)
        #expect(picker.rows[2].kind == .taken(owner: Days.alex))
        #expect(!picker.rows.contains { $0.isEnabled })
        #expect(!picker.canConfirm)
        #expect(picker.firstDates == [.init(weekday: .tuesday, date: Days.date("2026-11-10"))])
    }

    @Test func aProposalNoLongerOpenIsNothingToChooseIn() {
        for state in [ScheduleProposal.State.applied, .superseded] {
            let picker = model(Days.proposal(Days.firstDays.slots, state: state))
            #expect(picker.phase == .closed, "\(state)")
            #expect(!picker.canConfirm, "\(state)")
        }
    }

    // MARK: Choosing

    @Test func aTapWithOneDayEachSendsThatDayAloneAndShowsOnlyTheAnswer() async {
        let service = ScriptedDays()
        service.chooseAnswers = [.success(Days.firstDaysBensFriday)]
        let picker = model(Days.firstDays, service: service)
        let gate = Gate()
        service.during = { await gate.wait() }
        async let tap: Void = picker.choose(.friday)
        await gate.reached()
        // Nothing is drawn as chosen before the server answers.
        #expect(picker.busy == .choosing(.friday))
        #expect(picker.proposal == Days.firstDays)
        gate.open()
        await tap
        #expect(service.calls == ["choose friday spr_sp_1 v1 \(key(1))"])
        #expect(picker.busy == nil)
        #expect(picker.proposal == Days.firstDaysBensFriday)
        #expect(picker.rows[4].kind == .contested(holders: [Days.ben, Days.debby]))
        #expect(!picker.canConfirm)
        #expect(picker.line == nil && picker.lines == 0)
    }

    @Test func eachTapIsANewActionWithItsOwnKey() async {
        let service = ScriptedDays()
        service.chooseAnswers = [.success(Days.firstDaysBensFriday), .success(Days.firstDays)]
        let picker = model(Days.firstDays, service: service)
        await picker.choose(.friday)
        await picker.choose(.monday)
        #expect(
            service.calls == [
                "choose friday spr_sp_1 v1 \(key(1))", "choose monday spr_sp_1 v1 \(key(2))",
            ])
        #expect(picker.proposal == Days.firstDays)
    }

    @Test func aTapThatChangesNothingSendsNothing() async {
        // With one day each, the viewer's own day stays their choice, contested or not; a taken
        // day is never choosable.
        let service = ScriptedDays()
        let own = model(Days.firstDays, service: service)
        await own.choose(.monday)
        await own.choose(.tuesday)
        let contested = model(Days.conflictThree, service: service)
        await contested.choose(.friday)
        #expect(service.calls.isEmpty)
    }

    @Test func twoDaysEachAddsAndRemovesAndHoldsNoThird() async {
        let service = ScriptedDays()
        service.chooseAnswers = [
            .success(Days.pair(holding: [.monday, .thursday])),
            .success(Days.pair(holding: [.thursday])),
        ]
        let picker = model(Days.pair(), club: Days.pair, service: service)
        // Monday alone: Confirm two days isn't available yet.
        #expect(!picker.canConfirm)
        #expect(
            picker.rows.map(\.isEnabled) == [true, false, true, true, false, true])
        await picker.choose(.thursday)
        #expect(picker.canConfirm)
        // Two of two held: the other days can't be chosen until one is removed (item 92).
        #expect(
            picker.rows.map(\.isEnabled) == [true, false, false, true, false, false])
        await picker.choose(.wednesday)
        await picker.choose(.tuesday)
        // A tap on a held day sends the others.
        await picker.choose(.monday)
        #expect(
            service.calls == [
                "choose monday+thursday spr_pr_1 v2 \(key(1))",
                "choose thursday spr_pr_1 v2 \(key(2))",
            ])
        #expect(picker.proposal.myDays == [.thursday])
        #expect(!picker.canConfirm)
    }

    @Test func aTwoDayViewerHoldingNoDayCanChooseAny() async {
        let service = ScriptedDays()
        service.chooseAnswers = [.success(Days.pair(holding: [.saturday]))]
        let picker = model(Days.pair(holding: []), club: Days.pair, service: service)
        await picker.choose(.saturday)
        #expect(service.calls == ["choose saturday spr_pr_1 v2 \(key(1))"])
    }

    @Test func oneCommandAtATime() async {
        let service = ScriptedDays()
        service.chooseAnswers = [.success(Days.firstDaysBensFriday)]
        let picker = model(Days.firstDays, service: service)
        let gate = Gate()
        service.during = { await gate.wait() }
        async let tap: Void = picker.choose(.friday)
        await gate.reached()
        service.during = {}
        await picker.choose(.monday)
        await picker.confirm()
        gate.open()
        await tap
        #expect(service.calls == ["choose friday spr_sp_1 v1 \(key(1))"])
    }

    // MARK: A command the server may have carried out

    @Test func aLostChoiceKeepsItsKeyAndTheSameTapSendsItAgain() async {
        let service = ScriptedDays()
        service.chooseAnswers = [.failure(.network), .success(Days.firstDaysBensFriday)]
        let picker = model(Days.firstDays, service: service)
        await picker.choose(.friday)
        #expect(picker.line == .chooseFailed(.friday, .network))
        #expect(picker.lines == 1)
        #expect(picker.proposal == Days.firstDays)
        await picker.choose(.friday)
        #expect(
            service.calls == [
                "choose friday spr_sp_1 v1 \(key(1))", "choose friday spr_sp_1 v1 \(key(1))",
            ])
        #expect(picker.line == nil)
        #expect(picker.proposal == Days.firstDaysBensFriday)
    }

    @Test func theSameTapAgainWithTwoDaysEachIsTheRetryAlone() async {
        // Thursday lost, then Thursday again: its replay holds Thursday, and nothing more is
        // sent (Thursday isn't taken off again as a second tap).
        let service = ScriptedDays()
        service.chooseAnswers = [
            .failure(.network), .success(Days.pair(holding: [.monday, .thursday])),
        ]
        let picker = model(Days.pair(), club: Days.pair, service: service)
        await picker.choose(.thursday)
        await picker.choose(.thursday)
        #expect(
            service.calls == [
                "choose monday+thursday spr_pr_1 v2 \(key(1))",
                "choose monday+thursday spr_pr_1 v2 \(key(1))",
            ])
        #expect(picker.proposal.myDays == [.monday, .thursday])
    }

    @Test func aBusyServerOrAnUnreadableAnswerKeepsTheKeyWithTheOtherLine() async {
        for failure in [APIFailure.unavailable, .unreadable] {
            let service = ScriptedDays()
            service.chooseAnswers = [.failure(failure), .failure(.network)]
            let picker = model(Days.firstDays, service: service)
            await picker.choose(.friday)
            #expect(picker.line == .chooseFailed(.friday, .other), "\(failure)")
            await picker.choose(.friday)
            #expect(
                service.calls == [
                    "choose friday spr_sp_1 v1 \(key(1))", "choose friday spr_sp_1 v1 \(key(1))",
                ], "\(failure)")
            #expect(picker.line == .chooseFailed(.friday, .network), "\(failure)")
            #expect(picker.lines == 2, "\(failure)")
        }
    }

    @Test func aLostChoiceIsSettledBeforeAnotherTapWhichThenFollowsWithANewKey() async {
        // Monday lost on the way, then Wednesday: Monday goes again with its own key first, so
        // no contradictory write goes out before it's settled, and Wednesday follows.
        let service = ScriptedDays()
        service.chooseAnswers = [
            .failure(.network), .success(Days.conflictThreeHolding(.monday)),
            .success(Days.conflictThreeHolding(.wednesday)),
        ]
        let picker = model(Days.conflictThree, service: service)
        await picker.choose(.monday)
        #expect(picker.line == .chooseFailed(.monday, .network))
        await picker.choose(.wednesday)
        #expect(
            service.calls == [
                "choose monday spr_sp_1 v1 \(key(1))", "choose monday spr_sp_1 v1 \(key(1))",
                "choose wednesday spr_sp_1 v1 \(key(2))",
            ])
        #expect(picker.proposal == Days.conflictThreeHolding(.wednesday))
        #expect(picker.line == nil)
    }

    @Test func aTapThatDoesNothingLeavesALostChoiceOutstanding() async {
        // Ben's own Monday, tapped after Friday was lost, sends nothing; Friday again sends its
        // own key.
        let service = ScriptedDays()
        service.chooseAnswers = [.failure(.network), .success(Days.firstDaysBensFriday)]
        let picker = model(Days.firstDays, service: service)
        await picker.choose(.friday)
        await picker.choose(.monday)
        #expect(service.calls == ["choose friday spr_sp_1 v1 \(key(1))"])
        await picker.choose(.friday)
        #expect(
            service.calls == [
                "choose friday spr_sp_1 v1 \(key(1))", "choose friday spr_sp_1 v1 \(key(1))",
            ])
    }

    @Test func anotherTapFollowsALostChoiceOnceItsSettled() async {
        let service = ScriptedDays()
        service.chooseAnswers = [
            .failure(.network), .success(Days.pair(holding: [.monday, .thursday])),
            .success(Days.pair(holding: [.thursday])),
        ]
        let picker = model(Days.pair(), club: Days.pair, service: service)
        await picker.choose(.thursday)
        // Monday, shown held, is tapped to remove it: Thursday's choice is settled first, then
        // Monday comes off what the answer holds.
        await picker.choose(.monday)
        #expect(
            service.calls == [
                "choose monday+thursday spr_pr_1 v2 \(key(1))",
                "choose monday+thursday spr_pr_1 v2 \(key(1))",
                "choose thursday spr_pr_1 v2 \(key(2))",
            ])
        #expect(picker.proposal.myDays == [.thursday])
        #expect(picker.line == nil)
    }

    @Test func aTapNoLongerWhatShowedSendsNothingAfterTheReplay() async {
        // Thursday lost, then Wednesday tapped while Monday alone showed held: the replay holds
        // Monday and Thursday, two of two, so Wednesday can't follow.
        let service = ScriptedDays()
        service.chooseAnswers = [
            .failure(.network), .success(Days.pair(holding: [.monday, .thursday])),
        ]
        let picker = model(Days.pair(), club: Days.pair, service: service)
        await picker.choose(.thursday)
        await picker.choose(.wednesday)
        #expect(service.calls.count == 2)
        #expect(service.calls[1] == "choose monday+thursday spr_pr_1 v2 \(key(1))")
        #expect(picker.proposal.myDays == [.monday, .thursday])
    }

    @Test func confirmAfterALostChoiceSettlesTheChoiceAndStops() async {
        // Confirm named Monday; the settled choice holds Friday, so nothing is confirmed that
        // the viewer didn't see.
        let service = ScriptedDays()
        let fridayAlone = Days.proposal([
            Days.available(.monday, suggested: true),
            Days.taken(.tuesday, by: Days.maya, first: "2026-11-10"),
            Days.taken(.wednesday, by: Days.alex, first: "2026-11-11"),
            Days.taken(.thursday, by: Days.sam, first: "2026-11-12"), Days.yours(.friday),
            Days.taken(.saturday, by: Days.nina, first: "2026-11-07"),
        ])
        service.chooseAnswers = [.failure(.network), .success(fridayAlone)]
        let picker = model(Days.firstDays, service: service)
        await picker.choose(.friday)
        #expect(picker.canConfirm)
        let gate = Gate()
        service.during = { await gate.wait() }
        async let confirming: Void = picker.confirm()
        await gate.reached()
        // What is out is the choice sent again, not a confirmation: nothing says "Confirming…".
        #expect(picker.busy == .choosing(.friday))
        gate.open()
        await confirming
        #expect(
            service.calls == [
                "choose friday spr_sp_1 v1 \(key(1))", "choose friday spr_sp_1 v1 \(key(1))",
            ])
        #expect(picker.phase == .choosing)
        #expect(picker.proposal == fridayAlone)
    }

    @Test func aTapAfterALostConfirmationReadsTheScheduleAndNeverSendsItAgain() async {
        // A confirmation can't be undone (FQ57): one whose fate is unknown is settled by the
        // schedule for any other action, never sent again for it (handoff 12: "reconcile the
        // outstanding command first ... do not send a contradictory write").
        let service = ScriptedDays()
        service.confirmAnswers = [.failure(.network), .success(Days.firstDaysBenConfirmed)]
        service.scheduleAnswers = [
            .success(Days.schedule(Days.firstDays, of: Days.sunday(as: "ben")))
        ]
        service.chooseAnswers = [.success(Days.firstDaysBensFriday)]
        let picker = model(Days.firstDays, service: service)
        await picker.confirm()
        #expect(picker.line == .confirmFailed([.monday], .network))
        let gate = Gate()
        service.duringRead = { await gate.wait() }
        async let tap: Void = picker.choose(.friday)
        await gate.reached()
        // What is out is the read, and nothing else can be sent meanwhile.
        #expect(picker.busy == .reading)
        gate.open()
        await tap
        // Still choosing: the confirmation didn't go through, its key goes, and the tap follows
        // with a new one.
        #expect(
            service.calls == [
                "confirm monday spr_sp_1 v1 \(key(1))", "schedule club_sunday_people",
                "choose friday spr_sp_1 v1 \(key(2))",
            ])
        #expect(picker.phase == .choosing)
        #expect(picker.proposal == Days.firstDaysBensFriday)
        #expect(picker.line == nil)
        // The old confirmation is never sent again: another tap is a new action of its own.
        service.chooseAnswers = [.success(Days.firstDays)]
        await picker.choose(.monday)
        #expect(service.calls.last == "choose monday spr_sp_1 v1 \(key(3))")
        #expect(service.calls.filter { $0.hasPrefix("confirm") }.count == 1)
    }

    @Test func aLostConfirmationTheReadFindsThroughReopensThePickerAndSendsNothingMore() async {
        let service = ScriptedDays()
        service.confirmAnswers = [.failure(.unavailable)]
        service.scheduleAnswers = [
            .success(Days.schedule(Days.firstDaysBenConfirmed, of: Days.sunday(as: "ben")))
        ]
        let picker = model(Days.firstDays, service: service)
        await picker.confirm()
        await picker.choose(.friday)
        #expect(
            service.calls == [
                "confirm monday spr_sp_1 v1 \(key(1))", "schedule club_sunday_people",
            ])
        #expect(picker.phase == .reopened)
        #expect(picker.line == nil)
        #expect(picker.proposal == Days.firstDaysBenConfirmed)
    }

    @Test func aConfirmationTheReadSettledIsGoneEvenWhenTheTapNoLongerApplies() async {
        let service = ScriptedDays()
        service.confirmAnswers = [.failure(.network), .success(Days.firstDaysBenConfirmed)]
        service.scheduleAnswers = [
            .success(Days.schedule(Days.firstDaysDebbysFriday, of: Days.sunday(as: "ben")))
        ]
        let picker = model(Days.firstDays, service: service)
        await picker.confirm()
        // The read shows Friday Debby's now: the tap sends nothing, and the confirmation it
        // settled isn't kept.
        await picker.choose(.friday)
        #expect(picker.isSettled)
        #expect(picker.proposal == Days.firstDaysDebbysFriday)
        // So Confirm is a new action, with a new key.
        await picker.confirm()
        #expect(
            service.calls == [
                "confirm monday spr_sp_1 v1 \(key(1))", "schedule club_sunday_people",
                "confirm monday spr_sp_1 v1 \(key(2))",
            ])
    }

    @Test func aTapAfterASettledConfirmationFollowsOnlyOnTheWeekItWasMadeOn() async {
        // Thursday removed on another phone meanwhile: Ben's tap, made to remove it, would now
        // add it back, so it sends nothing and the week shows as it is.
        let service = ScriptedDays()
        service.confirmAnswers = [.failure(.network)]
        service.scheduleAnswers = [
            .success(Days.schedule(Days.pair(holding: [.monday]), of: Days.pair))
        ]
        let pair = model(
            Days.pair(holding: [.monday, .thursday]), club: Days.pair, service: service)
        await pair.confirm()
        await pair.choose(.thursday)
        #expect(pair.proposal == Days.pair(holding: [.monday]))
        #expect(
            service.calls == [
                "confirm monday+thursday spr_pr_1 v2 \(key(1))", "schedule club_pair",
            ])
        // The week proposed again meanwhile (a revision): the tap sends nothing on it either.
        let revised = Days.proposal(Days.firstDays.slots, version: 2)
        let other = ScriptedDays()
        other.confirmAnswers = [.failure(.network)]
        other.scheduleAnswers = [.success(Days.schedule(revised, of: Days.sunday(as: "ben")))]
        let picker = model(Days.firstDays, service: other)
        await picker.confirm()
        await picker.choose(.friday)
        #expect(picker.proposal == revised)
        #expect(picker.isSettled)
        #expect(
            other.calls == ["confirm monday spr_sp_1 v1 \(key(1))", "schedule club_sunday_people"])
        // New first days meanwhile (FQ123): another proposal, opened at version 1 as the first
        // was, so only its id says it's another week. The tap sends nothing on it.
        let restarted = Days.proposal(Days.firstDays.slots, id: "spr_sp_2")
        let third = ScriptedDays()
        third.confirmAnswers = [.failure(.network)]
        third.scheduleAnswers = [.success(Days.schedule(restarted, of: Days.sunday(as: "ben")))]
        let reopened = model(Days.firstDays, service: third)
        await reopened.confirm()
        await reopened.choose(.friday)
        #expect(reopened.proposal == restarted)
        #expect(reopened.isSettled)
        #expect(
            third.calls == ["confirm monday spr_sp_1 v1 \(key(1))", "schedule club_sunday_people"])
    }

    @Test func aReadThatFailsAfterALostConfirmationKeepsItsKeyForConfirmAgain() async {
        let service = ScriptedDays()
        service.confirmAnswers = [.failure(.network), .success(Days.firstDaysBenConfirmed)]
        service.scheduleAnswers = [.failure(.network)]
        let picker = model(Days.firstDays, service: service)
        await picker.confirm()
        await picker.choose(.friday)
        // The tap sends nothing; the confirmation's line stays, its key with it.
        #expect(picker.line == .confirmFailed([.monday], .network))
        #expect(picker.lines == 2)
        #expect(picker.busy == nil)
        await picker.confirm()
        #expect(
            service.calls == [
                "confirm monday spr_sp_1 v1 \(key(1))", "schedule club_sunday_people",
                "confirm monday spr_sp_1 v1 \(key(1))",
            ])
        #expect(picker.phase == .receipt)
    }

    @Test func aRefusalCarriedNothingOutSoTheNextTapIsANewAction() async {
        let service = ScriptedDays()
        service.chooseAnswers = [.failure(.refused), .failure(.network)]
        service.scheduleAnswers = [
            .success(Days.schedule(Days.firstDays, of: Days.sunday(as: "ben")))
        ]
        let picker = model(Days.firstDays, service: service)
        await picker.choose(.friday)
        #expect(picker.line == .chooseFailed(.friday, .other))
        await picker.choose(.friday)
        #expect(
            service.calls == [
                "choose friday spr_sp_1 v1 \(key(1))", "schedule club_sunday_people",
                "choose friday spr_sp_1 v1 \(key(2))",
            ])
    }

    // MARK: Confirming

    @Test func confirmSendsExactlyTheDaysHeldAndShowsTheReceiptOnlyOnTheAnswer() async {
        let service = ScriptedDays()
        service.confirmAnswers = [.success(Days.firstDaysBenConfirmed)]
        let picker = model(Days.firstDays, service: service)
        #expect(picker.canConfirm)
        let gate = Gate()
        service.during = { await gate.wait() }
        async let confirming: Void = picker.confirm()
        await gate.reached()
        #expect(picker.busy == .confirming([.monday]))
        #expect(picker.phase == .choosing)
        #expect(!picker.rows.contains(where: { $0.kind == .ownConfirmed }))
        gate.open()
        await confirming
        #expect(service.calls == ["confirm monday spr_sp_1 v1 \(key(1))"])
        #expect(picker.phase == .receipt)
        #expect(picker.busy == nil)
        #expect(picker.rows[0].kind == .ownConfirmed)
        #expect(!picker.rows.contains { $0.isEnabled })
        #expect(picker.firstDates == [.init(weekday: .monday, date: Days.date("2026-11-09"))])
        #expect(picker.changes == 1)
    }

    @Test func twoDaysConfirmTogether() async {
        let service = ScriptedDays()
        let held = Days.pair(holding: [.monday, .thursday])
        service.confirmAnswers = [
            .success(
                Days.proposal(
                    held.slots.map { slot in
                        slot.state == .yours
                            ? Days.yours(
                                slot.weekday, suggested: slot.suggested,
                                first: slot.weekday == .monday ? "2026-11-09" : "2026-11-12")
                            : slot
                    }, id: "spr_pr_1", version: 2, daysPerMember: 2, myState: .confirmed))
        ]
        let picker = model(held, club: Days.pair, service: service)
        await picker.confirm()
        #expect(service.calls == ["confirm monday+thursday spr_pr_1 v2 \(key(1))"])
        #expect(
            picker.firstDates == [
                .init(weekday: .monday, date: Days.date("2026-11-09")),
                .init(weekday: .thursday, date: Days.date("2026-11-12")),
            ])
    }

    @Test func confirmIsUnavailableWithTooFewDaysOrAContestedOne() async {
        let service = ScriptedDays()
        let pair = model(Days.pair(), club: Days.pair, service: service)
        await pair.confirm()
        let none = model(
            Days.proposal(
                Days.contestedOther.slots.map { slot in
                    slot.state == .yours ? Days.available(slot.weekday, suggested: true) : slot
                }), service: service)
        #expect(!none.canConfirm)
        await none.confirm()
        let contested = model(Days.conflictThree, service: service)
        await contested.confirm()
        #expect(service.calls.isEmpty)
    }

    @Test func noDateShowsThatTheServerDidntSend() {
        // A confirmed day without its first date, or a week with a contested day: "Confirmed
        // days will go ahead." (T49).
        let undated = model(
            Days.proposal(
                Days.firstDaysBenConfirmed.slots.map { slot in
                    slot.state == .yours ? Days.yours(slot.weekday, suggested: true) : slot
                }, myState: .confirmed))
        #expect(undated.firstDates == nil)
        let contestedWeek = model(
            Days.proposal(
                [
                    Days.yours(.monday, first: "2026-11-09"), Days.available(.tuesday),
                    Days.available(.wednesday), Days.available(.thursday), Days.noReveal(.friday),
                    Days.available(.saturday),
                ], myState: .confirmed))
        #expect(contestedWeek.firstDates == nil)
    }

    @Test func aLostConfirmationKeepsItsKeyAndConfirmAgainSendsIt() async {
        let service = ScriptedDays()
        service.confirmAnswers = [.failure(.network), .success(Days.firstDaysBenConfirmed)]
        let picker = model(Days.firstDays, service: service)
        await picker.confirm()
        #expect(picker.line == .confirmFailed([.monday], .network))
        #expect(picker.phase == .choosing)
        await picker.confirm()
        #expect(
            service.calls == [
                "confirm monday spr_sp_1 v1 \(key(1))", "confirm monday spr_sp_1 v1 \(key(1))",
            ])
        #expect(picker.phase == .receipt)
        #expect(picker.line == nil)
    }

    @Test func aBusyServerOnConfirmKeepsTheKeyWithTheRefusedLine() async {
        let service = ScriptedDays()
        service.confirmAnswers = [.failure(.unavailable)]
        let picker = model(Days.firstDays, service: service)
        await picker.confirm()
        #expect(picker.line == .confirmFailed([.monday], .other))
        #expect(service.calls == ["confirm monday spr_sp_1 v1 \(key(1))"])
    }

    // MARK: Refusals, and the read after them

    @Test func aChoiceRefusedForADayNowTakenSaysWhoseItIsUntilTheNextSuccess() async {
        let service = ScriptedDays()
        service.chooseAnswers = [.failure(.notAllowed), .success(Days.firstDaysDebbysFriday)]
        service.scheduleAnswers = [
            .success(Days.schedule(Days.firstDaysDebbysFriday, of: Days.sunday(as: "ben")))
        ]
        let fridayHeldByDebby = model(Days.firstDays, service: service)
        await fridayHeldByDebby.choose(.friday)
        #expect(fridayHeldByDebby.line == .chooseTaken(.friday, owner: "Debby"))
        #expect(fridayHeldByDebby.lines == 1)
        #expect(fridayHeldByDebby.proposal == Days.firstDaysDebbysFriday)
        #expect(fridayHeldByDebby.rows[4].kind == .taken(owner: Days.debby))
        #expect(
            service.calls == [
                "choose friday spr_sp_1 v1 \(key(1))", "schedule club_sunday_people",
            ])
        // The line stays through a tap that sends nothing, and goes with the next success.
        await fridayHeldByDebby.choose(.friday)
        #expect(fridayHeldByDebby.line == .chooseTaken(.friday, owner: "Debby"))
    }

    @Test func theTakenLineGoesWithTheNextSuccess() async {
        let service = ScriptedDays()
        let taken = Days.pair(holding: [.monday]).slots.map { slot in
            slot.weekday == .wednesday ? Days.taken(.wednesday, by: Days.pairDebby) : slot
        }
        let afterRead = Days.proposal(taken, id: "spr_pr_1", version: 2, daysPerMember: 2)
        service.chooseAnswers = [
            .failure(.notAllowed), .success(Days.pair(holding: [.monday, .thursday])),
        ]
        service.scheduleAnswers = [.success(Days.schedule(afterRead, of: Days.pair))]
        let picker = model(Days.pair(), club: Days.pair, service: service)
        await picker.choose(.wednesday)
        #expect(picker.line == .chooseTaken(.wednesday, owner: "Debby"))
        await picker.choose(.thursday)
        #expect(picker.line == nil)
        #expect(picker.lines == 1)
    }

    @Test func aChoiceRefusedOtherwiseSaysItCouldntChoose() async {
        let service = ScriptedDays()
        service.chooseAnswers = [.failure(.notAllowed)]
        service.scheduleAnswers = [
            .success(Days.schedule(Days.firstDays, of: Days.sunday(as: "ben")))
        ]
        let picker = model(Days.firstDays, service: service)
        await picker.choose(.friday)
        #expect(picker.line == .chooseFailed(.friday, .other))
    }

    @Test func aChoiceTheWeekMovedOnFromShowsTheNewWeekWithNoLine() async {
        for refusal in [APIFailure.versionConflict, .membershipChanged] {
            let service = ScriptedDays()
            let newer = Days.proposal(Days.firstDays.slots, id: "spr_sp_2", version: 1)
            service.chooseAnswers = [.failure(refusal)]
            service.scheduleAnswers = [.success(Days.schedule(newer, of: Days.sunday(as: "ben")))]
            let picker = model(Days.firstDays, service: service)
            await picker.choose(.friday)
            #expect(picker.line == nil, "\(refusal)")
            #expect(picker.lines == 0, "\(refusal)")
            #expect(picker.proposal == newer, "\(refusal)")
            #expect(picker.phase == .choosing, "\(refusal)")
        }
    }

    @Test func aConfirmationRefusedForAContestedDaySaysSoAndKeepsTheChoice() async {
        // `confirm_refused`: Ben chose Friday a moment before Debby confirmed it.
        let service = ScriptedDays()
        service.confirmAnswers = [.failure(.notAllowed)]
        service.scheduleAnswers = [
            .success(Days.schedule(Days.confirmRefused, of: Days.sunday(as: "debby")))
        ]
        let picker = model(
            Days.debbysFriday, club: Days.sunday(as: "debby"), viewer: "Debby", service: service)
        await picker.confirm()
        #expect(picker.line == .confirmContested(.friday))
        #expect(picker.lines == 1)
        #expect(picker.phase == .choosing)
        #expect(picker.rows[4].kind == .contested(holders: [Days.ben, Days.debby]))
        #expect(!picker.canConfirm)
    }

    @Test func aConfirmationRefusedForADayNowTakenSaysWhoseItIs() async {
        let service = ScriptedDays()
        service.confirmAnswers = [.failure(.notAllowed)]
        let fridayTaken = Days.proposal(
            Days.debbysFriday.slots.map { slot in
                slot.weekday == .friday ? Days.taken(.friday, by: Days.ben) : slot
            })
        service.scheduleAnswers = [
            .success(Days.schedule(fridayTaken, of: Days.sunday(as: "debby")))
        ]
        let picker = model(
            Days.debbysFriday, club: Days.sunday(as: "debby"), viewer: "Debby", service: service)
        await picker.confirm()
        #expect(picker.line == .confirmTaken(.friday, owner: "Ben"))
    }

    @Test func aConfirmationRefusedOtherwiseSaysItCouldntConfirm() async {
        for refusal in [APIFailure.notAllowed, .refused, .profileIncomplete] {
            let service = ScriptedDays()
            service.confirmAnswers = [.failure(refusal)]
            service.scheduleAnswers = [
                .success(Days.schedule(Days.firstDays, of: Days.sunday(as: "ben")))
            ]
            let picker = model(Days.firstDays, service: service)
            await picker.confirm()
            #expect(picker.line == .confirmFailed([.monday], .other), "\(refusal)")
        }
    }

    @Test func aConfirmationTheWeekMovedOnFromSaysTheWeekChanged() async {
        for refusal in [APIFailure.versionConflict, .membershipChanged] {
            let service = ScriptedDays()
            let newer = Days.proposal(Days.firstDays.slots, version: 2)
            service.confirmAnswers = [.failure(refusal)]
            service.scheduleAnswers = [.success(Days.schedule(newer, of: Days.sunday(as: "ben")))]
            let picker = model(Days.firstDays, service: service)
            await picker.confirm()
            #expect(picker.line == .weekChanged, "\(refusal)")
            #expect(picker.proposal == newer, "\(refusal)")
            // The new week's Confirm is a new action, on its version.
            service.confirmAnswers = [.failure(.network)]
            await picker.confirm()
            #expect(service.calls.last == "confirm monday spr_sp_1 v2 \(key(2))", "\(refusal)")
        }
    }

    @Test func aReadThatFailsAfterARefusalKeepsWhatShowsWithTheLine() async {
        for (failure, said) in [
            (APIFailure.network, DayPickerModel.Failure.network),
            (.unavailable, .other),
        ] {
            let service = ScriptedDays()
            service.confirmAnswers = [.failure(.versionConflict)]
            service.scheduleAnswers = [.failure(failure)]
            let picker = model(Days.firstDays, service: service)
            await picker.confirm()
            #expect(picker.line == .confirmFailed([.monday], said), "\(failure)")
            #expect(picker.proposal == Days.firstDays, "\(failure)")
            #expect(picker.phase == .choosing, "\(failure)")
            #expect(picker.busy == nil, "\(failure)")
        }
    }

    @Test func theReadAfterARefusalKeepsWhatShowsAndSendsNothingMeanwhile() async {
        let service = ScriptedDays()
        service.chooseAnswers = [.failure(.versionConflict)]
        service.scheduleAnswers = [
            .success(Days.schedule(Days.firstDaysBensFriday, of: Days.sunday(as: "ben")))
        ]
        let picker = model(Days.firstDays, service: service)
        let gate = Gate()
        service.duringRead = { await gate.wait() }
        async let tap: Void = picker.choose(.friday)
        await gate.reached()
        #expect(picker.busy == .reading)
        #expect(picker.proposal == Days.firstDays)
        await picker.choose(.friday)
        await picker.confirm()
        gate.open()
        await tap
        #expect(
            service.calls == [
                "choose friday spr_sp_1 v1 \(key(1))", "schedule club_sunday_people",
            ])
        #expect(picker.busy == nil)
        #expect(picker.proposal == Days.firstDaysBensFriday)
    }

    @Test func aProposalThatEndedOrNoLongerIncludesTheViewerClosesThePicker() async {
        for read in [
            Days.schedule(nil, of: Days.sunday(as: "ben")),
            Days.schedule(
                Days.proposal(Days.firstDays.slots, state: .applied), of: Days.sunday(as: "ben")),
        ] {
            let service = ScriptedDays()
            service.chooseAnswers = [.failure(.notFound)]
            service.scheduleAnswers = [.success(read)]
            let picker = model(Days.firstDays, service: service)
            await picker.choose(.friday)
            #expect(picker.phase == .closed)
            #expect(picker.line == nil)
            #expect(picker.changes == 1)
        }
    }

    @Test func aChoiceAnsweredOnAProposalThatEndedClosesThePicker() async {
        let service = ScriptedDays()
        service.chooseAnswers = [
            .success(Days.proposal(Days.firstDaysBensFriday.slots, state: .superseded))
        ]
        let picker = model(Days.firstDays, service: service)
        await picker.choose(.friday)
        #expect(picker.phase == .closed)
    }

    @Test func aViewerConfirmedElsewhereSeesThePickerReopened() async {
        let service = ScriptedDays()
        service.chooseAnswers = [.failure(.notAllowed)]
        service.scheduleAnswers = [
            .success(Days.schedule(Days.firstDaysBenConfirmed, of: Days.sunday(as: "ben")))
        ]
        let picker = model(Days.firstDays, service: service)
        await picker.choose(.friday)
        #expect(picker.phase == .reopened)
        #expect(picker.line == nil)
        #expect(picker.proposal == Days.firstDaysBenConfirmed)
        #expect(!picker.rows.contains { $0.isEnabled })
    }

    @Test func theClubNotFoundClosesThePicker() async {
        let service = ScriptedDays()
        service.confirmAnswers = [.failure(.notFound)]
        service.scheduleAnswers = [.failure(.notFound)]
        let picker = model(Days.firstDays, service: service)
        await picker.confirm()
        #expect(picker.phase == .closed)
        #expect(picker.line == nil)
    }

    @Test func anEndedSessionEndsIt() async {
        let told = Told()
        let service = ScriptedDays()
        service.chooseAnswers = [.failure(.signedOut)]
        let picker = model(Days.firstDays, service: service, told: told)
        await picker.choose(.friday)
        #expect(picker.phase == .closed)
        #expect(told.signedOut == 1)

        let readTold = Told()
        let reading = ScriptedDays()
        reading.confirmAnswers = [.failure(.versionConflict)]
        reading.scheduleAnswers = [.failure(.signedOut)]
        let confirming = model(Days.firstDays, service: reading, told: readTold)
        await confirming.confirm()
        #expect(confirming.phase == .closed)
        #expect(readTold.signedOut == 1)
    }

    // MARK: Answers that don't count

    @Test func anAnswerAfterTheSessionOrTheClubChangedIsDropped() async {
        let session = SessionFlag()
        let service = ScriptedDays()
        service.chooseAnswers = [.success(Days.firstDaysBensFriday)]
        let picker = model(Days.firstDays, service: service, session: session)
        let gate = Gate()
        service.during = { await gate.wait() }
        async let tap: Void = picker.choose(.friday)
        await gate.reached()
        session.current = false
        gate.open()
        await tap
        #expect(picker.proposal == Days.firstDays)
        #expect(picker.busy == nil)
        #expect(picker.changes == 0)
    }

    @Test func aReadAfterTheSessionChangedIsDropped() async {
        let session = SessionFlag()
        let service = ScriptedDays()
        service.confirmAnswers = [.failure(.versionConflict)]
        let gate = Gate()
        service.during = { await gate.wait() }
        service.scheduleAnswers = [
            .success(Days.schedule(Days.firstDaysBenConfirmed, of: Days.sunday(as: "ben")))
        ]
        let picker = model(Days.firstDays, service: service, session: session)
        async let confirming: Void = picker.confirm()
        await gate.reached()
        session.current = false
        gate.open()
        await confirming
        #expect(picker.phase == .choosing)
        #expect(picker.line == nil)
        #expect(service.calls == ["confirm monday spr_sp_1 v1 \(key(1))"])
    }

    @Test func theReadsAnswerAfterTheSessionChangedIsDroppedToo() async {
        let session = SessionFlag()
        let service = ScriptedDays()
        service.confirmAnswers = [.failure(.versionConflict)]
        service.scheduleAnswers = [
            .success(Days.schedule(Days.firstDaysBenConfirmed, of: Days.sunday(as: "ben")))
        ]
        let gate = Gate()
        service.duringRead = { await gate.wait() }
        let picker = model(Days.firstDays, service: service, session: session)
        async let confirming: Void = picker.confirm()
        await gate.reached()
        session.current = false
        gate.open()
        await confirming
        #expect(picker.phase == .choosing)
        #expect(picker.proposal == Days.firstDays)
        #expect(picker.line == nil)
        #expect(picker.changes == 0)
    }

    @Test func aCancelledCallSaysNothing() async {
        let service = ScriptedDays()
        service.chooseAnswers = [.failure(.network)]
        let picker = model(Days.firstDays, service: service)
        let task = Task { await picker.choose(.friday) }
        task.cancel()
        await task.value
        #expect(picker.line == nil)
        #expect(picker.lines == 0)
    }

    @Test func nothingCountsAnyone() {
        // A name only where the contract gives one; the rows hold nothing else of a member.
        let picker = model(Days.contestedOther, club: Days.sunday(as: "sam"), viewer: "Sam")
        #expect(picker.rows[4].kind == .contestedOther)
        #expect(picker.rows[0].kind == .available(suggested: false))
    }
}
