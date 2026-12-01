import Foundation
import TadayoCore

/// The clubs the tabs' snapshots and readings draw, each frame its own fixture, never one
/// timeline (book p12): Sunday people, which Ben created and which hasn't started
/// (`H01-awaiting-activation`, `G06-switcher-status`), or suspended (`H01-unavailable`,
/// `G06-switcher-unavailable`), or active with Debby's Friday open (2.1's `G06-switcher`); and
/// Kitchen table active with its five members and Maya's day next (`G06-switcher`,
/// `G06-switcher-unavailable`), or with Ben alone and paused (`G06-switcher-status`). Sunday
/// people's proposed roster, Ben's own and the one the server made for Debby's name, is the
/// creator's (`G05-members-proposed`, `-approve`).
enum ClubFixtures {
    static let sunday = club("club_sunday", "Sunday people", .proposed)
    static let sundaySuspended = club("club_sunday", "Sunday people", .suspended)
    static let sundayOpen = club(
        "club_sunday", "Sunday people", .active, members: 6,
        open: day(of: "club_sunday", star: "Debby", on: november(6), phase: .open))
    static let kitchen = club(
        "club_kitchen", "Kitchen table", .active, members: 5,
        next: day(of: "club_kitchen", star: "Maya", on: november(9), phase: .collecting))
    static let kitchenPaused = club("club_kitchen", "Kitchen table", .paused, members: 1)

    /// Kitchen table's invitation from Maya, which the account accepted and which hasn't become a
    /// membership: waiting on the members, its roster changed, or not gone ahead (handoff 9's
    /// frames 7 to 11, which draw Kitchen table and name the account Leila, whom the app's
    /// fixtures don't have: Ben stands in). `linkHeld` says whether this phone holds its link.
    static func kitchenInvitation(
        _ state: MyInvitationState, linkHeld: Bool = false
    ) -> AcceptedInvitation {
        AcceptedInvitation(
            MyInvitation(
                invitationID: "inv_kitchen", clubName: "Kitchen table", inviterName: "Maya",
                state: state),
            linkHeld: linkHeld)
    }

    /// Club details for Sunday people with its six members (2.1's `G05-club-details`).
    static let sundayDetail = ClubDetail(
        serverClock: ServerClock(serverNow: now, receivedAt: .now),
        club: club("club_sunday", "Sunday people", .active, members: 6), rosterVersion: 6,
        canPropose: false, openRevisionID: nil)

    /// Sunday people's six, one day each, Ben the viewer (handoff 1's `G05-members`).
    static let sundayRoster = roster(
        "club_sunday", "Sunday people",
        [
            ("Ben", [.monday]), ("Maya", [.tuesday]), ("Alex", [.wednesday]),
            ("Sam", [.thursday]), ("Debby", [.friday]), ("Nina", [.saturday]),
        ])

    /// A pair, Ben and Debby, two days each (handoff 2's `G05-members-two-days`). The frame's
    /// title, "Ben and Debby", stands in for the club's name, which a real pair has (handoffs 3
    /// and 4's R-05), so the fixture names the club as the book's others are named.
    static let pairRoster = roster(
        "club_sunday", "Sunday people",
        [("Ben", [.monday, .thursday]), ("Debby", [.tuesday, .friday])])

    /// Kitchen table active with its five, Maya the viewer, and Ben's proposal of Leila open, with
    /// Alex's of Nina in it for FQ144's two candidates (G03-approve: handoffs 4 and 8; FQ54, FQ60).
    static func kitchenRevision(nina: Bool = false, decision: RosterDecision = .pending)
        -> RosterRevision
    {
        let people = ["Ben", "Maya", "Alex", "Sam", "Debby"].map {
            Person(membershipID: "mem_\($0)", displayName: $0, avatarVersion: nil)
        }
        var candidates = [
            Candidate(id: "cand_leila", name: "Leila", proposedBy: people[0], invitation: nil)
        ]
        if nina {
            candidates.append(
                Candidate(id: "cand_nina", name: "Nina", proposedBy: people[2], invitation: nil))
        }
        return RosterRevision(
            id: "rev_leila", version: 3, club: kitchenAsMaya, state: .open, proposedBy: people[0],
            members: people, candidates: candidates, myDecision: decision, supersededBy: nil)
    }

