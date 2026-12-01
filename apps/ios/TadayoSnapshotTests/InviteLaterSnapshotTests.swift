import SwiftUI
import TadayoCore
import XCTest

@testable import Tadayo

/// Inviting someone into an active or paused club (7c; `docs/plans/ios-b1-approve.md` section 2;
/// `docs/plans/ios-b2-club-week.md` section 1): Club details with Invite someone (handoff 8's
/// frame 16, `G05-club-details-active`; handoff 6's `G05-club-details-paused`), the person's
/// invitation page (frame 14, `G05-members-invite`) in each of its link's states, its failure,
/// loading and removing forms (handoff 12's `invitationPageMore`), and Members with the proposer's
/// own proposed row. Ben, the viewer, proposed
/// Nina into Sunday people's five, as frame 14 draws it. The links are made up: no server made
/// them, and none is drawn or read.
@MainActor
final class InviteLaterSnapshotTests: XCTestCase {
    func testG05ClubDetailsActive() {
        snap(details(canInvite: true), named: "G05-club-details-active")
    }

    func testG05ClubDetailsPaused() {
        snap(
            pushed(
                ClubDetailsScreen(
                    details: .loaded(Later.kitchenPaused), retry: {}, openMembers: {},
                    canInvite: true)),
            named: "G05-club-details-paused")
    }

    func testG05MembersInvite() {
        snap(page(Later.nina(.live, shared: true)), named: "G05-members-invite")
    }

    func testG05MembersInviteNotShared() {
        snap(page(Later.nina(.live)), named: "G05-members-invite-not-shared")
    }

    func testG05MembersInviteLiveNotHeld() {
        snap(page(Later.nina(.live, kept: false)), named: "G05-members-invite-live-not-held")
    }

    func testG05MembersInviteUsed() {
        snap(page(Later.nina(.used, shared: true)), named: "G05-members-invite-used")
    }

    func testG05MembersInviteUsedMissing() {
        snap(page(Later.nina(.used, kept: false)), named: "G05-members-invite-used-missing")
    }

    func testG05MembersInviteAccepted() {
        snap(page(Later.nina(.accepted)), named: "G05-members-invite-accepted")
    }

    func testG05MembersInviteRevoked() {
        snap(page(Later.nina(.revoked)), named: "G05-members-invite-revoked")
    }

    func testG05MembersInviteExpired() {
        snap(page(Later.nina(.expired)), named: "G05-members-invite-expired")
    }

    func testG05MembersInviteFailed() {
        snap(
            page(Later.nina(.revoked), failure: .createNewLink(name: "Nina", network: true)),
            named: "G05-members-invite-failed")
    }

    func testG05MembersInviteLoading() {
        snap(
            pushed(MemberInvitationScreen(state: .loading, row: nil)),
            named: "G05-members-invite-loading", busy: true)
    }

    func testG05MembersInviteRemoving() {
        // Built from spec, as Revoke link's form: "Removing…" in the status's place, no glyph,
        // every control waiting, the primary idle.
        snap(
            page(Later.nina(.live, shared: true), busy: true, removing: true),
            named: "G05-members-invite-removing")
    }

    func testG05MembersWithProposedOwn() {
        snap(members(Later.sundayWithNina), named: "G05-members-with-proposed-own")
    }

    // MARK: Club details' Invite someone

    func testInviteSomeoneShowsOnlyWhenOfferedBetweenMembersAndSchedule() {
        let elements = AccessibilityElements.of(details(canInvite: true))
        let members = elements.firstIndex { $0.label.hasPrefix("Members") }
        let invite = elements.firstIndex { $0.label == "Invite someone" }
        let schedule = elements.firstIndex { $0.label.hasPrefix("Schedule") }
        XCTAssertNotNil(invite, "\(elements)")
        XCTAssertLessThan(members ?? .max, invite ?? .min, "\(elements)")
        XCTAssertLessThan(invite ?? .max, schedule ?? .min, "\(elements)")
        let row = invite.map { elements[$0] }
        XCTAssertEqual(row?.hint, "Propose a new member for Sunday people.", "\(elements)")
        XCTAssertTrue(row?.traits.contains(.button) ?? false, "\(elements)")

        let without = AccessibilityElements.of(details(canInvite: false))
        XCTAssertFalse(without.contains { $0.label.contains("Invite") }, "\(without)")
    }

