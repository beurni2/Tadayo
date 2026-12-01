import SwiftUI

/// One weekday of the day picker (G04), as handoff 6's `dayChoiceRow` contract and handoff 12's
/// frames draw it (`docs/plans/ios-b2-choose-days.md` section 3): 353 wide on a phone (the
/// screen's width less its insets), the weekday in `row` 17/22 bold in a 112-point column, 16
/// before the second column, which holds the person or the day's state over a second line in
/// `metadata` 13/18 (or the Proposed tag), and the 24-point accessory at the trailing edge.
/// The content, the accessory with it, is 16 in from the row's edges (`contentInset`), 12 above
/// and under it, its lines 4 apart: 48 high on one line, 64 on two, 76 with the tag and 88 for a
/// contest, each growing with the text.
///
/// Its forms (`Fill`):
/// - the viewer's own choice on `cover2` with its ink (`onCover2`), radius 12;
/// - the viewer's own confirmed day on `surface`, radius 12;
/// - a contest the viewer is in on `surface` inside a 1-point `inputBorder` outline, the holders'
///   names on their own line under the weekday, full width (handoff 6's frames);
/// - a contest the viewer isn't in on the canvas inside the same outline;
/// - every other row on the canvas, with a 1-point `separator` under it, 16 in at each side
///   (`separated`).
/// A single line is centred in the row; the accessory is centred on the row's words, or level with
/// the first line in a contest and at the accessibility sizes. At those sizes the weekday, the
/// person and the state stack, full width, and nothing shrinks (`handoff12.dayChoiceRow.large`).
/// In dark, the viewer's selected circle on `cover2` gets a 2-point `onCover2` ring
/// (`handoff12.dayChoiceRow.darkOwnSelection`).
///
/// It is a picture only: the screen makes it a button where it can be chosen, and gives every
/// row its spoken label, hint and selected state, which it reads as one element. The accessory
/// says nothing.
public struct DayChoiceRow: View {
    public enum Fill: Sendable, Equatable {
        case none
        case own
        case ownConfirmed
        case contested
        case contestedOther
    }

    public enum Accessory: Sendable, Equatable {
        case none
        /// An empty selection circle: the day can be chosen.
        case empty
        /// The selected circle: the viewer holds the day.
        case selected
        /// A check in the circle's place: a confirmed day (handoff 12's frames).
        case check
    }

    /// The person or the state on the first line of the second column, as the screen words it.
    public struct Primary: Sendable, Equatable {
        public let words: String
        /// Bold for a person, Contested and Revisit; regular for Available.
        public let isBold: Bool

        public init(_ words: String, isBold: Bool = true) {
            self.words = words
            self.isBold = isBold
        }
    }

    /// What comes under the first line.
    public enum Detail: Sendable, Equatable {
        case none
        /// A line in `metadata`.
        case line(String)
        /// The Proposed tag (`proposedMemberTag`).
        case tag
    }