    /// Kitchen table's five, one day each, Maya the viewer unless `viewer` says otherwise (Ben,
    /// Leila's proposer, in handoff 11's frame 5), with `open` as its open revision.
    static func kitchenRoster(open: RosterRevision?, viewer: String = "Maya") -> Roster {
        roster(
            "club_kitchen", "Kitchen table",
            [
                ("Ben", [.monday]), ("Maya", [.tuesday]), ("Alex", [.wednesday]),
                ("Sam", [.thursday]), ("Debby", [.friday]),
            ], viewer: viewer, open: open)
    }

    private static let kitchenAsMaya = ClubRef(
        id: "club_kitchen", name: "Kitchen table", timezone: "America/New_York",
        myMembershipID: "mem_Maya")

    /// Sunday people before it starts, Ben its creator and only member, with Ben's first roster
    /// open: Ben, then Maya, Alex, Sam, Debby and Nina as Ben proposed them, Ben's approval counted
    /// by proposing (FQ60; handoff 5's `G05-members-proposed`).
    static let sundayProposal = proposal(
        ["Maya", "Alex", "Sam", "Debby", "Nina"], id: "rev_sunday", version: 1, decision: .approved)

    /// The revision the server made when Debby accepted under a name Ben didn't give (FQ84), which
    /// Ben must approve (`G05-members-proposed-approve`, FQ145's default).
    static let sundayRenamed = proposal(
        ["Debby"], id: "rev_debby", version: 2, decision: .pending)

    /// Sunday people's proposed roster as Ben reads it: Ben, then `names` as candidates of the
    /// open revision `id` at `version`, with Ben's `decision` on it.
    private static func proposal(
        _ names: [String], id: String, version: Int, decision: RosterDecision
    ) -> ProposedRoster {
        let club = ClubRef(
            id: "club_sunday", name: "Sunday people", timezone: "America/New_York",
            myMembershipID: "mem_Ben")
        let ben = Person(membershipID: "mem_Ben", displayName: "Ben", avatarVersion: nil)
        let revision = RosterRevision(
            id: id, version: version, club: club, state: .open, proposedBy: ben, members: [ben],
            candidates: names.map {
                Candidate(
                    id: "cand_\($0.lowercased())", name: $0, proposedBy: ben, invitation: nil)
            },
            myDecision: decision, supersededBy: nil)
        let list = MemberList(
            serverClock: ServerClock(serverNow: now, receivedAt: .now), club: club,
            members: [Member(person: ben, position: 1, cover: nil, nextDay: nil, nextUp: false)],
            openRevision: revision)
        return ProposedRoster(list, open: revision)
    }

    /// The roster of `id` with each name's weekdays, in that order, Ben the viewer unless
    /// `viewer` says, and `open` as its open revision.
    static func roster(
        _ id: String, _ name: String, _ days: [(String, [Weekday])], viewer: String = "Ben",
        open: RosterRevision? = nil
    ) -> Roster {
        let ref = ClubRef(
            id: id, name: name, timezone: "America/New_York", myMembershipID: "mem_\(viewer)")
        let clock = ServerClock(serverNow: now, receivedAt: .now)
        let people = days.map { name, _ in
            Person(membershipID: "mem_\(name)", displayName: name, avatarVersion: nil)
        }
        let members = MemberList(
            serverClock: clock, club: ref,
            members: people.enumerated().map { index, person in
                Member(person: person, position: index + 1, cover: nil, nextDay: nil, nextUp: false)
            },
            openRevision: open)
        let week = ClubWeek(
            serverClock: clock, club: ref,
            assignments: zip(people, days).flatMap { person, day in
                day.1.map { WeekdayAssignment(weekday: $0, person: person) }
            })
        return Roster(members, week: week)
    }

    /// The club list holding `clubs`, in that order.
    static func listed(_ clubs: ClubSummary...) -> RootModel.Clubs {
        .listed(
            ClubList(
                serverClock: ServerClock(serverNow: now, receivedAt: .now), clubs: clubs,
                invitations: []))
    }

    private static let now = Date(timeIntervalSince1970: 1_793_000_000)

