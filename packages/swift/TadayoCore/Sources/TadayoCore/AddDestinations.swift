import Foundation

/// What + Add offers (C01; `docs/plans/ios-b2-add-picker.md` section 2): Private draft and Open my
/// drafts always, then the selected club and its members while any of them has a day to add to.
///
/// Every target is a member's `next_day` as the server sent it, "the one an Add for them targets"
/// (the contract's `Member`; spec 05), chosen by its occurrence's id (T4), and nothing else: a
/// member with none is the name and photograph alone, never choosable, with nothing that says why
/// (handoff 12's `rootTabs.Add.missingDate`; T15, T49). The rows keep the server's `position`
/// order, never sorted by date, Next up where its member is (`Add.firstDaysOrder`), as Friends has
/// them: the same `FriendsShown`.
///
/// Only Private draft and Open my drafts (`C01-drafts-only`, handoff 12's frame 17: "no blank
/// person list, disabled club panel or invitation task") with no club, a club that hasn't started
/// or is suspended (handoff 3's `addBeforeActivationPausedOrUnresolved`, handoff 6's
/// `deniedHeader.Add`), a club the tabs show lost, and a roster in which nobody has a day: the
/// first days before anyone confirms, `no_days`, and a paused club once the viewer's own announced
/// days have opened (FQ50). A paused club's own announced day is offered until it opens, because
/// the server sends it as the viewer's `next_day` until then.
public enum AddDestinations: Sendable, Equatable {
    /// Private draft and Open my drafts alone.
    case draftsOnly
    /// The roster is being read: the drafts, then Friends' loading words where the members will
    /// be (built from spec).
    case loading
    /// The roster's read failed: the drafts, then Friends' failure with its Retry (built from
    /// spec).
    case failed(FriendsModel.Failure)
    /// The drafts, the club, then its members (`C01-picker`, `C01-picker-first-days`).
    case people(FriendsShown)

    /// Whether + Add reads `club`'s roster: only an active or paused club's, as Friends does
    /// (`RootModel.friends(deviceZone:)`).
    public static func readsRoster(of club: ClubSummary?) -> Bool {
        club?.state == .active || club?.state == .paused
    }

    /// - Parameters:
    ///   - club: the selected club, or nil with none, or while the tabs show it lost or
    ///     unavailable.
    ///   - roster: its roster as + Add's own model has it, or nil while there's none for it:
    ///     never made, made for another club, or closed by a not found (T9, T14).
    public init(club: ClubSummary?, roster: FriendsModel.Roster?) {
        guard Self.readsRoster(of: club), let roster else {
            self = .draftsOnly
            return
        }
        switch roster {
        case .loading: self = .loading
        case .failed(let failure): self = .failed(failure)
        case .loaded(let shown):
            self = shown.rows.contains { $0.next != nil } ? .people(shown) : .draftsOnly
        }
    }
}
