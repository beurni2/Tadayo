import Foundation
import Security
import TadayoCore

/// The device's removal secrets (`docs/plans/ios-b2-spike-push.md` section 3.2; TECH-DESIGN
/// section 6 (a) to (e)), in one keychain item: a generic password whose service is
/// `app.tadayo.devices` and whose account is the build's environment, in the access group
/// `group.app.tadayo`, readable after the first unlock, on this device only, never synchronised,
/// as the session's item is (`KeychainSessionStore`), so a launch that can read the session can
/// read the secrets of its sign-in too. Its data is the current sign-in's secret with whether its
/// registering has ended, and the secrets of earlier sign-ins whose removals haven't ended, as
/// JSON (`DeviceKeyring`): no token, no account, no zone. The share extension's code never reads
/// it.
///
/// Unlike the session and the invitation links, an earlier install's item isn't forgotten at a
/// reinstall (FQ87): with no session kept, its secrets are sent as removals at the first launch,
/// which ends that sign-in's registration at the server ((c)). A failure carries its status and
/// nothing else (`KeychainFailure`, T52).
struct KeychainDeviceKeys: DeviceKeyStore {
    /// The app's item's service; tests use their own.
    static let appService = "app.tadayo.devices"

    let service: String
    /// The environment (`dev`, `prod`) is the item's account, so a dev build's secrets are never
    /// sent by a prod build on the same phone.
    let environment: String

    init(environment: String, service: String = KeychainDeviceKeys.appService) {
        self.environment = environment
        self.service = service
    }

    /// The store for the build's environment (`TadayoEnvironment`); nil with none.
    init?(info: [String: Any], service: String = KeychainDeviceKeys.appService) {
        guard let environment = info["TadayoEnvironment"] as? String, !environment.isEmpty
        else { return nil }
        self.init(environment: environment, service: service)
    }

    /// The keyring kept; an empty one with none. An item this build can't decode whole (a shape it
    /// doesn't know, a damaged field) gives every secret it still holds in the contract's shape
    /// (`DeviceKeyring(salvaging:)`), which the registrar writes back in this build's shape at its
    /// next change. One that holds none is deleted and read as none: the server ends a sign-in
    /// whose removal is lost so when this iPhone's token moves to a later sign-in (the contract's
    /// `registerDevice`). Only a failure to read it now, before the first unlock, is thrown, to be
    /// tried again with nothing written over it meanwhile (`DeviceRegistrar`).
    func load() throws -> DeviceKeyring {
        var query = item
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var found: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &found)
        switch status {
        case errSecSuccess:
            let data = found as? Data
            if let data, let keyring = try? JSONDecoder().decode(DeviceKeyring.self, from: data) {
                return keyring
            }
            let salvaged = data.flatMap(DeviceKeyring.init(salvaging:)) ?? DeviceKeyring()
            if salvaged == DeviceKeyring() { try delete() }
            return salvaged
        case errSecItemNotFound:
            return DeviceKeyring()
        default:
            throw KeychainFailure(status: status)
        }
    }

    /// Writes over the item, or adds it when there's none.
    func save(_ keyring: DeviceKeyring) throws {
        guard let data = try? JSONEncoder().encode(keyring) else {
            throw KeychainFailure(status: errSecParam)
        }
        let update: [CFString: Any] = [
            kSecValueData: data,
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let status = SecItemUpdate(item as CFDictionary, update as CFDictionary)
        switch status {
        case errSecSuccess:
            return
        case errSecItemNotFound:
            var added = item
            added.merge(update) { $1 }
            let addStatus = SecItemAdd(added as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw KeychainFailure(status: addStatus) }
        default:
            throw KeychainFailure(status: status)
        }
    }

    /// Forgets the item. Nothing stored is already forgotten (`errSecItemNotFound`).
    func delete() throws {
        let status = SecItemDelete(item as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainFailure(status: status)
        }
    }

    private var item: [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: environment,
            kSecAttrAccessGroup: KeychainSessionStore.accessGroup,
            kSecAttrSynchronizable: false,
        ]
    }
}
