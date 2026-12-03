#if LAB
    import SwiftUI
    import TadayoCore
    import TadayoDesign
    import UIKit

    /// Spike S1's viewer (`docs/plans/ios-b2-spike-share.md` sections 0.9 and 2.4): the last share
    /// run's timings with Copy log, as S3's viewer did, and each add the share extension left that
    /// isn't added, with the line the workbench showed and, for a kept one, Remove. The log holds
    /// step names and milliseconds and, for spike S2 (`docs/plans/ios-b2-spike-photo.md`), the
    /// extension's memory, the photo's pixel sizes, bytes and type names, and the names of any
    /// metadata left; never a name, a caption, an id or a value read from a photo (T52). The lines
    /// on screen name the person and the date, as the workbench did. Like the rest of the Lab it
    /// is no screen of the product: its words and layout are plain labels.
    struct LabShareSpike: View {
        @State private var timings = ShareContainer.timings?.read()
        @State private var items: [ShareAddItem] = []
        private let labels = DateLabels()

        var body: some View {
            Form {
                Section("Last run") {
                    if let timings {
                        Text(verbatim: timings.log)
                            .font(.footnote.monospaced())
                            .textSelection(.enabled)
                        Button("Copy log") { UIPasteboard.general.string = timings.log }
                    } else {
                        Text("No share run yet.")
                            .foregroundStyle(Palette.secondaryText)
                    }
                }
                Section("Adds not added") {
                    if ShareFinisher.shared.accountID == nil {
                        Text("Not read yet: Tadayo reads them each time it opens.")
                            .foregroundStyle(Palette.secondaryText)
                    } else if items.isEmpty {
                        Text("None.")
                            .foregroundStyle(Palette.secondaryText)
                    }
                    ForEach(items, id: \.id) { item in
                        VStack(alignment: .leading, spacing: Spacing.s) {
                            Text(verbatim: item.statusLine(labels: labels, running: false))
                            if !item.isPending {
                                Button("Remove", role: .destructive) { remove(item) }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Share (S1)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Read again") { read() }
            }
            .onAppear { read() }
        }

        private func read() {
            timings = ShareContainer.timings?.read()
            guard let accountID = ShareFinisher.shared.accountID, let queue = ShareContainer.queue
            else {
                items = []
                return
            }
            items = queue.items(accountID: accountID).filter { !$0.isAdded }
        }

        private func remove(_ item: ShareAddItem) {
            ShareContainer.queue?.remove(item)
            read()
        }
    }
#endif