    private static func club(
        _ id: String, _ name: String, _ state: ClubState, members: Int = 1,
        open: Occurrence? = nil, next: Occurrence? = nil
    ) -> ClubSummary {
        ClubSummary(
            ref: ClubRef(
                id: id, name: name, timezone: "America/New_York", myMembershipID: "mem_ben_\(id)"),
            state: state, memberCount: members, openDay: open, nextDay: next)
    }

    private static func day(
        of club: String, star: String, on date: LocalDate, phase: OccurrencePhase
    ) -> Occurrence {
        Occurrence(
            id: "occ_\(club)_\(star)", clubID: club,
            star: Person(membershipID: "mem_\(star)", displayName: star, avatarVersion: nil),
            localDate: date, revealAt: now, closeAt: now, phase: phase)
    }

    private static func november(_ day: Int) -> LocalDate {
        LocalDate(year: 2026, month: 11, day: day)!
    }
}

/// Home for an active or paused club (`RootModel.Home`), each state its own fixture, as its frame
/// draws it (book p12): the server's time when Home answered, the club, and the days it sent.
/// Each is made afresh, its clock received as it's drawn, so a countdown reads the frame's
/// minutes however late the snapshot runs. Ben is the viewer; nobody has a photograph yet, as
/// avatars aren't read (a known difference).
extension ClubFixtures {
    static let sundayActive = club("club_sunday", "Sunday people", .active, members: 6)

    /// `H01-waiting` (2.1's): Debby's Friday at 1:41 AM on Friday 6 November 2026 in New York,
    /// 5 hours 19 minutes before it opens; Sam's Thursday the most recent past day.
    static var waitingFriday: RootModel.Home {
        waiting(
            in: sundayActive, at: 1_793_947_260,
            next: occurrence(sundayActive, "Debby", november(6)),
            past: occurrence(sundayActive, "Sam", november(5)))
    }

    /// `H01-sunday` (2.1's): Ben's own Monday at 1:01 AM on Sunday 8 November, 29 hours 59
    /// minutes away, "1d 5h 59m"; Nina's Saturday the most recent past day.
    static var waitingSunday: RootModel.Home {
        waiting(
            in: sundayActive, at: 1_794_117_660,
            next: occurrence(sundayActive, "Ben", november(9)),
            past: occurrence(sundayActive, "Nina", november(7)))
    }

    /// `H01-after-close` (2.1's), `H01-travelling` (handoff 6's, Ben in London) and
    /// `H01-travelling-dateline` (handoff 12's, Ben in Auckland): Nina's Saturday at 1:01 AM on
    /// Saturday 7 November in New York, 5 hours 59 minutes before it opens; Debby's Friday the most
    /// recent past day.
    static var waitingSaturday: RootModel.Home {
        waiting(
            in: sundayActive, at: 1_794_031_260,
            next: occurrence(sundayActive, "Nina", november(7)),
            past: occurrence(sundayActive, "Debby", november(6)))
    }

    /// `H01-paused-own-day` (handoff 12's frame 8): Kitchen table paused, with Ben's own Monday 23
    /// November announced, at 9:41 AM on Monday 16 November, 6 days 21 hours 19 minutes away.
    static var pausedOwnDay: RootModel.Home {
        waiting(
            in: kitchenPaused, at: 1_794_840_060,
            next: occurrence(kitchenPaused, "Ben", november(23)), past: nil, paused: true)
    }

    /// `H01-paused-own-day` with a past day the server sent, Debby's Friday 13 November, from
    /// before Kitchen table paused: frame 8's fixture has none, but handoff 12's
    /// `pastDayCard.scope` includes a paused waiting Home.
    static var pausedOwnDayWithPast: RootModel.Home {
        waiting(
            in: kitchenPaused, at: 1_794_840_060,
            next: occurrence(kitchenPaused, "Ben", november(23)),
            past: occurrence(kitchenPaused, "Debby", november(13)), paused: true)
    }

    /// `H01-quiet` (2.1's): Debby's Friday open with nothing added, at 9:41 AM on Friday 6
    /// November; Nina's Saturday next.
    static var quietFriday: RootModel.Home {
        quiet(
            in: sundayActive, at: 1_793_976_060,
            day: occurrence(sundayActive, "Debby", november(6), phase: .open), isStar: false,
            next: occurrence(sundayActive, "Nina", november(7)))
    }

