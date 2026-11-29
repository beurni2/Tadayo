import SwiftUI
import TadayoCore

/// The next day on a waiting Home (handoff 12's `waitingCard`, which keeps handoff 6's
/// `waitingHero` tokens and 2.1's `H01-waiting` geometry): the day's title, "Your Monday" or
/// "Nina’s Saturday", in `dayTitle` 31/34 `primaryText`, and 32 under it (`datedHomeTitleToCard`)
/// the card, 18-radius `accent` with its words in `onAccent`. Every waiting Home uses it, Sunday's,
/// after-close's, a paused club's own day and a travelling member's alike: there is no
/// countdown-led form. "Next up" over the title is the screen's, so it stays its own line for
/// VoiceOver.
///
/// In the card, 20 in from each side: the weekday plaque, on `canvas` with `primaryText`
/// (`waitingHero.plaqueOnAccentFillToken`), always the occurrence's own date in the club's zone;
/// the star's 48-point photograph or initial at the trailing edge, level with it. 96 from the
/// card's top, the date the day opens where the phone is, in `row` 17/22 bold; 6 under it the
/// opening, "Opens at 7 AM · New York", in `metadata` 13/18; away from the club's zone that line
/// is the phone's, "Opens at 1 AM · Auckland", and the club's date, time and zone follow on a line
/// of their own, 26 lower ("Saturday 7 November · 7 AM · New York"). 28 under the last of them the
/// countdown in `dateTitle` 25/29 bold and "until opening" in `metadata`, 8 apart on one baseline,
/// or under it where the two don't fit; a wait of a day or more has its days ("6d 21h 19m",
/// `handoff6.home.countdown.long`). At least 216 high, growing with the text. These are the
/// contract's own insets (`waitingCard.geometry`: 96, 124, 170 and the 26-point extra line).
///
/// VoiceOver finds the title and the card as one heading with the occasion and the exact opening,
/// its year, the phone's zone first and the club's second, or the club's once when they're the
/// same (`handoff12.home.waiting.sameZone.vo`, `.travelling.vo`). The countdown, the plaque and the
/// photograph aren't read again, and nothing is announced as the minutes change.
///
/// The countdown is given by the screen, from the server's clock (T1): the card reads no clock.
public struct WaitingCard: View {
    let occasion: Occasion
    let isViewer: Bool
    let photo: Image?
    let remaining: Countdown.Remaining?
    let device: TimeZone
    let labels: DateLabels

