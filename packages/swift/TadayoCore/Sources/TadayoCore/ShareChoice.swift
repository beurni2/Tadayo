import Foundation

/// What the share extension's workbench offers and what its Add targets
/// (`docs/plans/ios-b2-spike-share.md` section 0.5): the club's people with a next day, in the
/// server's order, and the one chosen. The first frame comes from the app's cache; the extension's
/// own `listMembers` answer replaces it at once, and says so when it changed what's shown, so the
/// person and the date shown are always the ones Add targets (T4, T31).
public struct ShareChoice: Sendable, Equatable {
    /// What a fresh answer changed in what's shown.
    public enum Change: Sendable, Equatable {
        /// The chosen person's next day moved: the date shown is the new one.
        case chosenDayMoved
        /// The chosen person has no next day now, or isn't in the club: nothing is chosen.
        case chosenDayGone
        /// Something else changed: a person, a name or another person's date.
        case updated
    }

    public private(set) var roster: ShareRoster
    public private(set) var chosenMemberID: String?
    /// The last fresh answer's change, until the person chooses again.
    public private(set) var change: Change?

    public init(roster: ShareRoster) {
        self.roster = roster
    }

    /// Everyone with a next day, You included, in the server's order. Nobody else can be chosen
    /// (T49).
    public var choosable: [ShareRosterMember] { roster.members.filter { $0.next != nil } }

    /// The person, their name and the exact date Add targets, or nil with nobody chosen.
    public var target: ShareTarget? {
        guard let member = roster.members.first(where: { $0.memberID == chosenMemberID }),
            let next = member.next
        else { return nil }
        return ShareTarget(
            occurrenceID: next.occurrenceID, starName: member.name, localDate: next.localDate)
    }

    /// Chooses `memberID` if they have a next day.
    public mutating func choose(_ memberID: String) {
        guard choosable.contains(where: { $0.memberID == memberID }) else { return }
        chosenMemberID = memberID
        change = nil
    }

    /// Shows `fresh`, the extension's own `listMembers` answer, in place of what was shown.
    public mutating func replace(with fresh: ShareRoster) {
        guard fresh != roster else { return }
        let sameClub = fresh.accountID == roster.accountID && fresh.clubID == roster.clubID
        let before = roster.members.first { $0.memberID == chosenMemberID }?.next
        let after = sameClub ? fresh.members.first { $0.memberID == chosenMemberID }?.next : nil
        roster = fresh
        guard let before else {
            change = .updated
            return
        }
        if after == nil {
            chosenMemberID = nil
            change = .chosenDayGone
        } else if after != before {
            change = .chosenDayMoved
        } else {
            change = .updated
        }
    }
}