    /// `H01-quiet-your-day` (handoff 12's frame 9): Ben's own Monday 9 November open with nothing
    /// added, at 9:41 AM; Maya's Tuesday 10 November next.
    static var quietMonday: RootModel.Home {
        quiet(
            in: sundayActive, at: 1_794_235_260,
            day: occurrence(sundayActive, "Ben", november(9), phase: .open), isStar: true,
            next: occurrence(sundayActive, "Maya", november(10)))
    }

    /// `H01-quiet-your-day` for a paused club (built from handoff 12's `home.pausedOwn`, with no
    /// frame): Kitchen table paused, Ben's own Monday 16 November open with nothing added, at
    /// 9:41 AM, and no day announced after it.
    static var quietOwnDayPaused: RootModel.Home {
        quiet(
            in: kitchenPaused, at: 1_794_840_060,
            day: occurrence(kitchenPaused, "Ben", november(16), phase: .open), isStar: true,
            next: nil, paused: true)
    }

    /// `H01-no-days` (handoff 12's frame 7): Sunday people with no day coming, at 9:41 AM on
    /// Monday 16 November, and no past day.
    static var noDaysMonday: RootModel.Home {
        noDays(in: sundayActive, at: 1_794_840_060, past: nil)
    }

    /// The same Home with a past day the server sent (#164's `recent_days`), Debby's Friday 13
    /// November: frame 7's fixture has none, but handoff 12's `pastDayCard.scope` includes
    /// no-days Home.
    static var noDaysMondayWithPast: RootModel.Home {
        noDays(
            in: sundayActive, at: 1_794_840_060,
            past: occurrence(sundayActive, "Debby", november(13), phase: .past))
    }

    /// The same Home with the viewer's own last Monday, 9 November, in Memories.
    static var noDaysMondayWithOwnPast: RootModel.Home {
        noDays(
            in: sundayActive, at: 1_794_840_060,
            past: occurrence(sundayActive, "Ben", november(9), phase: .past))
    }

    private static func noDays(in club: ClubSummary, at seconds: TimeInterval, past: Occurrence?)
        -> RootModel.Home
    {
        .noDays(
            RootModel.ClubDaysHome(
                serverClock: ServerClock(
                    serverNow: Date(timeIntervalSince1970: seconds), receivedAt: .now),
                club: club.ref, pastDay: past))
    }

    private static func waiting(
        in club: ClubSummary, at seconds: TimeInterval, next: Occurrence, past: Occurrence?,
        paused: Bool = false
    ) -> RootModel.Home {
        let now = Date(timeIntervalSince1970: seconds)
        return .waiting(
            RootModel.WaitingHome(
                serverClock: ServerClock(serverNow: now, receivedAt: .now), club: club.ref,
                clubToday: today(now), next: next, pastDay: past, paused: paused))
    }

    private static func quiet(
        in club: ClubSummary, at seconds: TimeInterval, day: Occurrence, isStar: Bool,
        next: Occurrence?, paused: Bool = false
    ) -> RootModel.Home {
        let now = Date(timeIntervalSince1970: seconds)
        return .quiet(
            RootModel.QuietHome(
                serverClock: ServerClock(serverNow: now, receivedAt: .now), club: club.ref,
                day: ClubHome.OpenDay(
                    occurrence: day, isStar: isStar, joinedLater: false, addTarget: nil,
                    holdsCards: false),
                next: next, paused: paused))
    }

    /// An occurrence of `club`'s on `date`, opening at 7 AM in New York (noon UTC in November)
    /// and closing at 1 AM the next morning; the viewer's own when the star is Ben.
    private static func occurrence(
        _ club: ClubSummary, _ star: String, _ date: LocalDate,
        phase: OccurrencePhase = .collecting
    ) -> Occurrence {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let noon = calendar.date(
            from: DateComponents(year: date.year, month: date.month, day: date.day, hour: 12))!
        let membership = star == "Ben" ? club.ref.myMembershipID : "mem_\(star.lowercased())"
        return Occurrence(
            id: "occ_\(club.id)_\(date.iso)", clubID: club.id,
            star: Person(membershipID: membership, displayName: star, avatarVersion: nil),
            localDate: date, revealAt: noon, closeAt: noon.addingTimeInterval(18 * 3600),
            phase: phase)
    }

