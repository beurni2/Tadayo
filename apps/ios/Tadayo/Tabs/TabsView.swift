import SwiftUI
import TadayoCore
import TadayoDesign

/// The tabs (spec 03, D04: Home, Friends and Memories; book p7): the system's tab bar (T45), with
/// handoff 0's SF Symbols `house`, `person.2` and `photo.on.rectangle`, and the selected tab in
/// `action`. Each tab asks for its symbol filled when selected and outlined otherwise, as handoff 0
/// names them and every frame draws them, so the symbol and not only its colour shows which is
/// selected (T44). iOS 26.5 draws that; iOS 27.2's tab bar fills every symbol, whether `.fill` or
/// `.none` is asked, so there the glass selection and the selected tab's tint, `action` as the
/// system draws it through the glass, show which is selected (`docs/LIMITATIONS.md`, 2026-11-13,
/// the tab symbols; `docs/design/handoff-7/ios-lane-needs.md`, item 60).
/// Builds with the Lab (LAB: Debug and Dev, which point at `dev`) add a fourth tab holding it,
/// with Log out (TECH-DESIGN section 4); the snapshots leave it out.
///
/// Each tab shows the club list's state and, while it holds clubs, the selected club's, under the
/// header with the account's initial (`TabContent`). The header's selector, and a suspended
/// club's Choose a club, open the switcher (`ClubSwitcher`) in the system's sheet. It takes
/// values, not the root model, so the snapshot tests can draw it in any state. What VoiceOver
/// says, without moving its focus, comes from what the selected tab shows as it changes
/// (`announcement(from:to:on:)`), and, once the screens pushed over it close, from what changed
/// under them (`TabAnnouncer`).
///
/// Each club tab holds its own navigation stack, its root's bar hidden, so the tab looks as it
/// did without one. The switcher's Club details closes the sheet, then pushes Club details for
/// the selected club onto the selected tab (`ClubRoute`), with the model `details` makes; Members
/// is pushed from there, once however fast it's tapped, and G03-approve from a proposed row in
/// Members, with the model Club details' makes for the revision Members listed; a decision closes
/// it back to Members, which reads again (`docs/plans/ios-b1-approve.md` section 2). Club details'
/// Invite someone pushes the name step with the model Club details' makes, the same one again
/// after Back while its proposal or link may have gone through without an answer
/// (`ClubDetailsModel.makeInvite`, T19); once its share sheet closes, the person's invitation
/// page takes its place (handoff 8's flow puts the page before
/// the sheet; the name step shares, as it does in the setup flow: a known difference in
/// INVENTORY.md), and in an active club the proposer's own proposed row in Members pushes the
/// same page (7c), the same model while it goes on (`ClubDetailsModel.invitation(for:)`). The
/// page closes once its model says it has ended or the club is no longer the caller's; Back from
/// it, and from the name step, reads again what's under it (Members, or Club details quietly,
/// whose Invite someone a proposal may have taken away). Back returns to the tab as it was. The
/// pushed screens close when the club they show stops being the selected one (another is chosen,
/// or the list is read again) and as soon as a read says the club is no longer the caller's
/// (`ClubDetailsModel.closed`), whenever the list's own read answers. The model stays after they
/// close, so a screen sliding away keeps drawing what it showed, until the next Club details
/// replaces it or the tabs go with the session.
///
/// Create a club, on a tab with no club or in the switcher (which closes first), pushes
/// G01-create onto that tab, with the model `createClub` makes; after Welcome's Create a club, the
/// tabs open on Home with G01-create pushed as they first show, with the model `arrival` gives
/// (`docs/plans/ios-b1-welcome.md` section 2). Once the club is made its setup
/// list takes G01-create's place, with the model `invitations` makes, so Back returns to the tab,
/// where Home now shows the new club; Create an invitation pushes the name step over the list,
/// which returns to it once its share sheet closes; Done for now puts the waiting screen in the
/// list's place (`docs/plans/ios-b1-create.md` section 7). These screens are the new club's, not
/// the selected club's: they stay while the list is read again and another club is selected, and
/// close when the list's model says the club is no longer the caller's, or with the tabs.
///
/// Review members, on Home before its club starts and on the waiting screen, pushes the proposed
/// roster (`G05-members-proposed`, `docs/plans/ios-b1-approve.md` section 2, 7b) with the model
/// `proposedRoster` makes, the same one for the same club in a session, so a decision on it keeps
/// its keys (T19), in place of one open on another tab. It closes when its model says the club is
/// no longer a proposal the caller can read; Back reads again what's under it (Home, or the waiting
/// screen's words) when a decision may have changed it. Its Manage invitations pushes the club's
/// setup list over it (the waiting screen's own list, over that screen), whose Done for now returns
/// to the screen under the roster, the waiting state itself, and Back to the roster, read again.
///
/// I have an invite, on a tab with no club, pushes the paste step onto that tab, with the model
/// `linkEntry` makes, in place of any paste step on another tab. Continue checks the link there,
/// then pushes the invitation it found; Back returns to the field as it was. Not now, Done and
/// Close invitation close both, back to the tab; an Accept or a check that joins the club closes
/// them once the list has been read again, so Home opens on the club. These screens stay while the
/// list is read again, and go with the tabs (`docs/plans/ios-b1-invitation.md` section 5).
///
/// An accepted invitation's row, on Home with no club or in the switcher (which closes first),
/// asks the root to open it (`openAccepted`), and the invitation the root then shows is pushed
/// onto that tab (`.accepted`), with the tab bar hidden; one whose link this phone doesn't hold
/// (`reopenLink`, FQ136) opens the paste step instead. Done, Not now and Close invitation take it
/// off the tab and close it through the root; Back closes it through the root. A join, by Accept,
/// Retry or the check of a kept link as the row opens it, takes it off the tab in that same
/// action, once the root has read the list again and let it go (`acceptedAnswered`); the root
/// letting it go any other way takes it off too (`rootInvitationChanged`;
/// `docs/plans/ios-b1-invitation.md` section 6, `docs/plans/ios-b1-accepted-join-pop.md`).
///
/// Choose your day (or days), on H01-confirm-days, pushes the day picker (G04) onto Home, once
/// however fast it's tapped, with the model `dayPicker` gives (the last one while it knows more
/// than Home or has something to settle, otherwise a new one on the proposal Home last read;
/// `docs/plans/ios-b2-choose-days.md` section 1). Once it's off every tab, by Back, Not now, Done,
/// the model closing or a screen put in its place, Home reads again, keeping what shows until it
/// answers (`refreshHome`); so does each answer that lands once the picker has left, since Home
/// keeps the proposal it read.
///
/// Club details' Schedule pushes the club's week over it, once however fast it's tapped, with the
/// model `clubWeek` makes for the club as the details last read it. Its Choose your day, and the
/// viewer's own confirmed row, push the day picker over it with the model `weekPicker` gives (the
/// club's last one while it knows more than the week or has something to settle, otherwise a new
/// one on the week's proposal). Leaving the picker returns to the week, which reads again as it
/// shows (`ClubWeekDestination`), and Home reads again too, as whenever the picker leaves; an
/// answer that lands once the picker has left has the week read again as well. A week whose club
/// answered not found closes with the club's other screens
/// (`docs/plans/ios-b2-club-week.md` section 1).
struct TabsView: View {
    enum Selection: Hashable {
        case home, friends, memories, lab