    /// - Parameters:
    ///   - occasion: the next day, from the server: its star, its date and its opening in the
    ///     club's zone, and whether its visible dates show the year (`VisibleYear`).
    ///   - isViewer: whether the star is the viewer, whose day reads "Your Monday".
    ///   - photo: the star's own profile photograph, if any.
    ///   - remaining: the time left by the server's clock, or nil once it's reached.
    ///   - device: the phone's zone, which decides whether the opening is read there too.
    public init(
        _ occasion: Occasion, isViewer: Bool, photo: Image?, remaining: Countdown.Remaining?,
        device: TimeZone, labels: DateLabels
    ) {
        self.occasion = occasion
        self.isViewer = isViewer
        self.photo = photo
        self.remaining = remaining
        self.device = device
        self.labels = labels
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: title)
                .textRole(.dayTitle)
                .foregroundStyle(Palette.primaryText)
                .fixedSize(horizontal: false, vertical: true)
            card
                .padding(.top, Spacing.xxxl)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spoken))
        .accessibilityAddTraits(.isHeader)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: Spacing.m) {
                WeekdayPlaque(date: occasion.date, labels: labels, on: .accent)
                Spacer(minLength: 0)
                Avatar(name: occasion.star, photo: photo, size: .waitingCard)
            }
            Text(verbatim: localDate)
                .textRole(.row)
                .padding(.top, Self.dateGap)
            ForEach(Array(openingLines.enumerated()), id: \.offset) { index, line in
                Text(verbatim: line)
                    .textRole(.metadata)
                    .padding(.top, index == 0 ? Self.openingGap : Self.zoneLineGap)
            }
            if let remaining {
                countdown(remaining)
                    .padding(.top, Self.countdownGap)
            }
        }
        .foregroundStyle(Palette.onAccent)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, Spacing.inset)
        .padding(.horizontal, Spacing.inset)
        .padding(.bottom, Self.bottomInset)
        .frame(maxWidth: .infinity, minHeight: Size.waitingCardMinHeight, alignment: .topLeading)
        .background(Palette.accent, in: RoundedRectangle(cornerRadius: Radius.ticket))
    }

    private func countdown(_ remaining: Countdown.Remaining) -> some View {
        let time = Text(verbatim: Self.compact(remaining)).textRole(.dateTitle)
        let until = Text(String(localized: "waiting.until", bundle: .module)).textRole(.metadata)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                time.fixedSize()
                until.fixedSize()
            }
            VStack(alignment: .leading, spacing: Spacing.xs) {
                time.fixedSize(horizontal: false, vertical: true)
                until.fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Geometry (`waitingCard.geometry`)

    /// From the plaque's foot to the date: the date's top at 96, under a 55-point plaque at 20.
    static let dateGap: CGFloat = 96 - Spacing.inset - Size.plaque.height
    /// From the date's 22-point line to the opening's top at 124.
    static let openingGap: CGFloat = 124 - 96 - 22
    /// Between the opening's lines: the extra zone line is 26 lower, each line 18 high.
    static let zoneLineGap: CGFloat = 26 - 18
    /// From the opening's 18-point line to the countdown's top at 170.
    static let countdownGap: CGFloat = 170 - 124 - 18
    /// Under the countdown's 29-point line, to the 216-point card's foot.
    static let bottomInset: CGFloat = Size.waitingCardMinHeight - 170 - 29

    // MARK: Words

    /// Away from the club's zone (`LocalOpening`, by IANA identifier).
    private var local: LocalOpening? {
        LocalOpening(
            opensAt: occasion.opensAt, clubDate: occasion.date, clubZone: occasion.zone,
            device: device)
    }

    private var title: String {
        isViewer
            ? String(
                format: String(localized: "occasion.self", bundle: .module),
                labels.weekday(occasion.date))
            : labels.personDay(name: occasion.star, date: occasion.date)
    }

    /// The date the day opens where the phone is: the occurrence's own date in the club's zone,
    /// or, away from it, the opening's date there (`handoff12.home.waiting.localDate`).
    private var localDate: String {
        guard let local else {
            return labels.fullDate(occasion.date, includingYear: occasion.includingYear)
        }
        return labels.fullDate(
            of: occasion.opensAt, in: local.zone, includingYear: occasion.includingYear)
    }

    /// "Opens at 7 AM · New York"; away from the club's zone, the phone's opening and then the
    /// club's date, time and zone (`localOpens`, `clubLine`, `sameZoneOpens`).
    private var openingLines: [String] {
        let opens = String(localized: "waiting.opens", bundle: .module)
        let clubTime = labels.time(occasion.opensAt, in: occasion.zone)
        let clubZone = labels.zoneName(occasion.zone)
        guard let local else {
            return [String(format: opens, clubTime, clubZone)]
        }
        return [
            String(
                format: opens, labels.time(occasion.opensAt, in: local.zone),
                labels.zoneName(local.zone)),
            String(
                format: String(localized: "waiting.club", bundle: .module),
                labels.fullDate(occasion.date, includingYear: occasion.includingYear), clubTime,
                clubZone),
        ]
    }

    private var spoken: String {
        let club = labels.fullDateTime(occasion.opensAt, in: occasion.zone)
        let clubZone = labels.zoneName(occasion.zone)
        guard let local else {
            return String(
                format: String(localized: "waiting.vo", bundle: .module), title, club, clubZone)
        }
        return String(
            format: String(localized: "waiting.travelling.vo", bundle: .module), title,
            labels.fullDateTime(occasion.opensAt, in: local.zone), labels.zoneName(local.zone),
            club, clubZone)
    }

    /// "6d 21h 19m" from a day on (`handoff6.home.countdown.long`), "5h 59m" under a day, and
    /// "42m" under an hour: no delivery writes the last two, so they are the long form's parts
    /// without the zero units before them (handoff 5's `{durationCompact}`).
    static func compact(_ remaining: Countdown.Remaining) -> String {
        if remaining.days > 0 {
            return String(
                format: String(localized: "countdown.days", bundle: .module), remaining.days,
                remaining.hours, remaining.minutes)
        }
        if remaining.hours > 0 {
            return String(
                format: String(localized: "countdown.hours", bundle: .module), remaining.hours,
                remaining.minutes)
        }
        return String(
            format: String(localized: "countdown.minutes", bundle: .module), remaining.minutes)
    }
}