    /// The club's date at `now` in New York.
    private static func today(_ now: Date) -> LocalDate {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let parts = calendar.dateComponents([.year, .month, .day], from: now)
        return LocalDate(year: parts.year!, month: parts.month!, day: parts.day!)!
    }
}

/// The day picker's states (`DayPickerScreen`; `docs/plans/ios-b2-choose-days.md` section 6),
/// each its frame's own fixture (book p12): Sunday people's first days as handoff 6's and 12's
/// frames draw them, the pair (Ben and Debby, two days each, named as the book's other clubs are),
/// Kitchen table with Leila, its new member (handoff 12's frame 5), and Alex picking a freed day
/// (frame 6). Each viewer sees only the names the contract gives them (FQ46, FQ48).
extension ClubFixtures {
    /// One weekday of a fixture's proposal, as the viewer sees it.
    enum PickedDay {
        /// The viewer's: held while choosing, or confirmed, with the server's first date in
        /// November 2026.
        case yours(firstDate: Int? = nil, suggested: Bool = false)
        /// Another member's confirmed day.
        case taken(String)
        /// One other member holds it, unconfirmed (`held_by`).
        case held(String)
        /// Nobody holds it.
        case free(suggested: Bool = false)
        /// The viewer holds it with these members, the viewer among them, in roster order.
        case clash([String])
        /// Two or more others hold it.
        case noReveal
    }

    /// What the picker draws, for whom, in which club.
    struct Picking {
        let club: ClubRef
        let viewer: String
        let shown: DayPickerModel.Shown
    }

    /// The picker on `week`, Monday to Saturday, as `viewer` sees it in `club`: still choosing,
    /// or confirmed (reopened, or the receipt with `phase`).
    static func picking(
        _ week: [PickedDay], club: String = "Sunday people", viewer: String = "Ben",
        days: Int = 1, reason: ScheduleProposal.Reason = .activation, confirmed: Bool = false,
        phase: DayPickerModel.Phase? = nil, busy: DayPickerModel.Busy? = nil,
        line: DayPickerModel.Line? = nil
    ) -> Picking {
        let viewerID = "mem_\(viewer.lowercased())"
        func person(_ name: String) -> Person {
            Person(
                membershipID: name == viewer ? viewerID : "mem_\(name.lowercased())",
                displayName: name, avatarVersion: nil)
        }
        func slot(_ weekday: Weekday, _ day: PickedDay) -> ScheduleSlot {
            switch day {
            case .yours(let first, let suggested):
                ScheduleSlot(
                    weekday: weekday, state: .yours, owner: nil, holders: [], heldBy: nil,
                    firstDate: first.map(november), suggested: suggested)
            case .taken(let name):
                ScheduleSlot(
                    weekday: weekday, state: .taken, owner: person(name), holders: [],
                    heldBy: nil, firstDate: nil, suggested: false)
            case .held(let name):
                ScheduleSlot(
                    weekday: weekday, state: .available, owner: nil, holders: [],
                    heldBy: person(name), firstDate: nil, suggested: false)
            case .free(let suggested):
                ScheduleSlot(
                    weekday: weekday, state: .available, owner: nil, holders: [], heldBy: nil,
                    firstDate: nil, suggested: suggested)
            case .clash(let names):
                ScheduleSlot(
                    weekday: weekday, state: .clash, owner: nil, holders: names.map(person),
                    heldBy: nil, firstDate: nil, suggested: false)
            case .noReveal:
                ScheduleSlot(
                    weekday: weekday, state: .noReveal, owner: nil, holders: [], heldBy: nil,
                    firstDate: nil, suggested: false)
            }
        }
        let slots = zip(Weekday.allCases, week).map { slot($0.0, $0.1) }
        let proposal = ScheduleProposal(
            id: "prop_\(club.lowercased().replacingOccurrences(of: " ", with: "_"))", version: 3,
            reason: reason, daysPerMember: days, slots: slots,
            myDays: slots.filter { $0.state == .yours || $0.state == .clash }.map(\.weekday),
            myState: confirmed ? .confirmed : .choosing, state: .open)
        return Picking(
            club: ClubRef(
                id: "club_\(club.lowercased().replacingOccurrences(of: " ", with: "_"))",
                name: club, timezone: "America/New_York", myMembershipID: viewerID),
            viewer: viewer,
            shown: DayPickerModel.Shown(
                proposal: proposal, phase: phase ?? (confirmed ? .reopened : .choosing),
                busy: busy, line: line))
    }