        init(_ tab: ClubTab) {
            switch tab {
            case .home: self = .home
            case .friends: self = .friends
            case .memories: self = .memories
            }
        }

        var tab: ClubTab? {
            switch self {
            case .home: .home
            case .friends: .friends
            case .memories: .memories
            case .lab: nil
            }
        }
    }

    /// What the tabs are drawn from: the club list, and while it holds clubs the selected club
    /// and its Home.
    struct Values: Equatable {
        var clubs: RootModel.Clubs
        var selected: ClubSummary?
        var home: RootModel.Home
        var accepted: [AcceptedInvitation] = []

        func shown(on tab: ClubTab, friends: FriendsModel.Roster? = nil) -> TabShown {
            TabShown(clubs, selected: selected, home: home, on: tab, friends: friends)
        }
    }

    let state: Values
    let name: String
    let showsLab: Bool
    let retry: @MainActor () async -> Void
    let retryHome: @MainActor () async -> Void
    let select: @MainActor (String) async -> Void
    let logOut: @MainActor () async -> Void
    let details: @MainActor () -> ClubDetailsModel?
    let createClub: @MainActor () -> CreateClubModel?
    /// `G01-create` to open on Home as the tabs first show, after Welcome's Create a club, or nil
    /// (`RootModel.arrivalCreate()`).
    let arrival: @MainActor () -> CreateClubModel?
    let invitations: @MainActor (ClubRef) -> InvitationListModel?
    let proposedRoster: @MainActor (ClubRef) -> ProposedRosterModel?
    let linkEntry: @MainActor () -> InvitationLinkEntryModel?
    /// The invitation the root shows, from an accepted invitation's row, and how to open and close
    /// one.
    let invitation: InvitationModel?
    let openAccepted: @MainActor (MyInvitation) async -> InvitationModel?
    let closeInvitation: @MainActor () -> Void
    /// The day picker on the proposal H01-confirm-days shows, or nil
    /// (`RootModel.dayPicker()`), and Home's quiet read again (`RootModel.refreshHome()`).
    let dayPicker: @MainActor () -> DayPickerModel?
    let refreshHome: @MainActor () async -> Void
    /// The club's week for the selected club, as Club details last read it, or nil
    /// (`RootModel.clubWeek(_:)`), and the day picker on its proposal
    /// (`RootModel.dayPicker(from:)`).
    let clubWeek: @MainActor (ClubSummary?) -> ClubWeekModel?
    let weekPicker: @MainActor (ClubWeekModel) -> DayPickerModel?
    /// Friends' roster for the selected club, or nil (`RootModel.friends(deviceZone:)`).
    let friends: @MainActor () -> FriendsModel?
    /// + Add's own roster for the selected club, or nil (`RootModel.addRoster(deviceZone:)`).
    let pickerRoster: @MainActor () -> FriendsModel?
    @State private var selection: Selection
    @State private var switching = false
    /// Each club tab's pushed screens.
    @State private var paths: [ClubTab: [ClubRoute]] = [:]
    /// The selected club's Club details and members list: the last opened.
    @State private var shownDetails: ClubDetailsModel?
    /// The approval last opened from Members, which stays drawn while it slides away, and the
    /// Club details model that made it (held, so it is never mistaken for a later one).
    @State private var approving: RosterApprovalModel?
    @State private var approvingFrom: ClubDetailsModel?
    /// Club details' Invite someone: the name step's latest model, and the person's invitation
    /// page last opened, which stays drawn while it slides away.
    @State private var memberNaming: InviteNameModel?
    @State private var memberInvitation: InvitationListModel?
    /// The switcher's Club details was chosen: pushed once the sheet has closed.
    @State private var detailsChosen = false
    /// The switcher's Create a club was chosen: pushed once the sheet has closed.
    @State private var createChosen = false
    /// Naming the club being made, its setup list, and the name step's latest model.
    @State private var creating: CreateClubModel?
    @State private var inviting: InvitationListModel?
    @State private var naming: InviteNameModel?
    /// The waiting screen asks for the creator's review (`G01-pending-approve`).
    @State private var pendingReview = false
    /// The proposed roster last opened by Review members, which stays drawn while it slides away.
    @State private var proposing: ProposedRosterModel?
    /// I have an invite's paste step, and the invitation it last pushed, which stays drawn while
    /// it slides away.
    @State private var entering: InvitationLinkEntryModel?
    @State private var shownInvitation: InvitationModel?
    /// The tab whose accepted invitation's row was chosen, until the root shows the invitation;
    /// the switcher's row, until the sheet has closed; and the root's invitation last pushed,
    /// which stays drawn while it slides away.
    @State private var acceptedOn: ClubTab?
    @State private var acceptedChosen: MyInvitation?
    @State private var shownAccepted: InvitationModel?
    /// The day picker last opened, which stays drawn while it slides away.
    @State private var picking: DayPickerModel?
    /// The club's week last opened from Club details or Friends, which stays drawn while it
    /// slides away.
    @State private var shownWeek: ClubWeekModel?
    /// Friends' roster for the selected club while it's active or paused, made when Friends is
    /// chosen (`showRoster`): made again for another club, or once the club's state changes or
    /// the roster has closed.
    @State private var roster: FriendsModel?
    /// + Add's picker shows (`AddPicker`), with its own read of the selected club's roster, made
    /// as it opens and again for another club or state while it shows (`makeAddRoster`), and the
    /// club switcher its club panel opens over it.
    @State private var adding = false
    @State private var addRoster: FriendsModel?
    @State private var addSwitching = false
    /// The club the picker offers: the selected one as it opened, or the one chosen in its own
    /// switcher (`AddDestinations.club(_:chosen:)`).
    @State private var addChosen: String?
    /// What VoiceOver has been told of the selected tab, across the screens pushed over it.
    @State private var announcer = TabAnnouncer()