    func testAPausedClubOffersInviteSomeoneAndSaysItsOneMember() {
        // Handoff 5's `pausedOwnAnnounced.invitationControl`: Invite someone below Members and
        // above Schedule; the line under the name stays `details.footer`'s.
        let elements = AccessibilityElements.of(
            pushed(
                ClubDetailsScreen(
                    details: .loaded(Later.kitchenPaused), retry: {}, openMembers: {},
                    canInvite: true)))
        XCTAssertTrue(
            elements.contains { $0.label == "1 member\u{00A0}· New York" }, "\(elements)")
        let members = elements.firstIndex { $0.label.hasPrefix("Members") }
        let invite = elements.firstIndex { $0.label == "Invite someone" }
        let schedule = elements.firstIndex { $0.label.hasPrefix("Schedule") }
        XCTAssertLessThan(members ?? .max, invite ?? .min, "\(elements)")
        XCTAssertLessThan(invite ?? .max, schedule ?? .min, "\(elements)")
        XCTAssertEqual(
            invite.map { elements[$0].hint }, "Propose a new member for Kitchen table.",
            "\(elements)")
    }

    func testScheduleOpensTheClubsWeek() {
        var opened = 0
        let view = NavigationStack {
            ClubDetailsScreen(
                details: .loaded(Later.sundayDetail), retry: {}, openMembers: {},
                openSchedule: { opened += 1 })
        }
        XCTAssertTrue(
            AccessibilityElements.activate(
                "Schedule, 7\u{202F}AM to 1\u{202F}AM the next morning", in: view))
        XCTAssertEqual(opened, 1)
    }

    func testInviteSomeoneOpensTheNameStep() {
        var opened = 0
        let view = NavigationStack {
            ClubDetailsScreen(
                details: .loaded(Later.sundayDetail), retry: {}, openMembers: {},
                canInvite: true, invite: { opened += 1 })
        }
        XCTAssertTrue(AccessibilityElements.activate("Invite someone", in: view))
        XCTAssertEqual(opened, 1)
    }

    // MARK: The person's invitation page

    func testThePageReadsItsTitleThePersonTheCardAndTheWords() {
        let elements = AccessibilityElements.of(page(Later.nina(.live, shared: true)))
        let title = elements.first { $0.label == "Nina’s invitation" }
        XCTAssertTrue(title?.isHeader ?? false, "\(elements)")
        for words in [
            "Sunday people", "5 current members",
            "Shared. Each person gets a separate link.",
            "New members need everyone’s approval. Nina will see only drops shared after joining.",
        ] {
            XCTAssertTrue(elements.contains { $0.label == words }, "\(words) \(elements)")
        }
        // The person is one element, as Members' proposed row reads, and opens nothing.
        let nina = elements.first { $0.label == "Nina. Proposed by Ben. Proposed." }
        XCTAssertNotNil(nina, "\(elements)")
        XCTAssertFalse(nina?.traits.contains(.button) ?? true, "\(elements)")
        // Handoff 8's spoken names for the two controls.
        let share = elements.first { $0.label == "Share again for Nina" }
        let more = elements.first { $0.label == "More options for Nina’s invitation" }
        XCTAssertTrue(share?.traits.contains(.button) ?? false, "\(elements)")
        XCTAssertNotNil(more, "\(elements)")
        XCTAssertFalse(share?.traits.contains(.notEnabled) ?? true, "\(elements)")
        // Nothing counts who has decided (T33).
        XCTAssertFalse(elements.contains { $0.label.contains("approved") }, "\(elements)")
    }