    /// `G04-one-day` (handoff 6): Ben holds Monday, proposed for Ben; each other day is proposed
    /// for its member, who holds it.
    static var pickOneDay: Picking {
        picking([
            .yours(suggested: true), .held("Maya"), .held("Alex"), .held("Sam"), .held("Debby"),
            .held("Nina"),
        ])
    }

    /// `G04-two-days` (handoff 6): the pair, Ben holding Monday and Thursday, Debby's Tuesday and
    /// Friday confirmed.
    static var pickTwoDays: Picking {
        picking(
            [.yours(), .taken("Debby"), .free(), .yours(), .taken("Debby"), .free()], days: 2)
    }

    /// `G04-two-days-one-chosen` (handoff 6): Ben set aside Thursday, proposed for Ben, and holds
    /// Monday alone.
    static var pickTwoDaysOneChosen: Picking {
        picking(
            [.yours(), .taken("Debby"), .free(), .free(suggested: true), .taken("Debby"), .free()],
            days: 2)
    }

    /// Two days each, both held, one of them contested (the needs list's item 95): Ben holds
    /// Monday and Friday, which Maya holds too, so no other day can be chosen: Debby's proposed
    /// Tuesday, Wednesday contested by others, and Thursday and Saturday free. Read, not drawn.
    static var pickTwoDaysFull: Picking {
        picking(
            [.yours(), .held("Debby"), .noReveal, .free(), .clash(["Ben", "Maya"]), .free()],
            days: 2)
    }

    /// `G04-conflict` (handoff 6): Ben and Debby both hold Friday; Ben's proposed Monday free.
    static var pickConflict: Picking {
        picking([
            .free(suggested: true), .taken("Maya"), .taken("Alex"), .taken("Sam"),
            .clash(["Ben", "Debby"]), .taken("Nina"),
        ])
    }

    /// `G04-conflict-three` (handoff 6): Ben and Alex chose Debby's proposed Friday; nobody
    /// confirmed.
    static var pickConflictThree: Picking {
        picking([
            .free(suggested: true), .held("Maya"), .free(), .held("Sam"),
            .clash(["Ben", "Alex", "Debby"]), .held("Nina"),
        ])
    }

    /// `G04-contested-other` (handoff 6): the same week as Sam sees it, holding Sam's proposed
    /// Thursday: Friday contested, with no names.
    static var pickContestedOther: Picking {
        picking(
            [.free(), .held("Maya"), .free(), .yours(suggested: true), .noReveal, .held("Nina")],
            viewer: "Sam")
    }

    /// `G04-confirm-refused` (handoff 6): Debby's Confirm Friday refused, Ben having chosen it a
    /// moment earlier.
    static var pickConfirmRefused: Picking {
        picking(
            [
                .free(), .held("Maya"), .held("Alex"), .held("Sam"), .clash(["Ben", "Debby"]),
                .held("Nina"),
            ], viewer: "Debby", line: .confirmContested(.friday))
    }

    /// Handoff 12's frames 3 and 4: Ben holds Monday, Alex has confirmed Wednesday, the others
    /// hold their proposed days.
    private static let frameThreeWeek: [PickedDay] = [
        .yours(), .held("Maya"), .taken("Alex"), .held("Sam"), .held("Debby"), .held("Nina"),
    ]

    /// `G04-day-taken` (handoff 12's frame 3).
    static var pickDayTaken: Picking {
        picking(frameThreeWeek, line: .chooseTaken(.wednesday, owner: "Alex"))
    }

    /// `G04-confirm-failed` (handoff 12's frame 4).
    static var pickConfirmFailed: Picking {
        picking(frameThreeWeek, line: .confirmFailed([.monday], .network))
    }

