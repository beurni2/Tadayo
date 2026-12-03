import Foundation
import TadayoCore

/// The background `URLSession` that puts an add's photo at its signed upload URL
/// (`docs/plans/ios-b2-spike-share.md` sections 0.7 and 0.8): exactly the method and headers the
/// API signed, from the photo's file in the app group's container, which the session shares
/// (`sharedContainerIdentifier`), so the upload goes on after the share sheet closes. The
/// extension's session and the app's have their own identifiers (`ShareContainer`); when the
/// extension has gone, the system hands its session's events to the app, which makes a session
/// with the extension's identifier to take them. Each task names its add by the add's id, never
/// by anything a person wrote. The signed URL is the only storage URL the app ever holds (T12),
/// and nothing here keeps or prints it.
@MainActor final class ShareUploads: NSObject {
    /// One session per identifier in a process: a second with the same identifier wouldn't get
    /// its events.
    private static var made: [String: ShareUploads] = [:]

    /// The session named `identifier`, made the first time it's asked for.
    static func named(_ identifier: String) -> ShareUploads {
        if let uploads = made[identifier] { return uploads }
        let uploads = ShareUploads(identifier: identifier)
        made[identifier] = uploads
        return uploads
    }

    /// Lets the session named `identifier` go once its tasks are done, so another process can make
    /// it: the app does this with the extension's session after taking its events.
    static func release(_ identifier: String) {
        made.removeValue(forKey: identifier)?.session?.finishTasksAndInvalidate()
    }

    let identifier: String
    private var session: URLSession?
    /// A task ended: the add's id, and whether the `PUT` answered 2xx.
    var ended: @MainActor (String, Bool) -> Void = { _, _ in }
    /// The system has handed over every event it held for this session.
    var eventsFinished: @MainActor () -> Void = {}

    private init(identifier: String) {
        self.identifier = identifier
        super.init()
        let configuration = URLSessionConfiguration.background(withIdentifier: identifier)
        configuration.sharedContainerIdentifier = KeychainSessionStore.accessGroup
        configuration.sessionSendsLaunchEvents = true
        configuration.isDiscretionary = false
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        session = URLSession(configuration: configuration, delegate: self, delegateQueue: .main)
    }

    /// Puts the file at `file` where `signed` says, for the add `itemID`.
    func put(_ signed: SignedUpload, from file: URL, for itemID: String) {
        var request = URLRequest(url: signed.url)
        request.httpMethod = signed.method
        for (name, value) in signed.headers {
            request.setValue(value, forHTTPHeaderField: name)
        }
        guard let task = session?.uploadTask(with: request, fromFile: file) else { return }
        task.taskDescription = itemID
        task.resume()
    }
}

extension ShareUploads: URLSessionTaskDelegate {
    // The session's delegate queue is the main queue, so its callbacks run on the main actor.

    nonisolated func urlSession(
        _ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?
    ) {
        let itemID = task.taskDescription
        let status = (task.response as? HTTPURLResponse)?.statusCode ?? 0
        let succeeded = error == nil && (200..<300).contains(status)
        MainActor.assumeIsolated {
            guard let itemID else { return }
            ended(itemID, succeeded)
        }
    }

    nonisolated func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        MainActor.assumeIsolated { eventsFinished() }
    }
}
