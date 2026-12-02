import SwiftUI

/// + Add's club panel (handoff 12's frame 18): the selected club in a `surface` panel, radius 12,
/// at least 72 high and growing with the text, its name in `row` 17/22 `primaryText` over "Choose a
/// club" in `metadata` 13/18 `secondaryText`, 8 apart, 16 in from the leading edge, and
/// `chevron.down` in `secondaryText` in a 16-point box 16 in from the trailing edge and 20 under
/// the panel's top, as frames 18 and 22 draw it. The whole panel is one button that opens the
/// club switcher (`common.chooseClub`'s route; "The selected club leads", book p13).
///
/// VoiceOver finds one button, the club's name as its label (frame 18's control, "Sunday people"),
/// hinted "Choose a club." (frame 18's control), so the visible "Choose a club" isn't read twice.
/// No delivery draws it pressed: it looks the same.
public struct ClubPanel: View {
    let club: String
    let line: Text
    let hint: Text
    let action: () -> Void

    public init(club: String, line: Text, hint: Text, action: @escaping () -> Void) {
        self.club = club
        self.line = line
        self.hint = hint
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: Spacing.m) {
                VStack(alignment: .leading, spacing: Spacing.s) {
                    Text(verbatim: club)
                        .textRole(.row)
                        .foregroundStyle(Palette.primaryText)
                    line
                        .textRole(.metadata)
                        .foregroundStyle(Palette.secondaryText)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Spacing.m)
                Image(systemName: "chevron.down")
                    .font(.system(size: Size.clubPanelChevron))
                    .foregroundStyle(Palette.secondaryText)
                    .frame(width: Size.clubPanelChevronBox, height: Size.clubPanelChevronBox)
                    .padding(.top, Size.clubPanelChevronTop)
            }
            .padding(.horizontal, Spacing.l)
            .frame(maxWidth: .infinity, minHeight: Size.clubPanelMinHeight)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: Radius.surface))
            .contentShape(RoundedRectangle(cornerRadius: Radius.surface))
        }
        .buttonStyle(UnchangedWhenPressed())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: club))
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
    }
}
