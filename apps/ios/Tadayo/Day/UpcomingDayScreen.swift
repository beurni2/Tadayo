import SwiftUI
import TadayoCore
import TadayoDesign

/// The upcoming day's header (F02, `F02-upcoming`'s top; `docs/plans/ios-b2-friends.md` sections
/// 1 and 3), for the exact occurrence a Friends row or Home's See captions opened (T4), pushed
/// with the system's Back, no tab bar and the inline title "Nina’s Saturday", or "Your Monday" on
/// the viewer's own day (INVENTORY's F02 note; handoff 6's `selfName`):
/// - the day header's collecting form (`DayHeader`): the plaque, the club's date and "Opens at
///   7 AM, New York"; away from the club's zone, the phone's opening first and the club's beneath
///   (reading 3);
/// - 32 under it the audience line in `row` 17/22 `primaryText`, spec 09's "Captions now. Photos
///   and videos open for this club on Saturday." (FQ43's default), and 4 under that "Shared with
///   Sunday people" in `metadata` `secondaryText` (handoff 0's frame);
/// - pinned at the foot, Add for Nina (or Add to your Monday), and under it Your drops and Private
///   drafts, side by side (handoff 0's frame), all three shown and doing nothing until B4 (FQ85;
///   reading 6). Add's hint names the exact occurrence, as Home's does.
///
/// No list of captions and nothing said about one: the captions are B4's and B5's.
struct UpcomingDayScreen: View {
    let day: UpcomingDay
    @Environment(\.deviceZone) private var device
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    private var next: Occurrence { day.occurrence }
    private var isOwn: Bool { next.star.membershipID == day.club.myMembershipID }

    var body: some View {
        let labels = DateLabels(locale: locale)
        ClubColumn {
            VStack(alignment: .leading, spacing: 0) {
                DayHeader(collecting: occasion, device: device, labels: labels)
                Text(
                    verbatim: String(
                        format: String(localized: "upcoming.audience"),
                        labels.weekday(next.localDate))
                )
                .textRole(.row)
                .foregroundStyle(Palette.primaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Spacing.xxxl)
                Text(
                    verbatim: String(
                        format: String(localized: "upcoming.sharedWith"), day.club.name)
                )
                .textRole(.metadata)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Spacing.xs)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            footer(labels)
        }
        .navigationTitle(Text(verbatim: title(labels)))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private func footer(_ labels: DateLabels) -> some View {
        SetupFooter(bottom: TabGap.footer, spacing: TabGap.primaryToSecondary) {
            Button {
            } label: {
                Text(verbatim: addWords(labels))
            }
            .buttonStyle(.tadayoPrimary)
            .accessibilityHint(Text(verbatim: addHint(labels)))
            let layout =
                typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 0))
                : AnyLayout(HStackLayout(spacing: Spacing.l))
            layout {
                Button {
                } label: {
                    Text("upcoming.yourDrops")
                }
                .buttonStyle(TextActionStyle(placement: .underPrimary))
                Button {
                } label: {
                    Text("drafts.title")
                }
                .buttonStyle(TextActionStyle(placement: .underPrimary))
                .accessibilityHint(Text("drafts.subtitle"))
            }
        }
    }

    /// The occurrence as the header draws it, the year where `VisibleYear` asks by the server's
    /// time when the screen that opened it read it.
    private var occasion: Occasion {
        let zone = day.club.zone
        return Occasion(
            star: next.star.displayName, date: next.localDate, opensAt: next.revealAt, zone: zone,
            includingYear: VisibleYear.needed(
                for: next.localDate, opensAt: next.revealAt, serverNow: day.serverNow,
                clubZone: zone, device: device))
    }

    private func weekday(_ labels: DateLabels) -> String {
        labels.weekday(next.localDate)
    }

    /// "Nina’s Saturday", or "Your Monday" (handoff 5's `upcoming.title`, `{occasionTitle}`).
    private func title(_ labels: DateLabels) -> String {
        isOwn
            ? String(format: String(localized: "upcoming.title.self"), weekday(labels))
            : labels.personDay(name: next.star.displayName, date: next.localDate)
    }

    private func addWords(_ labels: DateLabels) -> String {
        isOwn
            ? String(format: String(localized: "home.addOwn"), weekday(labels))
            : String(format: String(localized: "home.addFor"), next.star.displayName)
    }

    /// The exact occurrence Add will target, as Home's Add names it: its opening in full with the
    /// year, the phone's zone first when it isn't the club's.
    private func addHint(_ labels: DateLabels) -> String {
        let zone = day.club.zone
        let club = labels.fullDateTime(next.revealAt, in: zone)
        let clubZone = labels.zoneName(zone)
        let subject =
            isOwn
            ? weekday(labels)
            : labels.personDay(name: next.star.displayName, date: next.localDate)
        guard
            let local = LocalOpening(
                opensAt: next.revealAt, clubDate: next.localDate, clubZone: zone, device: device)
        else {
            return String(
                format: String(localized: isOwn ? "home.addOwn.hint" : "home.addFor.hint"),
                subject, club, clubZone)
        }
        return String(
            format: String(
                localized: isOwn ? "home.addOwn.travelling.hint" : "home.addFor.travelling.hint"),
            subject, labels.fullDateTime(next.revealAt, in: local.zone),
            labels.zoneName(local.zone), club, clubZone)
    }
}
