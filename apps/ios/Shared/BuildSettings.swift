import Foundation
import TadayoCore

// The build's settings, from the Info.plist keys `project.yml` fills, read the same way by the
// app and the share extension, which both compile this file (`docs/plans/ios-b2-spike-share.md`
// section 0.6).

extension KeychainSessionStore {
    /// The store for the build's environment (`TadayoEnvironment`, filled by `project.yml`); nil
    /// with none, and the app then builds nothing.
    init?(info: [String: Any], service: String = KeychainSessionStore.appService) {
        guard let environment = info["TadayoEnvironment"] as? String, !environment.isEmpty
        else { return nil }
        self.init(environment: environment, service: service)
    }
}

extension SupabaseConfiguration {
    /// From the Info.plist keys `project.yml` fills: an https project URL and a publishable key.
    /// Anything else, a secret key above all (T56), is no configuration.
    init?(info: [String: Any]) {
        guard let url = (info["TadayoSupabaseURL"] as? String).flatMap(URL.init(string:)),
            url.scheme == "https", let host = url.host(), !host.isEmpty,
            let key = info["TadayoSupabasePublishableKey"] as? String,
            key.hasPrefix("sb_publishable_"), key.count > "sb_publishable_".count
        else { return nil }
        self.init(projectURL: url, publishableKey: key)
    }
}

/// The API's https base URL (`TadayoAPIBaseURL`), or nil.
func apiURL(info: [String: Any]) -> URL? {
    guard let url = (info["TadayoAPIBaseURL"] as? String).flatMap(URL.init(string:)),
        url.scheme == "https", url.host() != nil
    else { return nil }
    return url
}