    init(
        clubs: RootModel.Clubs, selected: ClubSummary? = nil, home: RootModel.Home = .loading,
        accepted: [AcceptedInvitation] = [], name: String, selection: Selection = .home,
        showsLab: Bool = true,
        retry: @escaping @MainActor () async -> Void,
        retryHome: @escaping @MainActor () async -> Void = {},
        select: @escaping @MainActor (String) async -> Void = { _ in },
        details: @escaping @MainActor () -> ClubDetailsModel? = { nil },
        createClub: @escaping @MainActor () -> CreateClubModel? = { nil },
        arrival: @escaping @MainActor () -> CreateClubModel? = { nil },
        invitations: @escaping @MainActor (ClubRef) -> InvitationListModel? = { _ in nil },
        proposedRoster: @escaping @MainActor (ClubRef) -> ProposedRosterModel? = { _ in nil },
        linkEntry: @escaping @MainActor () -> InvitationLinkEntryModel? = { nil },
        invitation: InvitationModel? = nil,
        openAccepted: @escaping @MainActor (MyInvitation) async -> InvitationModel? = { _ in nil },
        closeInvitation: @escaping @MainActor () -> Void = {},
        dayPicker: @escaping @MainActor () -> DayPickerModel? = { nil },
        refreshHome: @escaping @MainActor () async -> Void = {},
        clubWeek: @escaping @MainActor (ClubSummary?) -> ClubWeekModel? = { _ in nil },
        weekPicker: @escaping @MainActor (ClubWeekModel) -> DayPickerModel? = { _ in nil },
        friends: @escaping @MainActor () -> FriendsModel? = { nil },
        pickerRoster: @escaping @MainActor () -> FriendsModel? = { nil },
        logOut: @escaping @MainActor () async -> Void
    ) {
        self.state = Values(
            clubs: clubs, selected: selected, home: home, accepted: accepted)
        self.name = name
        self.showsLab = showsLab
        self.retry = retry
        self.retryHome = retryHome
        self.select = select
        self.details = details
        self.createClub = createClub
        self.arrival = arrival
        self.invitations = invitations
        self.proposedRoster = proposedRoster
        self.linkEntry = linkEntry
        self.invitation = invitation
        self.openAccepted = openAccepted
        self.closeInvitation = closeInvitation
        self.dayPicker = dayPicker
        self.refreshHome = refreshHome
        self.clubWeek = clubWeek
        self.weekPicker = weekPicker
        self.friends = friends
        self.pickerRoster = pickerRoster
        self.logOut = logOut
        _selection = State(initialValue: selection)
    }

    var body: some View {
        watched
            // The picker off every tab, however it went (Back, Not now, Done, the model closing,
            // or a screen put in its place): Home reads again.
            .onChange(of: showsDayPicker) { _, shows in dayPickerShownChanged(shows) }
            .onChange(of: proposing?.asksDecision) { _, _ in proposedRosterAnsweredAfterBack() }
            // `initial`: a held link the root presented before the tabs first drew is pushed too.
            .onChange(of: invitation.map(ObjectIdentifier.init), initial: true) { _, _ in
                rootInvitationChanged()
            }
            .sheet(isPresented: $switching, onDismiss: openChosen) {
                if case .listed(let list) = state.clubs {
                    ClubSwitcher(
                        clubs: list.clubs, selectedID: state.selected?.id,
                        invitations: state.accepted,
                        select: { club in Task { await select(club) } },
                        openAccepted: { acceptedChosen = $0 },
                        openDetails: { detailsChosen = true },
                        createClub: { createChosen = true }
                    )
                    .fittedSheet()
                }
            }
            .sheet(isPresented: $adding, onDismiss: addClosed) {
                AddPicker(
                    destinations: addDestinations, club: addClub?.name,
                    retry: { await addRoster?.load() }, chooseClub: { addSwitching = true },
                    cancel: { adding = false }
                )
                .sheet(isPresented: $addSwitching, onDismiss: addSwitcherClosed) {
                    if case .listed(let list) = state.clubs {
                        ClubSwitcher(
                            clubs: list.clubs, selectedID: state.selected?.id,
                            invitations: state.accepted,
                            select: { club in
                                addChosen = club
                                Task { await select(club) }
                            },
                            openAccepted: { acceptedChosen = $0 },
                            openDetails: { detailsChosen = true },
                            createClub: { createChosen = true }
                        )
                        .fittedSheet()
                    }
                }
            }
    }

    /// The tabs, with what they watch of the screens pushed over them. A part of `body` of its
    /// own, so the compiler checks each half in reasonable time.
    private var watched: some View {
        tabs
            // Welcome's Create a club: G01-create on Home, once, as the tabs first show.
            .onAppear {
                guard let model = arrival() else { return }
                selection = .home
                startCreating(with: model, on: .home)
            }
            .onChange(of: approving?.changes ?? 0) { _, _ in
                // A decision that answered after Back: Members, showing again, reads again.
                if !paths.values.contains(where: { $0.contains(.approval) }) {
                    approvalClosed()
                }
            }
            .onChange(of: inviting?.closed ?? false) { _, closed in
                if closed { closeCreateScreens() }
            }
            .onChange(of: memberInvitationOver) { _, over in
                if over { closeMemberInvitation() }
            }
            // The page's removal answered: the ended line, once, here, since the page has come
            // off by then (handoff 12's `endedAcknowledgement`).
            .onChange(of: memberInvitation?.notice) { _, notice in
                guard case .removed(let name, _)? = notice?.kind else { return }
                Announcement.post(InvitationsScreen.words("remove.success", name), politely: true)
            }
            .onChange(of: proposing?.closed ?? false) { _, closed in
                if closed { closeProposedRoster() }
            }
            // A decision on the proposed roster that answered after Back, and the roster read
            // again after it: what was under the roster reads again (handoff 10's
            // `decisionBusy.Back`: "refresh parent when its authoritative outcome arrives").
            .onChange(of: proposing?.changes ?? 0) { _, _ in proposedRosterAnsweredAfterBack() }
            .onChange(of: picking?.changes ?? 0) { _, _ in dayPickerAnsweredAfterLeaving() }
    }

    /// The three tabs (and the Lab's), with what VoiceOver is told of the selected one, and the
    /// pushed screens that close with the list or the selected club. A part of `body` of its own,
    /// so the compiler checks each half in reasonable time.
    private var tabs: some View {
        TabView(selection: $selection) {
            tab(.home, label: "tabs.home", symbol: "house")
            tab(.friends, label: "tabs.friends", symbol: "person.2")
            tab(.memories, label: "tabs.memories", symbol: "photo.on.rectangle")
            #if LAB
                if showsLab {
                    LabView(logOut: logOut)
                        .tabItem {
                            Label("Lab", systemImage: "wrench.and.screwdriver")
                                .environment(
                                    \.symbolVariants, selection == .lab ? .fill : .none)
                        }
                        .tag(Selection.lab)
                }
            #endif
        }
        .tint(Palette.action)
        .onChange(of: seen, initial: true) { old, new in
            guard let said = announcer.saw(new, after: old == new ? nil : old) else { return }
            Announcement.post(said.words, politely: said.politely)
        }
        .onChange(of: state.clubs) { _, now in
            // A list loaded again has no clubs to choose from until it answers, and nothing
            // pushed for a club stays while it's read.
            if case .listed = now {
            } else {
                switching = false
                addSwitching = false
                closeClubScreens()
            }
        }
        .onChange(of: state.selected?.id) { _, _ in
            closeClubScreens()
        }
        // The picker, while it shows, offers the members of the club it now offers: another
        // club, the club started, paused or resumed, or the tabs showing it lost or back, from a
        // task after the update, as Friends' roster is made.
        .onChange(of: addKey) { _, _ in
            guard adding else { return }
            Task { makeAddRoster() }
        }
        // Another club, or the club started, paused or resumed, while Friends shows: its roster,
        // made again, after this update. The list's answer that changes the key can be the one
        // that turns a tab's root, as a join does, and a state written in that update kept the
        // join's pop from showing: "Opening…" stayed up (`docs/LIMITATIONS.md`, 2026-12-01).
        .onChange(of: rosterKey) { _, _ in
            guard selection == .friends else { return }
            Task { showRoster() }
        }
        // Friends chosen, or the tabs first drawn on it: its roster at once, in this update, which
        // a tap on the tab bar makes and which turns no stack's root.
        .onChange(of: selection, initial: true) { _, now in
            if now == .friends { showRoster() }
        }
        // Back on Friends from a screen over it: a roster it already has, if still current, is
        // read again quietly, from a task; a join on Friends empties this path too, and makes its
        // roster through the key's change.
        .onChange(of: paths[.friends]?.isEmpty ?? true) { _, empty in
            guard empty, selection == .friends else { return }
            Task {
                guard let roster, rosterIsCurrent(roster) else { return }
                await roster.refresh()
            }
        }
        // When the selected club's Home comes back while Friends shows (after the day picker,
        // say), Friends' roster, once loaded, is read again quietly too. On another tab,
        // choosing Friends reads it.
        .onChange(of: state.home) { _, now in
            guard now != .loading, selection == .friends, let roster, rosterIsCurrent(roster),
                case .loaded = roster.roster
            else { return }
            Task { await roster.refresh() }
        }
        // The picker, while it offers members: its roster read again quietly when the club's
        // Home comes back, as Friends' is above, so Home's own read at the club's next opening,
        // timed by the server's clock (`RootModel.scheduleHomeRead`), takes a day that has just
        // opened off it (handoff 12: "An eligible open occurrence alone does not make a top-level
        // destination: it is already frozen").
        .onChange(of: state.home) { _, now in
            guard now != .loading, adding, let addRoster, case .people = addDestinations
            else { return }
            Task { await addRoster.refresh() }
        }
        .onChange(of: shownDetails?.closed ?? false) { _, closed in
            if closed { closeClubScreens() }
        }
        .onChange(of: shownWeek?.closed ?? false) { _, closed in
            if closed { closeClubScreens() }
        }
    }

