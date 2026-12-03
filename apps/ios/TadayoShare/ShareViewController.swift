import SwiftUI
import TadayoAPI
import TadayoCore
import UIKit

/// The share extension's entry point (screen C04, spec 10). Until B4's compact composer, it shows
/// spike S1's workbench (`docs/plans/ios-b2-spike-share.md` section 0.2), which adds one photo and
/// says Added only after the commit (T20). Its run's zero and first marks are taken here, before
/// SwiftUI draws anything (section 0.9).
final class ShareViewController: UIViewController {
    private var model: ShareWorkbenchModel?

    override func viewDidLoad() {
        super.viewDidLoad()
        let clock = ShareClock(file: ShareContainer.timings, source: .share)
        clock.begin()
        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? [])
            .flatMap { $0.attachments ?? [] }
        let model = ShareWorkbenchModel(
            clock: clock, providers: providers, client: Self.client(),
            queue: ShareContainer.queue)
        self.model = model
        let host = UIHostingController(
            rootView: ShareWorkbench(model: model, close: { [weak self] in self?.close() }))
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
        model.start()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        model?.clock.mark(.viewDidAppear)
    }

    /// Closes the sheet. An add still going on carries on: its upload in the background session,
    /// and the rest in the app, which the system wakes when the upload ends (section 0.8).
    private func close() {
        model?.clock.mark(.sheetClosed)
        extensionContext?.completeRequest(returningItems: nil)
    }

    /// The API, with the session the app keeps in the shared keychain item, refreshed by the same
    /// code as the app's (section 0.6). Nil when the build's settings are missing. What an earlier
    /// install left is forgotten first, as the app does at launch (FQ87).
    private static func client() -> TadayoAPIClient? {
        let info = Bundle.main.infoDictionary ?? [:]
        guard let store = KeychainSessionStore(info: info),
            let supabase = SupabaseConfiguration(info: info), let api = apiURL(info: info)
        else { return nil }
        KeychainSessionStore.forgetEarlierInstall(
            markedIn: FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: KeychainSessionStore.accessGroup))
        let connection = TadayoNetwork.session()
        let auth = SupabaseAuth(
            configuration: supabase, transport: URLSessionHTTPTransport(session: connection))
        return TadayoAPIClient(
            serverURL: api, session: SessionManager(auth: auth, store: store),
            urlSession: connection)
    }
}
