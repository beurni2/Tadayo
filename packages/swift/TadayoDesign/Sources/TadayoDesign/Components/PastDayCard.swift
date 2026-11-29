import SwiftUI
import TadayoCore

/// The most recent day the viewer can still read something in, under a waiting Home's actions
/// (2.1's `H01-after-close`, which handoff 6's `pastDayCard` keeps on every waiting Home and
/// handoff 12 keeps as one outlined card, with no tiles): `canvas`, a 1-point `separator` edge, a
/// 12-point radius; the check in a `surface` disc; "Debby’s Friday is in Memories" in `row` 17/22
/// `primaryText` over the date in `metadata` 13/18 `secondaryText`, 4 apart; and "Revisit Debby’s
/// Friday", the leading text action (`TextActionStyle`) with its 44-point target, 8 under the
/// date's line, so its words sit about 19 under it, as the frames draw them. The disc and its
/// check are `CompactReceipt`'s, 28 and 12 points, growing with `row` text, the words 12 after
/// the disc; the card's insets are 16, book p35's step nearest the frames' 14 to 22. No delivery
/// names those insets, so they're the ios lane's reading of handoff 6's `H01-travelling` and
/// handoff 12's `H01-travelling-dateline`, which draw the card.
///
/// Which day it is, and whether there is one, is the screen's, from the server's `recent_days`
/// (handoff 12's `pastDayCard.which`): this card shows what it's given and nothing else of the
/// day, no photograph, count or name of who added.
///
/// VoiceOver reads the title and the date, with its year, as one element, then Revisit, hinted
/// "Open Friday, November 6, 2026 in Memories." (`handoff12.past.revisit.hint`).
public struct PastDayCard: View {
    let star: String
    let isViewer: Bool
    let date: LocalDate
    let includingYear: Bool
    let labels: DateLabels
    let revisit: () -> Void
    @ScaledMetric(relativeTo: TypeRole.row.textStyle) private var disc = Size.receiptDisc
    @ScaledMetric(relativeTo: TypeRole.row.textStyle) private var check = Size.receiptCheck

    /// - Parameters:
    ///   - star: the day's star, by name; `isViewer` when it was the viewer's own day.
    ///   - date: the day's own date in the club's zone (`local_date`).
    ///   - includingYear: whether the visible date shows its year (`VisibleYear`).
    public init(
        star: String, isViewer: Bool, date: LocalDate, includingYear: Bool, labels: DateLabels,
        revisit: @escaping () -> Void
    ) {
        self.star = star
        self.isViewer = isViewer
        self.date = date
        self.includingYear = includingYear
        self.labels = labels
        self.revisit = revisit
    }

    public var body: some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            Image(systemName: "checkmark")
                .font(.system(size: check))
                .foregroundStyle(Palette.secondaryText)
                .frame(width: disc, height: disc)
                .background(Palette.surface, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(verbatim: title)
                        .textRole(.row)
                        .foregroundStyle(Palette.primaryText)
                    Text(verbatim: labels.fullDate(date, includingYear: includingYear))
                        .textRole(.metadata)
                        .foregroundStyle(Palette.secondaryText)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(
                    Text(
                        verbatim: Spoken.sentences([
                            title, labels.fullDate(date, includingYear: true),
                        ])))
                Button(action: revisit) {
                    Text(verbatim: revisitWords)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(TextActionStyle())
                .accessibilityHint(
                    Text(
                        verbatim: String(
                            format: String(localized: "past.revisit.hint", bundle: .module),
                            labels.fullDate(date, includingYear: true)))
                )
                .padding(.top, Spacing.s)
            }
        }
        .padding(Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.canvas, in: RoundedRectangle(cornerRadius: Radius.surface))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.surface)
                .strokeBorder(Palette.separator, lineWidth: Size.separatorWidth)
        }
    }

    /// "Debby’s Friday", or "Your Friday" for the viewer's own day (handoff 6's `selfName`).
    private var occasion: String {
        isViewer
            ? String(format: String(localized: "occasion.self", bundle: .module), weekday)
            : labels.personDay(name: star, date: date)
    }

    /// "Debby’s Friday", or "your Friday", inside a sentence (`occasionInSentence`).
    private var occasionInSentence: String {
        isViewer
            ? String(
                format: String(localized: "occasion.self.inSentence", bundle: .module), weekday)
            : labels.personDay(name: star, date: date)
    }

    private var weekday: String { labels.weekday(date) }

    private var title: String {
        String(format: String(localized: "past.title", bundle: .module), occasion)
    }

    private var revisitWords: String {
        String(format: String(localized: "past.revisit", bundle: .module), occasionInSentence)
    }
}
