import SwiftUI
import TadayoDesign

/// Memories' three B2 forms (`docs/plans/ios-b2-friends.md` sections 1 and 3, reading 5), with
/// nothing invented of a history: no months, tiles, filters or search until B5 and B6 read past
/// days (handoff 12's `rootTabs.memories`).
/// - `M01-not-started` (frame 14): the page title, as `M01-no-club` has it, 32 under the header,
///   and "Memories will appear after the club starts and a day opens." in `body`
///   `secondaryText` 24 under it;
/// - `M01-first-days` (frame 15): "Your first memories are ahead." alone, as the page's title
///   (`utilityTitle` 32, where frame 15 draws it), 32 under the header, with no Next line until
///   an occurrence exists (`rootTabs.memories.firstDays`; handoff 6's C-01, T49);
/// - `M01-paused` (frame 16's first lines): the page title and "New days are paused." in
///   `metadata` `secondaryText` 12 under it, the quiet pause line frame 16 draws
///   (`rootTabs.memories.paused`, "optional quiet pause metadata").
struct MemoriesClubForm: View {
    enum Form: Equatable {
        case notStarted, firstDays, paused
    }

    let form: Form
    let heading: AccessibilityFocusState<TabFocus?>.Binding

    var body: some View {
        switch form {
        case .firstDays:
            PageTitle(words: "memories.firstDays")
                .accessibilityFocused(heading, equals: .heading)
        case .notStarted:
            VStack(alignment: .leading, spacing: 0) {
                PageTitle(words: "memories.title")
                    .accessibilityFocused(heading, equals: .heading)
                Text("memories.notStarted")
                    .textRole(.body)
                    .foregroundStyle(Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Spacing.xxl)
            }
        case .paused:
            VStack(alignment: .leading, spacing: 0) {
                PageTitle(words: "memories.title")
                    .accessibilityFocused(heading, equals: .heading)
                Text("memories.paused")
                    .textRole(.metadata)
                    .foregroundStyle(Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Spacing.m)
            }
        }
    }
}