    func testEachLinkStateOffersTheSetupListsActions() {
        let cases: [(InvitationRow, String?, Bool, String)] = [
            (Later.nina(.live), "Share link for Nina", true, "Not shared."),
            (Later.nina(.live, shared: true), "Share again for Nina", true, "Shared."),
            (
                Later.nina(.live, kept: false), "Create new link for Nina", true,
                "Link not on this phone. A new link replaces the previous link."
            ),
            (
                Later.nina(.used, shared: true), "Share again for Nina", true,
                "Needs to accept again."
            ),
            (
                Later.nina(.used, kept: false), nil, true,
                "Needs to accept again. This invitation link isn’t saved on this device. Nina can "
                    + "reopen the invitation already received."
            ),
            (Later.nina(.accepted), nil, true, "Accepted."),
            // Its only link item is the primary's Create new link: More options holds Remove
            // invitation alone (handoff 12's `invitationPageMore`).
            (Later.nina(.revoked), "Create new link for Nina", true, "Link revoked."),
            (Later.nina(.expired), "Create new link for Nina", true, "Link expired."),
        ]
        for (row, primary, more, card) in cases {
            let elements = AccessibilityElements.of(page(row))
            let state = "\(row.status)"
            // The link's address is never read, in any state, whether the phone keeps it or not
            // (T52).
            XCTAssertFalse(
                elements.contains { element in
                    [element.label, element.value, element.hint].contains {
                        $0.contains("tadayo.app") || $0.contains("http") || $0.contains("#")
                    }
                }, "\(state) \(elements)")
            XCTAssertTrue(
                elements.contains { $0.label == "\(card) Each person gets a separate link." },
                "\(state) \(elements)")
            let buttons = elements.filter {
                $0.traits.contains(.button) && $0.label != "Back" && !$0.label.isEmpty
            }
            XCTAssertEqual(
                buttons.map(\.label),
                [primary, more ? "More options for Nina’s invitation" : nil].compactMap { $0 },
                "\(state) \(elements)")
        }
        // A live link not on this phone says what Create new link does (handoff 9).
        let notHeld = AccessibilityElements.of(page(Later.nina(.live, kept: false)))
        XCTAssertEqual(
            notHeld.first { $0.label == "Create new link for Nina" }?.hint,
            "A new link replaces the previous link.", "\(notHeld)")
    }

    func testMoreOptionsEndsInRemoveInvitationInEveryState() {
        // The system's menu isn't read until it opens: its items, by state, as the page builds
        // them, the setup list's row's for one person (handoff 12's `invitationPageMore`;
        // `InviteLaterUITests` opens it and reads Revoke link's and Remove invitation's
        // confirmations).
        let cases: [(InvitationRow, [InvitationRow.MenuItem])] = [
            (Later.nina(.live), [.revokeLink, .removeInvitation]),
            (Later.nina(.live, shared: true), [.revokeLink, .removeInvitation]),
            (Later.nina(.live, kept: false), [.revokeLink, .removeInvitation]),
            (Later.nina(.used, shared: true), [.removeInvitation]),
            (Later.nina(.used, kept: false), [.removeInvitation]),
            (Later.nina(.accepted), [.removeInvitation]),
            (Later.nina(.revoked), [.removeInvitation]),
            (Later.nina(.expired), [.removeInvitation]),
        ]
        for (row, items) in cases {
            XCTAssertEqual(MemberInvitationScreen.moreItems(row), items, "\(row.status)")
        }
    }

    func testThePrimaryActsForThePerson() {
        var done: [String] = []
        let actions = MemberInvitationActions(
            share: { done.append("share") }, createNewLink: { done.append("new") })
        XCTAssertTrue(
            AccessibilityElements.activate(
                "Share again for Nina", in: page(Later.nina(.live, shared: true), actions: actions))
        )
        XCTAssertTrue(
            AccessibilityElements.activate(
                "Create new link for Nina", in: page(Later.nina(.revoked), actions: actions)))
        XCTAssertEqual(done, ["share", "new"])
    }

    func testAFailureReadsItsLineAndKeepsTheActions() {
        let elements = AccessibilityElements.of(
            page(Later.nina(.revoked), failure: .createNewLink(name: "Nina", network: true)))
        XCTAssertTrue(
            elements.contains {
                $0.label
                    == "Couldn’t create a new invitation link for Nina. Check your connection and "
                    + "try again."
            }, "\(elements)")
        let retry = elements.first { $0.label == "Create new link for Nina" }
        XCTAssertFalse(retry?.traits.contains(.notEnabled) ?? true, "\(elements)")
    }

    func testWhileAnActionIsOutBothControlsWaitAndThePrimarySaysSo() {
        let elements = AccessibilityElements.of(page(Later.nina(.live, shared: true), busy: true))
        let share = elements.first { $0.label == "Share again for Nina" }
        XCTAssertTrue(share?.traits.contains(.notEnabled) ?? false, "\(elements)")
        XCTAssertEqual(share?.value, "In progress", "\(elements)")
        let more = elements.first { $0.label == "More options for Nina’s invitation" }
        XCTAssertTrue(more?.traits.contains(.notEnabled) ?? false, "\(elements)")
    }

    func testWhileARevokeIsOutTheCardSaysSo() {
        let elements = AccessibilityElements.of(
            page(Later.nina(.live, shared: true), revoking: true))
        XCTAssertTrue(
            elements.contains { $0.label == "Revoking link… Each person gets a separate link." },
            "\(elements)")
        let share = elements.first { $0.label == "Share again for Nina" }
        XCTAssertTrue(share?.traits.contains(.notEnabled) ?? false, "\(elements)")
        XCTAssertNotEqual(share?.value, "In progress", "\(elements)")
    }