    /// What the selected tab shows, and whether a screen is pushed over it or the picker shows.
    private var seen: TabAnnouncer.Seen {
        let tab = selection.tab
        return TabAnnouncer.Seen(
            tab: tab, shown: state.shown(on: tab ?? .home, friends: rosterShown),
            covered: TabAnnouncer.Seen.covered(tab, paths: paths, adding: adding))
    }

    /// What Friends draws from: the roster of the selected club, while its model is that club's
    /// and hasn't closed.
    private var rosterShown: FriendsModel.Roster? {
        guard let roster, rosterIsCurrent(roster) else { return nil }
        return roster.roster
    }

    /// Whether `roster` is the selected club's, for its state, and hasn't closed.
    private func rosterIsCurrent(_ roster: FriendsModel) -> Bool {
        !roster.closed && roster.club.id == state.selected?.id
            && roster.club.state == state.selected?.state
    }

    /// Friends chosen, or its club changed under it: its roster, made for the selected club unless
    /// it has a current one, is read, quietly once it has one. Only for Friends, so no roster is
    /// made while Home shows a join; and, for a change of the club, from a task after the update,
    /// which can be a join's on Friends.
    private func showRoster() {
        guard rosterKey != nil else { return }
        if !(roster.map { rosterIsCurrent($0) } ?? false) { roster = friends() }
        guard let roster, rosterIsCurrent(roster) else { return }
        Task { await roster.refresh() }
    }

    /// + Add: the picker, with a new read of the selected club's roster when it has members to
    /// offer (`docs/plans/ios-b2-add-picker.md` section 3). A tap, so no stack's root turns in
    /// this update.
    private func openAdd() {
        addChosen = state.selected?.id
        makeAddRoster()
        adding = true
    }

    /// The picker's roster for the club it offers members of, read at once; none for a club with
    /// no roster to read (`AddDestinations.readsRoster`).
    private func makeAddRoster() {
        guard AddDestinations.readsRoster(of: addClub), let model = pickerRoster() else {
            addRoster = nil
            return
        }
        addRoster = model
        Task { await model.load() }
    }

    /// The club the picker offers members of: the selected one while it is the one the picker
    /// opened on or the person chose in its switcher (`addChosen`; never one the list falls back
    /// to while it shows), unless every tab shows it lost or unavailable (`TabShown`); otherwise
    /// + Add offers only the drafts (handoff 6's `deniedHeader.Add`).
    private var addClub: ClubSummary? {
        guard case .listed = state.clubs, let selected = state.selected,
            selected.state != .suspended, state.home != .unavailable
        else { return nil }
        if case .lost = state.home { return nil }
        return AddDestinations.club(selected, chosen: addChosen)
    }

    /// The club the picker offers and its state: what its roster is for.
    private var addKey: String? {
        addClub.map { "\($0.id) \($0.state.rawValue)" }
    }

    /// What the picker offers: its roster while it's the offered club's, for its state, and
    /// hasn't closed (`AddDestinations.init(club:model:)`).
    private var addDestinations: AddDestinations {
        AddDestinations(club: addClub, model: addRoster)
    }

    /// The picker's switcher closed: after Club details, Create a club or an accepted invitation,
    /// the picker closes too, and what was chosen opens on the selected tab once it has
    /// (`openChosen`), as from the header's switcher.
    private func addSwitcherClosed() {
        if detailsChosen || createChosen || acceptedChosen != nil { adding = false }
    }

    /// The picker closed, by Cancel, a swipe or a choice in its switcher: its roster goes.
    private func addClosed() {
        addRoster = nil
        addChosen = nil
        openChosen()
    }

    /// The selected club and its state, while the list holds it: what Friends' roster is for.
    private var rosterKey: String? {
        guard case .listed = state.clubs, let selected = state.selected else { return nil }
        return "\(selected.id) \(selected.state.rawValue)"
    }

    /// Friends' See schedule: the club's week on Friends, once however fast it's tapped.
    private func openFriendsSchedule(on tab: ClubTab) {
        guard paths[tab]?.isEmpty ?? true, let model = clubWeek(nil) else { return }
        shownWeek = model
        paths[tab] = [.schedule]
    }

    /// A Friends row, or Home's See captions: the upcoming day for that occurrence, once however
    /// fast it's tapped.
    private func openUpcoming(_ day: UpcomingDay, on tab: ClubTab) {
        guard paths[tab]?.isEmpty ?? true else { return }
        paths[tab] = [.upcoming(day)]
    }

    /// Club details for the selected club, or G01-create, on the selected tab, once the switcher
    /// has closed.
    private func openChosen() {
        defer { (detailsChosen, createChosen, acceptedChosen) = (false, false, nil) }
        guard let tab = selection.tab else { return }
        if let acceptedChosen {
            open(acceptedChosen, on: tab)
        } else if createChosen {
            startCreating(on: tab)
        } else if detailsChosen, let model = details() {
            shownDetails = model
            paths[tab] = [.details]
        }
    }

    /// Club details for the selected club, pushed on `tab`: from a paused club's Home.
    private func openDetails(on tab: ClubTab) {
        guard let model = details() else { return }
        shownDetails = model
        paths[tab] = [.details]
    }

    /// The selected club's pushed screens close; the club being made and I have an invite keep
    /// their own.
    private func closeClubScreens() {
        paths = paths.filter { _, route in
            guard let first = route.first else { return false }
            return first.isCreateFlow || first.isInvitationFlow
        }
        detailsChosen = false
    }

