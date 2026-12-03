import SwiftUI
import TadayoCore

/// Spike S1's workbench (`docs/plans/ios-b2-spike-share.md` section 0.2): a plain system form, as
/// the Lab's spikes are, with no brand component and nothing drawn of the book's, so nothing in it
/// is a design decision (T45, T46). The compact composer, C04, replaces it in B4. It still keeps
/// every rule that isn't visual: the club, the person and the exact date before Add (T31), and
/// Added only after the commit (T20).
struct ShareWorkbench: View {
    let model: ShareWorkbenchModel
    let close: @MainActor () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("A test of sharing to Tadayo. It adds one photo; a link is shown only.")
                        .foregroundStyle(.secondary)
                }
                if let choice = model.choice {
                    choices(choice)
                }
                Section("Shared") {
                    Text(verbatim: sharedLine)
                }
                if case .photos = model.shared {
                    Section("Caption") {
                        TextField(
                            "Optional",
                            text: Binding(get: { model.caption }, set: { model.setCaption($0) }),
                            axis: .vertical
                        )
                        .disabled(model.item != nil)
                        Text(
                            verbatim:
                                "\(model.caption.count) of \(ShareWorkbenchModel.captionLimit)"
                        )
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                }
                Section {
                    Button(model.addTitle) { Task { await model.add() } }
                        .disabled(!model.canAdd)
                    if model.adding {
                        ProgressView()
                    }
                    if let line = model.line {
                        Text(verbatim: line)
                    }
                }
            }
            .navigationTitle("Share (S1)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { close() }
                }
            }
        }
    }

    @ViewBuilder private func choices(_ choice: ShareChoice) -> some View {
        Section {
            Text(verbatim: choice.roster.clubName)
                .onAppear { model.choicesAppeared() }
            if model.choosable.isEmpty {
                Text("Nobody in the club has a next day yet.")
                    .foregroundStyle(.secondary)
            }
            ForEach(model.choosable, id: \.memberID) { member in
                Button {
                    model.choose(member.memberID)
                } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(
                                verbatim: model.isOwn(member)
                                    ? "\(member.name), your own day" : member.name)
                            Text(verbatim: model.date(of: member))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if model.chosenMemberID == member.memberID {
                            Image(systemName: "checkmark")
                                .accessibilityHidden(true)
                        }
                    }
                }
                .accessibilityAddTraits(
                    model.chosenMemberID == member.memberID ? .isSelected : []
                )
                .disabled(model.item != nil)
            }
        } header: {
            Text("Add for")
        }
    }

    private var sharedLine: String {
        switch model.shared {
        case .photos(1):
            "One photo."
        case .photos(let count):
            "\(count) photos. This test adds the first and leaves \(count - 1)."
        case .link(let host?):
            "A link from \(host). Links can’t be added in this build."
        case .link(nil):
            "A link. Links can’t be added in this build."
        case .nothing:
            "Nothing this build can add."
        }
    }
}