    let weekday: String
    let primary: Primary?
    let holders: String?
    let detail: Detail
    let fill: Fill
    let accessory: Accessory
    let separated: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: TypeRole.row.textStyle) private var weekdaySize = TypeRole.row.size

    /// - Parameters:
    ///   - primary: the first line of the second column; nil where the row has only its detail,
    ///     as a day nobody confirmed reads in the reopened picker ("No reveal scheduled").
    ///   - holders: a contest's holders as the screen lists them ("Ben · You and Debby"), on
    ///     their own line; nil otherwise.
    ///   - separated: the separator under the row, for a row with no fill.
    public init(
        weekday: String, primary: Primary?, holders: String? = nil, detail: Detail = .none,
        fill: Fill = .none, accessory: Accessory = .none, separated: Bool = true
    ) {
        self.weekday = weekday
        self.primary = primary
        self.holders = holders
        self.detail = detail
        self.fill = fill
        self.accessory = accessory
        self.separated = separated
    }

    public var body: some View {
        content
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.m)
            .frame(maxWidth: .infinity, minHeight: Size.dayChoiceRowMinHeight, alignment: .leading)
            .background { background }
            .overlay(alignment: .bottom) {
                if separated, fill == .none {
                    Rectangle()
                        .fill(Palette.separator)
                        .frame(height: Size.separatorWidth)
                        .padding(.horizontal, Spacing.l)
                }
            }
            .accessibilityElement(children: .ignore)
    }

    @ViewBuilder private var content: some View {
        if typeSize.isAccessibilitySize {
            HStack(alignment: .firstLineCenter, spacing: Spacing.m) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    weekdayText
                    primaryText
                    if let holders { holdersText(holders) }
                    detailView
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // Level with the weekday's line: a stack's own `firstLineCenter` is the mean of its
                // lines', which would centre the circle on the whole stack.
                .alignmentGuide(.firstLineCenter) {
                    $0[.top] + TypeRole.row.firstLineMiddle(atSize: weekdaySize)
                }
                accessoryView
            }
        } else if let holders {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                HStack(alignment: .firstLineCenter, spacing: 0) {
                    weekdayText
                        .frame(width: Size.dayChoiceWeekdayColumn, alignment: .leading)
                        .padding(.trailing, Spacing.l)
                    primaryText
                        .frame(maxWidth: .infinity, alignment: .leading)
                    // Centred on the first line without making it taller: the 24-point circle
                    // would add 4 to the line's 20 and the row would pass the contest's 88.
                    accessoryView
                        .frame(height: 0)
                }
                holdersText(holders)
                detailView
            }
        } else {
            HStack(alignment: .center, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    weekdayText
                        .frame(width: Size.dayChoiceWeekdayColumn, alignment: .leading)
                        .padding(.trailing, Spacing.l)
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        primaryText
                        detailView
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                accessoryView
            }
        }
    }

    /// The ink of the words: `onCover2` on the viewer's own choice, `primaryText` elsewhere.
    private var ink: Color { fill == .own ? Palette.cover(slot: 1).ink : Palette.primaryText }

    private var weekdayText: some View {
        Text(verbatim: weekday)
            .textRole(.row)
            .foregroundStyle(ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var primaryText: some View {
        if let primary {
            Text(verbatim: primary.words)
                .textRole(primary.isBold ? .row : .body)
                .foregroundStyle(ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func holdersText(_ holders: String) -> some View {
        Text(verbatim: holders)
            .textRole(.row)
            .foregroundStyle(ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var detailView: some View {
        switch detail {
        case .none:
            EmptyView()
        case .line(let words):
            Text(verbatim: words)
                .textRole(.metadata)
                .foregroundStyle(fill == .own ? ink : Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        case .tag:
            ProposedTag()
        }
    }

    @ViewBuilder private var accessoryView: some View {
        switch accessory {
        case .none:
            EmptyView()
        case .empty:
            Circle()
                .strokeBorder(Palette.inputBorder, lineWidth: Size.separatorWidth)
                .frame(width: Size.dayChoiceAccessory, height: Size.dayChoiceAccessory)
                .padding(.leading, Spacing.m)
                .accessibilityHidden(true)
        case .selected:
            ZStack {
                Circle().fill(Palette.action)
                Image(systemName: "checkmark")
                    .font(.system(size: Size.dayChoiceCheckInCircle, weight: .semibold))
                    .foregroundStyle(Palette.onAction)
            }
            .frame(width: Size.dayChoiceAccessory, height: Size.dayChoiceAccessory)
            .overlay {
                if fill == .own, colorScheme == .dark {
                    Circle()
                        .strokeBorder(ink, lineWidth: Size.dayChoiceDarkRing)
                        .frame(
                            width: Size.dayChoiceAccessory + 2 * Size.dayChoiceDarkRing,
                            height: Size.dayChoiceAccessory + 2 * Size.dayChoiceDarkRing)
                }
            }
            .padding(.leading, Spacing.m)
            .accessibilityHidden(true)
        case .check:
            Image(systemName: "checkmark")
                .font(.system(size: Size.dayChoiceCheck, weight: .light))
                .foregroundStyle(ink)
                .frame(width: Size.dayChoiceAccessory, height: Size.dayChoiceAccessory)
                .padding(.leading, Spacing.m)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var background: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.surface)
        switch fill {
        case .none:
            Color.clear
        case .own:
            shape.fill(Palette.cover(slot: 1).fill)
        case .ownConfirmed:
            shape.fill(Palette.surface)
        case .contested:
            shape.fill(Palette.surface)
                .overlay { shape.strokeBorder(Palette.inputBorder, lineWidth: Size.separatorWidth) }
        case .contestedOther:
            shape.strokeBorder(Palette.inputBorder, lineWidth: Size.separatorWidth)
        }
    }
}

/// One weekday of the club's week, read-only (`handoff6.weekRows`), as the receipt shows it
/// (`G04-confirmed`, handoff 12's frame 1): the weekday in `row` 17/22 bold in the 112-point
/// column, 16 before the person in `row` bold, or a state's words in `metadata` `secondaryText`
/// ("No reveal scheduled"), with a second line in `metadata` where there is one (Sunday's
/// Revisit, a contest no name is given for). 48 high on one line, 56 on two, the content 16 in
/// and centred, with a 1-point `separator` under each row, 16 in at each side. At the
/// accessibility sizes the weekday and the words stack. No next date, no Next up and no signal of
/// anything added (`weekRows.nextDates`, `.nextUp`, `.contentSignals`: false). The screen gives
/// each row its spoken label; it reads as one element. A row that opens something (the viewer's
/// own confirmed day in the club's week, `G05-schedule-own-confirmed`) ends 12 after its words in
/// the Friends rows' chevron (`PersonRow`), centred on the row and hidden from VoiceOver, growing
/// with the text up to the largest size below the accessibility sizes, as Club details' rows'
/// does; the screen makes the row its button.
public struct WeekRow: View {
    let weekday: String
    let name: String?
    let detail: String?
    let disclosure: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    /// - Parameters:
    ///   - name: the person, or a state the row names in bold (Revisit, Contested); nil for a
    ///     day with neither.
    ///   - detail: the line in `metadata` under the name, or in its place.
    ///   - disclosure: whether the row ends in a chevron, because the screen opens something
    ///     from it.
    public init(weekday: String, name: String?, detail: String? = nil, disclosure: Bool = false) {
        self.weekday = weekday
        self.name = name
        self.detail = detail
        self.disclosure = disclosure
    }

    public var body: some View {
        HStack(alignment: .center, spacing: Spacing.m) {
            Group {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        weekdayText
                        words
                    }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        weekdayText
                            .frame(width: Size.dayChoiceWeekdayColumn, alignment: .leading)
                            .padding(.trailing, Spacing.l)
                        words
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if disclosure {
                WeekRowChevron()
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.s)
        .frame(maxWidth: .infinity, minHeight: Size.dayChoiceRowMinHeight, alignment: .leading)
        // The element's frame is the union of what it draws: without a background of the row's
        // size, VoiceOver's frame is only the words and the separator, 16 in and 34 high.
        .background { Color.clear }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Palette.separator)
                .frame(height: Size.separatorWidth)
                .padding(.horizontal, Spacing.l)
        }
        .accessibilityElement(children: .ignore)
    }

    private var weekdayText: some View {
        Text(verbatim: weekday)
            .textRole(.row)
            .foregroundStyle(Palette.primaryText)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let name {
                Text(verbatim: name)
                    .textRole(.row)
                    .foregroundStyle(Palette.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let detail {
                Text(verbatim: detail)
                    .textRole(.metadata)
                    .foregroundStyle(Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The week row's chevron: `chevron.right` in `secondaryText`, 13 in the Friends rows' 20-point
/// box, both growing with the row's text, and hidden from VoiceOver.
private struct WeekRowChevron: View {
    @ScaledMetric(relativeTo: TypeRole.row.textStyle) private var box = Size.personRowChevronBox
    @ScaledMetric(relativeTo: TypeRole.row.textStyle) private var size = Size.personRowChevron

    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: size))
            .foregroundStyle(Palette.secondaryText)
            .frame(width: box, height: box)
            .accessibilityHidden(true)
    }
}