    /// The club being made's screens close, and a setup list Manage invitations pushed over a
    /// proposed roster with them, back to the roster, read again as Back would read it.
    private func closeCreateScreens() {
        paths = paths.filter { !($0.value.first?.isCreateFlow ?? false) }
        for tab in Array(paths.keys) {
            guard let at = paths[tab]?.firstIndex(of: .invitations) else { continue }
            paths[tab]?.removeSubrange(at...)
            Task { await proposing?.load() }
        }
    }

    /// I have an invite: the paste step on `tab`, in place of any on another tab, whose
    /// invitation is done with.
    private func openLinkEntry(on tab: ClubTab) {
        guard let model = linkEntry() else { return }
        closeInvitationScreens()
        entering = model
        paths[tab] = [.linkEntry]
    }

    /// Continue: the link checked on the paste step, then the invitation it found pushed over it,
    /// or, for a club the account is already in, the paste step closed once the list has been
    /// read again.
    private func proceed(on tab: ClubTab) async {
        // Only from the paste step on top: a Continue that lands once the invitation it found
        // is pushed (while it slides in) checks nothing and closes nothing.
        guard let model = entering, paths[tab]?.last == .linkEntry else { return }
        await model.proceed()
        guard entering === model, paths[tab]?.last == .linkEntry else {
            // The paste step was left while its link was checked: what it found is let go.
            model.left()
            return
        }
        if model.opened != nil {
            closeInvitationScreens()
        } else if let invitation = model.invitation {
            shownInvitation = invitation
            paths[tab, default: []].append(.invitation)
        }
    }

    /// After Accept or Retry has answered: a club joined (`opening`) closes the invitation and
    /// the paste step, the list having been read again. An invitation left with Back while its
    /// Accept was on its way opens nothing; when the server joined all the same, the root reads
    /// the list again (`RootModel`'s `joinedWhileClosed`), so Home shows the club.
    private func answered(_ model: InvitationModel) {
        guard entering?.invitation === model, case .opening = model.state else { return }
        closeInvitationScreens()
    }

    /// I have an invite's screens close, and the paste step and the invitation shown are done
    /// with.
    private func closeInvitationScreens() {
        entering?.left()
        if paths.values.contains(where: { $0.contains(.accepted) }) { closeInvitation() }
        paths = paths.filter { !($0.value.first?.isInvitationFlow ?? false) }
    }

    /// An accepted invitation's row on `tab`: the root opens it, and `rootInvitationChanged`
    /// pushes what it shows. Any I have an invite screens close first. A kept link whose check
    /// answers that the account has joined (an Accept with no answer that the server made) takes
    /// the screen off as an Accept that joins does (`acceptedAnswered`).
    private func open(_ accepted: MyInvitation, on tab: ClubTab) {
        closeInvitationScreens()
        acceptedOn = tab
        Task {
            if let model = await openAccepted(accepted) { acceptedAnswered(model) }
        }
    }

    /// The root's invitation came or went. One a row asked for is pushed onto the row's tab, or,
    /// with no link held for a changed roster, gives way to the paste step (FQ136). One no row
    /// asked for, a link held through sign-in that the root presents once the list has answered
    /// (`RootModel.show`; Welcome's I have an invite), is pushed onto the selected tab as an
    /// accepted invitation's is, in place of any shown, unless it shows already
    /// (`docs/plans/ios-b1-welcome.md` section 2). Gone, it's taken off every tab; a row chosen
    /// meanwhile still waits for its own.
    private func rootInvitationChanged() {
        guard let model = invitation else {
            removeAccepted()
            return
        }
        guard let tab = acceptedOn else {
            guard shownAccepted !== model else { return }
            let tab = selection.tab ?? .home
            removeAccepted()
            selection = Selection(tab)
            shownAccepted = model
            paths[tab] = [.accepted]
            return
        }
        acceptedOn = nil
        if case .reopenLink = model.state {
            closeInvitation()
            openLinkEntry(on: tab)
            return
        }
        shownAccepted = model
        paths[tab] = [.accepted]
    }

    /// After Accept, Retry or the row's check of a kept link has answered on an accepted
    /// invitation: a club joined (`opening`) takes the invitation off its tab here, after the
    /// root's `joined` has read the list again and let the invitation go, in the same main-actor
    /// job and so before SwiftUI's next update. Left to `rootInvitationChanged` alone, the pop
    /// came from an `onChange` in the update where Home's root turned to the club's Home, and
    /// about 1 time in 20 the stack kept "Opening…" up for good
    /// (`docs/plans/ios-b1-accepted-join-pop.md`). An answer that comes after its screen was left
    /// with Back, or once another accepted invitation's screen has taken its place, takes nothing
    /// off.
    private func acceptedAnswered(_ model: InvitationModel) {
        guard shownAccepted === model, case .opening = model.state else { return }
        removeAccepted()
    }

    /// Not now, Done and Close invitation on an accepted invitation: it comes off its tab here,
    /// and the root closes it.
    private func leaveAccepted() {
        removeAccepted()
        closeInvitation()
    }

    /// An accepted invitation's screen comes off every tab that shows it.
    private func removeAccepted() {
        for tab in Array(paths.keys) where paths[tab]?.contains(.accepted) == true {
            paths[tab]?.removeAll { $0 == .accepted }
        }
    }

    /// Once no tab shows I have an invite's screens and theirs have slid away, what they held
    /// goes from memory too: the text typed, which may be a link, and the invitation found.
    private func forgetInvitationScreensIfGone() {
        guard !paths.values.contains(where: { $0.first?.isInvitationFlow ?? false }) else {
            return
        }
        entering?.left()
        entering = nil
        shownInvitation = nil
        shownAccepted = nil
    }

    /// Create a club: G01-create on `tab`, in place of any club being made on another tab.
    private func startCreating(on tab: ClubTab) {
        guard let model = createClub() else { return }
        startCreating(with: model, on: tab)
    }

    private func startCreating(with model: CreateClubModel, on tab: ClubTab) {
        closeCreateScreens()
        (creating, inviting, naming) = (model, nil, nil)
        paths[tab] = [.create]
    }

    /// The club is made: its setup list in G01-create's place.
    private func showInvitations(for club: ClubRef, on tab: ClubTab) {
        guard paths[tab] == [.create], let model = invitations(club) else { return }
        inviting = model
        paths[tab] = [.invitations]
    }

    /// A proposed row's G03-approve over Members, once however fast it's tapped, for the revision
    /// the list showed, with a model the selected club's makes, so it answers only in this session
    /// and while the club stays selected. The same roster opened again is the approval as it
    /// stands (`RosterApprovalModel.reopens`): its keys, its failure's line, and a decision still
    /// out, so the retry is the same action (T19) and no second decision goes out beside it.
    private func openApproval(_ revision: RosterRevision, on tab: ClubTab) {
        guard paths[tab]?.last == .members, let shownDetails else { return }
        if approvingFrom !== shownDetails || approving?.reopens(revision) != true {
            approving = shownDetails.approval(of: revision)
            approvingFrom = shownDetails
        }
        paths[tab, default: []].append(.approval)
    }

    /// A decision, or the full club's See members: back to Members, which reads again.
    private func closeApproval(on tab: ClubTab) {
        guard paths[tab]?.last == .approval else { return }
        paths[tab]?.removeLast()
        approvalClosed()
    }