    /// `G04-choose-failed` (built from spec, no frame): frame 3's week after Ben's tap on Maya's
    /// proposed Tuesday got no answer; Ben still holds Monday.
    static var pickChooseFailed: Picking {
        picking(frameThreeWeek, line: .chooseFailed(.tuesday, .network))
    }

    /// `G04-week-changed` (built from spec, no frame): frame 4's week read again after Confirm
    /// Monday was refused because the proposal changed.
    static var pickWeekChanged: Picking {
        picking(frameThreeWeek, line: .weekChanged)
    }

    /// `G04-confirm-taken` (built from spec, no frame): Alex confirmed Monday just before Ben's
    /// Confirm Monday, so Ben holds no day and Confirm waits for one; Wednesday, which Alex had
    /// proposed, is free.
    static var pickConfirmTaken: Picking {
        picking(
            [.taken("Alex"), .held("Maya"), .free(), .held("Sam"), .held("Debby"), .held("Nina")],
            line: .confirmTaken(.monday, owner: "Alex"))
    }

    /// `G04-confirming` (built from handoff 12's `confirm.busy`, no frame): frame 4's week while
    /// Confirm Monday is out.
    static var pickConfirming: Picking {
        picking(frameThreeWeek, busy: .confirming([.monday]))
    }

    /// `G04-confirmed` (handoff 12's frame 1): Ben's Monday confirmed, starting on 9 November;
    /// Debby's unconfirmed Friday has no name.
    static var pickConfirmed: Picking {
        picking(
            [
                .yours(firstDate: 9), .taken("Maya"), .taken("Alex"), .taken("Sam"), .free(),
                .taken("Nina"),
            ], confirmed: true, phase: .receipt)
    }

    /// `G04-confirmed-many` (handoff 6): the pair after Ben confirmed Monday and Thursday, with
    /// the first dates the server sends since handoff 12.
    static var pickConfirmedMany: Picking {
        picking(
            [
                .yours(firstDate: 9), .taken("Debby"), .free(), .yours(firstDate: 12),
                .taken("Debby"), .free(),
            ], days: 2, confirmed: true, phase: .receipt)
    }

    /// `G04-confirmed-others` (handoff 5): Maya after confirming Tuesday, with Friday contested:
    /// no names, and "Confirmed days will go ahead.".
    static var pickConfirmedOthers: Picking {
        picking(
            [
                .free(), .yours(firstDate: 10), .taken("Alex"), .taken("Sam"), .noReveal,
                .taken("Nina"),
            ], viewer: "Maya", confirmed: true, phase: .receipt)
    }

    /// `G04-own-confirmed` (handoff 12's frame 2): frame 1's week, reopened.
    static var pickOwnConfirmed: Picking {
        picking(
            [
                .yours(firstDate: 9), .taken("Maya"), .taken("Alex"), .taken("Sam"), .free(),
                .taken("Nina"),
            ], confirmed: true)
    }

    /// `G04-change` (handoff 12's frame 5): Leila, Kitchen table's new member, choosing Saturday,
    /// the club's days taken by their members.
    static var pickChange: Picking {
        picking(
            [
                .taken("Ben"), .taken("Maya"), .taken("Alex"), .taken("Sam"), .taken("Debby"),
                .yours(),
            ], club: "Kitchen table", viewer: "Leila", reason: .membershipChange)
    }

    /// `G04-change-freed` (handoff 12's frame 6): Alex choosing Thursday from the days freed when
    /// Sunday people became four.
    static var pickChangeFreed: Picking {
        picking(
            [.taken("Ben"), .taken("Debby"), .taken("Maya"), .yours(), .free(), .free()],
            viewer: "Alex", reason: .membershipChange)
    }

    /// H01-confirm-days asking for `days` days, on the proposal `G04-one-day` or `G04-two-days`
    /// shows.
    static func confirmDays(_ days: Int) -> RootModel.Home {
        .confirmDays(
            RootModel.ChoosingHome(
                club: sundayActive.ref,
                proposal: (days > 1 ? pickTwoDays : pickOneDay).shown.proposal))
    }
}