    func testWhileARemovalIsOutTheCardSaysRemovingAndEveryControlWaits() {
        let elements = AccessibilityElements.of(
            page(Later.nina(.live, shared: true), busy: true, removing: true))
        // Read as the status, with no full stop after its own ellipsis.
        XCTAssertTrue(
            elements.contains { $0.label == "Removing… Each person gets a separate link." },
            "\(elements)")
        XCTAssertFalse(elements.contains { $0.label.hasPrefix("Shared") }, "\(elements)")
        let share = elements.first { $0.label == "Share again for Nina" }
        XCTAssertTrue(share?.traits.contains(.notEnabled) ?? false, "\(elements)")
        // The card says what's on its way: the primary isn't the one in progress.
        XCTAssertNotEqual(share?.value, "In progress", "\(elements)")
        let more = elements.first { $0.label == "More options for Nina’s invitation" }
        XCTAssertTrue(more?.traits.contains(.notEnabled) ?? false, "\(elements)")
    }

    func testTheLoadingAndFailureFormsAreTheSetupLists() {
        XCTAssertTrue(
            AccessibilityElements.of(pushed(MemberInvitationScreen(state: .loading, row: nil)))
                .contains { $0.label == "Loading invitations…" })
        let failed = AccessibilityElements.of(
            pushed(MemberInvitationScreen(state: .failed(.network), row: nil)))
        XCTAssertTrue(
            failed.contains { $0.label == "Couldn’t load invitations." && $0.isHeader },
            "\(failed)")
        XCTAssertEqual(
            failed.first { $0.label == "Retry" }?.hint, "Try loading invitations again.",
            "\(failed)")
    }

    // MARK: Members' way back

    func testTheProposersOwnRowOpensThePage() {
        var opened: [String] = []
        let view = pushed(
            MembersScreen(
                members: .loaded(Later.sundayWithNina), retry: {},
                openInvitation: { opened.append($0) }))
        let nina = AccessibilityElements.of(view).first {
            $0.label == "Nina. Proposed by Ben. Proposed."
        }
        XCTAssertTrue(nina?.traits.contains(.button) ?? false, "\(String(describing: nina))")
        // Handoff 12's `removal.members.open.hint` (FQ149's other reading).
        XCTAssertEqual(nina?.hint, "Open Nina’s invitation.", "\(String(describing: nina))")
        XCTAssertTrue(AccessibilityElements.activate("Nina. Proposed by Ben. Proposed.", in: view))
        XCTAssertEqual(opened, ["cand_nina"])
    }

    func testTheProposersOwnRowOpensNothingWhereThePageDoesntOpen() {
        // A club in setup or paused: Members has no way to the page (`opensInvitations`).
        let elements = AccessibilityElements.of(
            pushed(MembersScreen(members: .loaded(Later.sundayWithNina), retry: {})))
        let nina = elements.first { $0.label == "Nina. Proposed by Ben. Proposed." }
        XCTAssertNotNil(nina, "\(elements)")
        XCTAssertFalse(nina?.traits.contains(.button) ?? true, "\(elements)")
        XCTAssertEqual(nina?.hint, "", "\(elements)")
    }

    func testAnotherMembersCandidateStillOpensNothing() {
        // Leila, proposed by Maya, whom Ben has approved: nothing to open (FQ143).
        let elements = AccessibilityElements.of(members(Later.sundayWithNina))
        let leila = elements.first { $0.label == "Leila. Proposed by Maya. Proposed." }
        XCTAssertNotNil(leila, "\(elements)")
        XCTAssertFalse(leila?.traits.contains(.button) ?? true, "\(elements)")
    }

    // MARK: Helpers

    /// `screen` pushed onto a stack, as the tab pushes it.
    private func pushed(_ screen: some View) -> some View {
        NavigationStack(path: .constant([ClubRoute.details])) {
            Color.clear
                .navigationDestination(for: ClubRoute.self) { _ in screen }
        }
    }

    private func details(canInvite: Bool) -> some View {
        pushed(
            ClubDetailsScreen(
                details: .loaded(Later.sundayDetail), retry: {}, openMembers: {},
                canInvite: canInvite))
    }