    /// The approval closed: Members reads again, once for each change the approval has learned
    /// of or may have caused (`RosterApprovalModel.takeMembersRead`): a decision, an outcome, a
    /// newer roster, or an action with no answer, so Members never shows a decided or ended
    /// proposal as still open to decide. A decision still out at Back reads it once it answers.
    /// Back after a refusal, or with nothing done, reads nothing.
    private func approvalClosed() {
        guard let approving, let shownDetails, approvingFrom === shownDetails,
            approving.takeMembersRead()
        else { return }
        Task { await shownDetails.loadMembers() }
    }

    /// The person's invitation page has ended, or its club is no longer the caller's.
    private var memberInvitationOver: Bool {
        guard let memberInvitation else { return false }
        return memberInvitation.ended || memberInvitation.closed
    }

    /// Club details' Invite someone: the name step over it, once however fast it's tapped, with
    /// the model Club details' makes, so it answers only in this session and while the club stays
    /// selected: the one left by Back while unfinished, so its retry sends the same keys (T19).
    private func openInviteSomeone(on tab: ClubTab) {
        guard paths[tab]?.last == .details, let model = shownDetails?.makeInvite() else { return }
        memberNaming = model
        paths[tab, default: []].append(.inviteSomeone)
    }

    /// `model`'s share sheet closed: the person's invitation page in the name step's place. Only
    /// for the name step on screen: one left by Back, whose link came after another name step
    /// was opened, changes nothing (its person's page is in Members).
    private func inviteSomeoneFinished(_ model: InviteNameModel, on tab: ClubTab) {
        guard memberNaming === model, paths[tab]?.last == .inviteSomeone else { return }
        paths[tab]?.removeLast()
        guard let id = model.candidate?.id, openMemberInvitationModel(for: id) else {
            memberInvitationLeft(to: paths[tab]?.last)
            return
        }
        paths[tab, default: []].append(.memberInvitation)
    }

    /// The proposer's own proposed row in Members: the person's invitation page over it, once
    /// however fast it's tapped.
    private func openMemberInvitation(_ candidateID: String, on tab: ClubTab) {
        guard paths[tab]?.last == .members, openMemberInvitationModel(for: candidateID) else {
            return
        }
        paths[tab, default: []].append(.memberInvitation)
    }

    /// The person's invitation page's model, from Club details': the one opened last for them,
    /// while it goes on, so an action's key survives Back and opening it again (T19), or a new
    /// one. False when Club details can't make one.
    private func openMemberInvitationModel(for candidateID: String) -> Bool {
        guard let model = shownDetails?.invitation(for: candidateID) else { return false }
        memberInvitation = model
        return true
    }

    /// The page has ended, or its club is no longer the caller's: it comes off, and what's under
    /// it reads again. A page that a removal's answer ended has said so (its `notice`, removed
    /// or updated), and Club details reads Members and the details again itself after every
    /// such answer (`ClubDetailsModel.pageAnswered`), so nothing more is read here.
    private func closeMemberInvitation() {
        let settled = memberInvitation?.notice != nil
        for tab in Array(paths.keys) where paths[tab]?.last == .memberInvitation {
            paths[tab]?.removeLast()
            if !settled { memberInvitationLeft(to: paths[tab]?.last) }
        }
    }

    /// Back from Invite someone's screens to `under`: Members reads again, for a person who
    /// joined or a link that changed; Club details reads again quietly, since a proposal may have
    /// taken the club's last place.
    private func memberInvitationLeft(to under: ClubRoute?) {
        guard let shownDetails else { return }
        switch under {
        case .members: Task { await shownDetails.loadMembers() }
        case .details: Task { await shownDetails.refreshDetails() }
        default: break
        }
    }

    /// Create an invitation: the name step over the list, once however fast it's tapped.
    private func openNameStep(on tab: ClubTab) {
        guard paths[tab]?.last == .invitations, let model = inviting?.makeInvite() else { return }
        naming = model
        paths[tab, default: []].append(.inviteName)
    }

    /// The name step's share sheet closed: back to the list.
    private func closeNameStep(on tab: ClubTab) {
        guard paths[tab]?.last == .inviteName else { return }
        paths[tab]?.removeLast()
    }

    /// Done for now: the waiting screen in the list's place. From a list Manage invitations
    /// opened over Home's proposed roster, Home is that waiting screen: the tab's own, read again
    /// if the list says otherwise of the creator's review.
    private func showPending(review: Bool, on tab: ClubTab) {
        guard paths[tab]?.last == .invitations else { return }
        if paths[tab]?.first == .proposedRoster {
            paths[tab] = []
            if review != homeAsksReview { Task { await retryHome() } }
            return
        }
        pendingReview = review
        paths[tab] = [.pending]
    }

    /// Whether Home asks for the creator's review now.
    private var homeAsksReview: Bool { state.home == .awaiting(review: true) }

    /// Review members, on Home before its club starts or on the waiting screen: the proposed
    /// roster of `club` over it, once however fast it's tapped, in place of one open on another
    /// tab, which closes as Back would close it, so no tab shows another tab's club.
    private func openProposedRoster(_ club: ClubRef?, on tab: ClubTab) {
        let stack = paths[tab] ?? []
        guard let club, stack.isEmpty || stack == [.pending], let model = proposedRoster(club)
        else { return }
        for other in Array(paths.keys) where other != tab {
            guard let at = paths[other]?.firstIndex(of: .proposedRoster) else { continue }
            proposedRosterLeft(from: paths[other]?.first)
            paths[other]?.removeSubrange(at...)
        }
        proposing = model
        paths[tab, default: []].append(.proposedRoster)
    }

    /// The proposed roster's Manage invitations: the club's setup list over it, the waiting
    /// screen's own when it was opened from there, or one made for it, in place of any other
    /// club being made.
    private func openManage(on tab: ClubTab) {
        guard paths[tab]?.last == .proposedRoster, let club = proposing?.club else { return }
        let waitingScreens = paths[tab]?.first == .pending && inviting?.club.id == club.id
        if !waitingScreens {
            guard let model = invitations(club) else { return }
            closeCreateScreens()
            (inviting, naming) = (model, nil)
        }
        paths[tab, default: []].append(.invitations)
    }

    /// The proposed roster's club is no longer a proposal the caller can read: it comes off
    /// every tab, with what was pushed over it, and the waiting screen under it, which has nothing
    /// left to wait for, so the tab shows its own screen, read again with the club list.
    private func closeProposedRoster() {
        for tab in Array(paths.keys) where paths[tab]?.contains(.proposedRoster) == true {
            paths[tab] = []
        }
    }

    /// Back from the proposed roster on `tab`, whose stack started with `first`: what's under it
    /// reads again when a decision may have changed it, or when the roster's last answer says
    /// otherwise of the creator's review.
    private func proposedRosterLeft(from first: ClubRoute?) {
        guard let proposing else { return }
        let changed = proposing.takeUnderRead()
        if first == .pending {
            if let asks = proposing.asksDecision { pendingReview = asks }
        } else if changed || proposing.asksDecision.map({ $0 != homeAsksReview }) == true {
            Task { await retryHome() }
        }
    }

