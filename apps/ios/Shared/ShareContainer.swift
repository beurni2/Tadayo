import Foundation
import TadayoCore

/// The share extension's files in the app group's container (`docs/plans/ios-b2-spike-share.md`
/// sections 0.5, 0.8 and 0.9): the roster cache the app writes for the extension's first frame,
/// the adds kept for the app to finish with their photos, and the last run's timings. Both
/// targets compile this file. Nothing here is ever a token or a URL (T11, T12).
enum ShareContainer {
    /// The extension's background upload session. Once the extension has gone, the system hands
    /// its events to the app, which makes a session with this identifier to take them.
    static let extensionUploads = "app.tadayo.share.uploads"
    /// The app's own background upload session, for an add it finishes itself.
    static let appUploads = "app.tadayo.uploads"

    static var folder: URL? {
        FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: KeychainSessionStore.accessGroup)?
            .appendingPathComponent("Library/Application Support/Share", isDirectory: true)
    }

    static var roster: ShareRosterFile? { folder.map(ShareRosterFile.init(folder:)) }

    static var queue: ShareQueue? {
        folder.map { ShareQueue(folder: $0.appendingPathComponent("Queue", isDirectory: true)) }
    }

    static var timings: ShareTimingsFile? { folder.map(ShareTimingsFile.init(folder:)) }

    /// What an account left for the extension: the roster cache, every kept add with its photo,
    /// and the last run's timings, on Log out and on a launch with no session (T11; Q26).
    static func forgetAccount() {
        roster?.remove()
        queue?.removeAll()
        timings?.remove()
    }
}
