import SwiftUI
import TadayoCore
import TadayoDesign

/// C01, what + Add opens (`docs/plans/ios-b2-add-picker.md` section 3; handoff 12's frames 17, 18
/// and 22): a native sheet with its own inline navigation bar, "Add a drop", and Cancel at the
/// leading edge, which closes it on the tab it was opened from. Under the bar, scrolling as one
/// document at every text size (`rootTabs.Add.AX5`):
/// - "Who is it for?" in `utilityTitle` 32/35 `primaryText`, the content's heading, 20 under the
///   bar (frame 18 draws it 21 under);
/// - 32 under it Private draft (`PrivateDraftsEntry` with + Add's words, no chevron, at least 80
///   high), then 8 under that Open my drafts, a text action centred in a 46-high row (frame 18's
///   `[20, 278, 353, 46]`); both show and do nothing until B4 builds the private composer and
///   Drafts (FQ85);
/// - with members to add to (`AddDestinations.people`), 32 under Open my drafts the club panel
///   (`ClubPanel`), which opens the club switcher over the picker, and 24 under it the roster in
///   the server's order, Next up where its member is, each dated row choosing that member's next
///   day by its occurrence's id (T4) and doing nothing more until B4 builds the composer (FQ85);
///   a member with no day is the name and photograph alone, never choosable, with nothing that
///   says why (`PersonRow`, handoff 12's `rootTabs.Add.missingDate`);
/// - while the roster loads, 32 under Open my drafts Friends' loading words under the native
///   indicator; after it fails, Friends' failure title and line there, with Retry pinned at the
///   foot (built from spec: the tab's words, `C01-picker-loading` and `C01-picker-failed`);
/// - with nothing to add to (`AddDestinations.draftsOnly`), nothing more (frame 17).
///
/// Nothing on it counts anyone, names who hasn't confirmed or says why a member has no date (T15,
/// T33, T49).
struct AddPicker: View {
    let destinations: AddDestinations
    /// The selected club's name, which the club panel shows with the members.
    var club: String?
    var retry: @MainActor () async -> Void = {}
    var chooseClub: () -> Void = {}
    /// A dated row was chosen: its member's next day.
    var choose: (Occurrence) -> Void = { _ in }
    var cancel: () -> Void = {}
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("add.title")
                        .textRole(.utilityTitle)
                        .foregroundStyle(Palette.primaryText)
                        .accessibilityAddTraits(.isHeader)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, AddGap.barToTitle)
                    PrivateDraftsEntry(
                        title: Text("add.private.title"), subtitle: Text("add.private.body"),
                        hint: Text("add.private.hint"), disclosure: false,
                        minHeight: Size.newDraftRowMinHeight, action: {}
                    )
                    .padding(.top, AddGap.titleToDraft)
                    Button {
                    } label: {
                        Text("add.openDrafts")
                            .frame(maxWidth: .infinity, minHeight: Size.openDraftsRowHeight)
                    }
                    .buttonStyle(.tadayoTextUnderPrimary)
                    .padding(.top, AddGap.draftToOpenDrafts)
                    destinationsBelow
                }
                .padding(.horizontal, Spacing.inset)
                .padding(.bottom, Spacing.xxl)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background { Palette.canvas.ignoresSafeArea() }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if case .failed = destinations {
                    SetupFooter(bottom: SetupGap.formFooterToSafeAreaBottom) {
                        Button {
                            Task { await retry() }
                        } label: {
                            Text("common.retry")
                        }
                        .buttonStyle(.tadayoPrimary)
                        .accessibilityHint(Text("tabs.retry.friends.hint"))
                    }
                }
            }
            .navigationTitle(Text("add.navTitle"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: cancel) {
                        Text("common.cancel")
                    }
                }
            }
        }
        .announcing(failureWords)
    }

    @ViewBuilder private var destinationsBelow: some View {
        switch destinations {
        case .draftsOnly:
            EmptyView()
        case .loading:
            VStack(spacing: 0) {
                ProgressView()
                    .tint(Palette.secondaryText)
                    .accessibilityHidden(true)
                Text("tabs.loading.friends")
                    .textRole(.metadata)
                    .foregroundStyle(Palette.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Spacing.xl)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, AddGap.draftsToClub)
        case .failed(let failure):
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("tabs.error.friends")
                    .textRole(.emptyTitle)
                    .foregroundStyle(Palette.primaryText)
                Text(Self.line(failure))
                    .textRole(.body)
                    .foregroundStyle(Palette.secondaryText)
            }
            .fixedSize(horizontal: false, vertical: true)
            // One spoken group, read as Friends reads its failure: the title, a space, the line.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: failureWords ?? ""))
            .padding(.top, AddGap.draftsToClub)
        case .people(let shown):
            if let club {
                ClubPanel(
                    club: club, line: Text("add.club.line"), hint: Text("add.club.hint"),
                    action: chooseClub
                )
                .padding(.top, AddGap.draftsToClub)
            }
            let labels = DateLabels(locale: locale)
            VStack(spacing: 0) {
                ForEach(shown.rows) { row in
                    PersonRow(
                        FriendsClub.member(row, in: shown), device: shown.deviceZone,
                        labels: labels, purpose: .recipient
                    ) {
                        guard let next = row.next else { return }
                        choose(next)
                    }
                }
            }
            .padding(.top, club == nil ? AddGap.draftsToClub : AddGap.clubToRoster)
        }
    }

    /// The failure's line: the network's, or a refusal's, as the tabs word them.
    private static func line(_ failure: FriendsModel.Failure) -> LocalizedStringResource {
        failure == .network ? "common.error.network" : "common.error.tryAgain"
    }

    /// What VoiceOver says as a failure shows, without moving its focus: the title, then the line.
    private var failureWords: String? {
        guard case .failed(let failure) = destinations else { return nil }
        return "\(String(localized: "tabs.error.friends")) \(String(localized: Self.line(failure)))"
    }
}

/// The picker's gaps, as frame 18 draws them where `handoff6.spacing` names none: each the scale's
/// step nearest the frame's, the PR and INVENTORY.md listing each.
enum AddGap {
    /// From the bar to "Who is it for?": 20 (the frame's 21).
    static let barToTitle = Spacing.xl
    /// From the title to Private draft: 32 (the frame's 34).
    static let titleToDraft = Spacing.xxxl
    /// From Private draft to Open my drafts' row: 8 (270 to 278).
    static let draftToOpenDrafts = Spacing.s
    /// From Open my drafts' row to the club panel: 32 (324 to 356).
    static let draftsToClub = Spacing.xxxl
    /// From the club panel to the first row: 24 (428 to 452).
    static let clubToRoster = Spacing.xxl
}