    /// The proposed roster's model changed with no tab showing the roster: a decision that
    /// answered after Back, or the read after it. What was under it reads again, as on Back.
    private func proposedRosterAnsweredAfterBack() {
        guard proposing != nil,
            !paths.values.contains(where: { $0.contains(.proposedRoster) })
        else { return }
        let onPending = paths.values.contains { $0.last == .pending }
        proposedRosterLeft(from: onPending ? .pending : nil)
    }

    /// Choose your day: the day picker over Home, once however fast it's tapped, with the model
    /// the root gives: the last one while it has something to settle or a later answer, otherwise
    /// a new one on the proposal Home last read.
    private func openDayPicker(on tab: ClubTab) {
        guard (paths[tab] ?? []).isEmpty, let model = dayPicker() else { return }
        takePickerOffOtherTabs(than: tab)
        picking = model
        paths[tab] = [.dayPicker]
    }

    /// Before the picker is pushed on `tab`, it comes off any other tab's stack (Home's, or the
    /// club's week's on another tab), with what was pushed over it, so two tabs never show it at
    /// once: the one that opens it shows the model the root gives now.
    private func takePickerOffOtherTabs(than tab: ClubTab) {
        for (other, route) in paths where other != tab {
            if let index = route.firstIndex(of: .dayPicker) {
                paths[other] = Array(route[..<index])
            }
        }
    }

    /// Whether the day picker is on any tab's stack.
    private var showsDayPicker: Bool { paths.values.contains { $0.contains(.dayPicker) } }

    /// The picker gone from every tab: Home reads again.
    private func dayPickerShownChanged(_ shows: Bool) {
        guard !shows else { return }
        Task { await refreshHome() }
    }

    /// A choice or confirmation that answered after the picker was left: Home reads again, and
    /// so does the club's week if it shows.
    private func dayPickerAnsweredAfterLeaving() {
        guard picking != nil, !showsDayPicker else { return }
        Task { await refreshHome() }
        if paths.values.contains(where: { $0.last == .schedule }), let shownWeek {
            Task { await shownWeek.refresh() }
        }
    }

    /// Club details' Schedule: the club's week over it, once however fast it's tapped, for the
    /// club as the details last read it (a paused club's week says so).
    private func openSchedule(on tab: ClubTab) {
        guard paths[tab]?.last == .details else { return }
        var read: ClubSummary?
        if case .loaded(let detail)? = shownDetails?.details { read = detail.club }
        guard let model = clubWeek(read) else { return }
        shownWeek = model
        paths[tab, default: []].append(.schedule)
    }

    /// The week's Choose your day, or the viewer's own confirmed row: the day picker over the
    /// week, once however fast it's tapped.
    private func openWeekPicker(on tab: ClubTab) {
        guard paths[tab]?.last == .schedule, let shownWeek, let model = weekPicker(shownWeek)
        else { return }
        takePickerOffOtherTabs(than: tab)
        picking = model
        paths[tab, default: []].append(.dayPicker)
    }

    /// Not now, Done, or the model closing: the picker comes off (and Home reads again,
    /// `dayPickerShownChanged`).
    private func closeDayPicker(on tab: ClubTab) {
        guard paths[tab]?.last == .dayPicker else { return }
        paths[tab]?.removeLast()
    }

    private func path(for tab: ClubTab) -> Binding<[ClubRoute]> {
        Binding(
            get: { paths[tab] ?? [] },
            set: { now in
                // Back from the invitation: the paste step is as it was.
                if paths[tab]?.last == .invitation, now.last != .invitation {
                    entering?.returned()
                }
                // Back from the paste step, even while its link is checked: it's done with.
                if paths[tab]?.contains(.linkEntry) == true, !now.contains(.linkEntry) {
                    entering?.left()
                }
                // Back from an accepted invitation: the root closes it.
                if paths[tab]?.contains(.accepted) == true, !now.contains(.accepted) {
                    closeInvitation()
                }
                // Back from the approval: Members reads again if it moved on.
                if paths[tab]?.last == .approval, now.last != .approval {
                    approvalClosed()
                }
                // Back from Invite someone's screens: what's under them reads again.
                if let last = paths[tab]?.last, last == .inviteSomeone || last == .memberInvitation,
                    now.last != last
                {
                    memberInvitationLeft(to: now.last)
                }
                // Back from the proposed roster: what's under it reads again if it moved on.
                if paths[tab]?.contains(.proposedRoster) == true, !now.contains(.proposedRoster) {
                    proposedRosterLeft(from: paths[tab]?.first)
                }
                // Back from the setup list to the proposed roster: the roster is read again.
                if paths[tab]?.last == .invitations, now.last == .proposedRoster {
                    Task { await proposing?.load() }
                }
                paths[tab] = now
            })
    }

    @ViewBuilder private func destination(_ route: ClubRoute, on tab: ClubTab) -> some View {
        switch route {
        case .details:
            if let shownDetails {
                ClubDetailsDestination(
                    model: shownDetails,
                    openMembers: {
                        // A second tap while Members slides in pushes nothing more.
                        guard paths[tab]?.last == .details else { return }
                        paths[tab, default: []].append(.members)
                    }, invite: { openInviteSomeone(on: tab) },
                    openSchedule: { openSchedule(on: tab) })
            }
        case .schedule:
            if let shownWeek {
                ClubWeekDestination(model: shownWeek) { openWeekPicker(on: tab) }
            }
        case .members:
            if let shownDetails {
                MembersDestination(
                    model: shownDetails, openApproval: { openApproval($0, on: tab) },
                    openInvitation: { openMemberInvitation($0, on: tab) })
            }
        case .inviteSomeone:
            if let memberNaming {
                InviteNameScreen(model: memberNaming) {
                    inviteSomeoneFinished(memberNaming, on: tab)
                }
            }
        case .memberInvitation:
            if let memberInvitation {
                MemberInvitationDestination(model: memberInvitation)
            }
        case .approval:
            if let approving {
                ApproveDestination(model: approving) { closeApproval(on: tab) }
            }
        case .create:
            if let creating {
                CreateClubDestination(model: creating) { club in
                    showInvitations(for: club, on: tab)
                }
            }
        case .invitations:
            if let inviting {
                InvitationsDestination(
                    model: inviting, invite: { openNameStep(on: tab) },
                    done: { review in showPending(review: review, on: tab) })
            }
        case .inviteName:
            if let naming {
                InviteNameScreen(model: naming) { closeNameStep(on: tab) }
            }
        case .pending:
            if let inviting {
                PendingScreen(club: inviting.club.name, review: pendingReview) {
                    openProposedRoster(inviting.club, on: tab)
                }
            }
        case .proposedRoster:
            if let proposing {
                ProposedRosterDestination(model: proposing) { openManage(on: tab) }
            }
        case .linkEntry:
            if let entering {
                LinkEntryScreen(model: entering) { await proceed(on: tab) }
                    .onDisappear { forgetInvitationScreensIfGone() }
            }
        case .invitation:
            if let shownInvitation {
                InvitationDestination(
                    model: shownInvitation, returnsTo: tab.title,
                    answered: { answered($0) }, leave: { closeInvitationScreens() }
                )
                .onDisappear { forgetInvitationScreensIfGone() }
            }
        case .accepted:
            if let shownAccepted {
                // A join (`acceptedAnswered`), or Done, Not now and Close invitation
                // (`leaveAccepted`), takes it off in the button's own action, not only once the
                // root's invitation has gone (`rootInvitationChanged`).
                InvitationDestination(
                    model: shownAccepted, returnsTo: tab.title,
                    answered: { acceptedAnswered($0) }, leave: { leaveAccepted() }
                )
                .onDisappear { forgetInvitationScreensIfGone() }
            }
        case .dayPicker:
            if let picking {
                DayPickerDestination(model: picking) { closeDayPicker(on: tab) }
            }
        case .upcoming(let day):
            UpcomingDayScreen(day: day)
        }
    }