    private func page(
        _ row: InvitationRow, failure: InvitationListModel.ActionFailure? = nil,
        busy: Bool = false, revoking: Bool = false, removing: Bool = false,
        actions: MemberInvitationActions = MemberInvitationActions()
    ) -> some View {
        pushed(
            MemberInvitationScreen(
                state: Later.list(row), row: row, busy: busy, revoking: revoking,
                removing: removing, canRemove: !busy, failure: failure, actions: actions))
    }

    /// Members in an active club, where the proposer's own row opens the page.
    private func members(_ roster: Roster) -> some View {
        pushed(MembersScreen(members: .loaded(roster), retry: {}, openInvitation: { _ in }))
    }

    private func snap(
        _ view: some View, named state: String, busy: Bool = false, testName: String = #function,
        line: UInt = #line
    ) {
        ScreenSnapshot.assert(view, named: state, busy: busy, testName: testName, line: line)
    }
}

/// Sunday people active with Ben, Maya, Alex, Sam and Debby, Ben the viewer, and Ben's proposal
/// of Nina open (handoff 8's frames 14 and 16).
private enum Later {
    static let club = ClubRef(
        id: "club_sunday", name: "Sunday people", timezone: "America/New_York",
        myMembershipID: "mem_Ben")
    private static let now = Date(timeIntervalSince1970: 1_793_000_000)
    private static let expiry = Date(timeIntervalSince1970: 1_793_600_000)
    private static let names = ["Ben", "Maya", "Alex", "Sam", "Debby"]
    private static let people = names.map {
        Person(membershipID: "mem_\($0)", displayName: $0, avatarVersion: nil)
    }

    /// Club details for the five, a place free (frame 16).
    static let sundayDetail = ClubDetail(
        serverClock: ServerClock(serverNow: now, receivedAt: .now),
        club: ClubSummary(ref: club, state: .active, memberCount: 5, openDay: nil, nextDay: nil),
        rosterVersion: 5, canPropose: true, openRevisionID: nil)

    /// Club details for Kitchen table, paused, Ben its only active member (handoff 6's
    /// `G05-club-details-paused`), a place free.
    static let kitchenPaused = ClubDetail(
        serverClock: ServerClock(serverNow: now, receivedAt: .now),
        club: ClubSummary(
            ref: ClubRef(
                id: "club_kitchen", name: "Kitchen table", timezone: "America/New_York",
                myMembershipID: "mem_Ben"), state: .paused, memberCount: 1, openDay: nil,
            nextDay: nil),
        rosterVersion: 3, canPropose: true, openRevisionID: nil)

    /// The page's list: Nina's row alone, as the model makes it for Nina.
    static func list(_ row: InvitationRow) -> InvitationListModel.State {
        .loaded(
            InvitationList(
                club: club, state: .active, memberCount: 5, rows: [row], canInvite: true,
                awaitingMyApproval: false))
    }

    /// Nina's row, the link in `state`, kept or not, shared or not.
    static func nina(_ state: CandidateLinkState, kept: Bool = true, shared: Bool = false)
        -> InvitationRow
    {
        let invitation = CandidateInvitation(id: "inv_nina", state: state, expiresAt: expiry)
        let link = URL(string: "https://tadayo.app/i#" + String(repeating: "A", count: 43))
        let held = link.flatMap { url in
            kept
                ? KeptInvitationLink(
                    clubID: club.id, candidateID: "cand_nina", invitationID: invitation.id,
                    url: url, shared: shared)
                : nil
        }
        return InvitationRow(
            Candidate(id: "cand_nina", name: "Nina", proposedBy: people[0], invitation: invitation),
            kept: held)
    }

    /// Members with Ben's Nina, decided by proposing (FQ60), and Maya's Leila, both proposed in
    /// the open revision Ben has approved, one weekday each for the five.
    static let sundayWithNina: Roster = {
        let revision = RosterRevision(
            id: "rev_nina", version: 6, club: club, state: .open, proposedBy: people[0],
            members: people,
            candidates: [
                Candidate(id: "cand_nina", name: "Nina", proposedBy: people[0], invitation: nil),
                Candidate(id: "cand_leila", name: "Leila", proposedBy: people[1], invitation: nil),
            ],
            myDecision: .approved, supersededBy: nil)
        return ClubFixtures.roster(
            "club_sunday", "Sunday people",
            [
                ("Ben", [.monday]), ("Maya", [.tuesday]), ("Alex", [.wednesday]),
                ("Sam", [.thursday]), ("Debby", [.friday]),
            ], open: revision)
    }()
}