    private func tab(_ tab: ClubTab, label: LocalizedStringKey, symbol: String) -> some View {
        NavigationStack(path: path(for: tab)) {
            TabContent(
                tab: tab, clubs: state.clubs, selected: state.selected, home: state.home,
                invitations: state.accepted, name: name, retry: retry, retryHome: retryHome,
                switchClub: { switching = true }, add: { openAdd() },
                createClub: { startCreating(on: tab) },
                openInvite: { openLinkEntry(on: tab) },
                openAccepted: { open($0, on: tab) }, goHome: { selection = .home },
                reviewMembers: { openProposedRoster(state.selected?.ref, on: tab) },
                openDetails: { openDetails(on: tab) }, goMemories: { selection = .memories },
                chooseDays: { openDayPicker(on: tab) },
                friends: tab == .friends ? rosterShown : nil,
                retryFriends: { await roster?.load() },
                openUpcoming: { openUpcoming($0, on: tab) },
                openSchedule: { openFriendsSchedule(on: tab) }
            )
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: ClubRoute.self) { route in
                destination(route, on: tab)
            }
        }
        .tabItem {
            Label(label, systemImage: symbol)
                .environment(\.symbolVariants, selection == Selection(tab) ? .fill : .none)
        }
        .tag(Selection(tab))
    }

    /// What VoiceOver says when the selected `tab` (nil on the Lab) comes to show `new`, from
    /// `old` (nil when the tabs first show it), or nothing:
    /// - the tab's loading label, politely, once: when the tabs show while the list loads, or
    ///   Retry loads it, or Home, again, or another club is chosen (handoff 3's
    ///   `loadingAndCutoffFocus`: "One polite loading announcement after the shell is visible");
    ///   the list's answer, while the selected club's Home is still read, says nothing more;
    /// - "Home updated.", politely, when Home comes back from loading with no club, before its
    ///   club starts, or with the club's days (handoff 3's `H01.loading.resolvedVO`); Friends and
    ///   Memories have no such words (FQ90); a refresh that shows Home again, at 7 AM, at 1 AM or
    ///   on returning to the app, says nothing: it never shows the loading shell (handoff 3's
    ///   `loadingHome.cutoffTransitions`);
    /// - a failure's title and line, the title of a club this build can't show, a suspended
    ///   club's denial or a lost club's (handoff 6's `denied.group.vo`), as soon as it shows, as
    ///   sign-in says its failures.
    /// Changing tab says nothing more: each tab's words are on its screen. Nor does a change
    /// while a screen is pushed over the tab, which the person isn't looking at; once the screen
    /// closes, what changed under it is said (`returned(from:to:on:)`).
    static func announcement(
        from old: TabShown?, to new: TabShown, on tab: ClubTab?
    ) -> (words: String, politely: Bool)? {
        guard let tab, old != new else { return nil }
        switch new {
        case .loading:
            return (String(localized: tab.loading), true)
        case .noClub, .awaiting, .waiting, .quiet, .paused, .confirmDays, .noDays, .friends,
            .friendsNotStarted, .memories:
            guard tab == .home, old == .loading else { return nil }
            return (String(localized: "tabs.updated.home"), true)
        case .failed(let failure), .homeFailed(let failure), .friendsFailed(let failure):
            return (tab.spoken(failure), false)
        case .notInThisBuild:
            return (String(localized: "tabs.notInThisBuild"), false)
        case .unavailable:
            return (ClubUnavailable.spoken, false)
        case .lost:
            return (ClubLost.spoken, false)
        }
    }

    /// What VoiceOver says when the last screen pushed over the selected `tab` closes, if what
    /// the tab shows changed under it from `before` to `now`: what `now` says when it has just
    /// loaded, as the tab itself would have said it, or its loading label while it still loads.
    /// So the list read again under G03-waiting says nothing while the screen shows, and once
    /// Done shows Home, "Home updated." for the club just joined, or the read's failure at once;
    /// and nothing when Home shows what it showed before.
    static func returned(
        from before: TabShown, to now: TabShown, on tab: ClubTab?
    ) -> (words: String, politely: Bool)? {
        guard before != now else { return nil }
        return announcement(from: now == .loading ? nil : .loading, to: now, on: tab)
    }
}

/// What VoiceOver is told as the selected tab changes (`TabsView.announcement(from:to:on:)`),
/// and across the screens pushed over it: nothing while one is, and once the last closes, what
/// changed under it since the first was pushed (`TabsView.returned(from:to:on:)`). One value
/// carries the tab, what it shows and whether it's covered, so a push or a close in the same
/// update as a change is read once, whatever order SwiftUI reports them in.
struct TabAnnouncer {
    /// What the selected tab (nil on the Lab) shows, and whether it is covered.
    struct Seen: Equatable {
        var tab: ClubTab?
        var shown: TabShown
        var covered: Bool

        /// Whether the selected tab (nil on the Lab) is covered: a screen pushed over it, or +
        /// Add's picker over whichever tab it was opened on, so what changes under the picker,
        /// such as Home loading another club chosen in its switcher, is said once it closes.
        static func covered(_ tab: ClubTab?, paths: [ClubTab: [ClubRoute]], adding: Bool) -> Bool {
            adding || tab.map { !(paths[$0]?.isEmpty ?? true) } ?? false
        }
    }

    /// What the selected tab showed when it was first covered, while it still is.
    private var hidden: TabShown?

    /// What to say as the tabs come to show `new`, from `old` (nil when they first show).
    mutating func saw(_ new: Seen, after old: Seen?) -> (words: String, politely: Bool)? {
        if let old, old.tab != new.tab {
            // Changing tab says nothing: each tab's words are on its screen.
            hidden = new.covered ? new.shown : nil
            return nil
        }
        if new.covered {
            if hidden == nil { hidden = old?.shown ?? new.shown }
            return nil
        }
        if let before = hidden {
            hidden = nil
            return TabsView.returned(from: before, to: new.shown, on: new.tab)
        }
        return TabsView.announcement(from: old?.shown, to: new.shown, on: new.tab)
    }
}

extension View {
    /// The system's sheet, as high as what it holds, up to the screen, with its grabber
    /// (G06-switcher's sheet).
    func fittedSheet() -> some View {
        modifier(FittedSheet())
    }
}

private struct FittedSheet: ViewModifier {
    @State private var height: CGFloat?

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentSize.height
            } action: { _, now in
                height = now
            }
            .presentationDetents(detents)
            .presentationDragIndicator(.visible)
            .presentationBackground(Palette.canvas)
    }

    private var detents: Set<PresentationDetent> {
        if let height { [.height(height)] } else { [.medium] }
    }
}
