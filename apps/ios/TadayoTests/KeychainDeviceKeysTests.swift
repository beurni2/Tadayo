import Security
import TadayoCore
import XCTest

@testable import Tadayo

/// The removal secrets' keychain item in the app's own process, on the simulator's keychain
/// (`docs/plans/ios-b2-spike-push.md` section 3.2). Each test uses a service of its own, never
/// the app's, and deletes what it wrote.
final class KeychainDeviceKeysTests: XCTestCase {
    private let service = "app.tadayo.devices.tests"
    private var keys: KeychainDeviceKeys!

    private func secret(_ letter: Character) -> RemovalSecret {
        RemovalSecret(String(repeating: letter, count: 43))!
    }

    private var keyring: DeviceKeyring {
        DeviceKeyring(current: .init(secret: secret("c")), pending: [secret("a"), secret("b")])
    }

    override func setUpWithError() throws {
        keys = KeychainDeviceKeys(environment: "dev", service: service)
        try keys.delete()
    }

    override func tearDownWithError() throws {
        try keys.delete()
    }

    func testNothingKeptIsAnEmptyKeyring() throws {
        XCTAssertEqual(try keys.load(), DeviceKeyring())
    }

    func testASavedKeyringComesBackAndSavingAgainWritesOverIt() throws {
        try keys.save(keyring)
        XCTAssertEqual(try keys.load(), keyring)
        let ended = DeviceKeyring(current: .init(secret: secret("c"), ended: true))
        try keys.save(ended)
        XCTAssertEqual(try keys.load(), ended)
        XCTAssertEqual(try attributes().count, 1)
    }

    func testAnItemItCantReadIsNoneAndIsDeleted() throws {
        for data in [Data("not a keyring".utf8), Data(#"{"pending":["short+secret"]}"#.utf8)] {
            var added = query
            added[kSecAttrAccount as String] = "dev"
            added[kSecValueData as String] = data
            added[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            XCTAssertEqual(SecItemAdd(added as CFDictionary, nil), errSecSuccess)
            XCTAssertEqual(try keys.load(), DeviceKeyring())
            XCTAssertEqual(try attributes().count, 0)
        }
        try keys.save(keyring)
        XCTAssertEqual(try keys.load(), keyring)
    }

    /// A shape this build doesn't know keeps every secret still in shape, so no pending removal
    /// is lost with the rest (a current secret with no ended flag becomes one); the item stays
    /// until the registrar writes over it.
    func testAnItemThatDoesntDecodeWholeKeepsItsSecretsStillInShape() throws {
        let data = Data(
            #"""
            {"current":{"secret":"\#(secret("c").value)"},"pending":["\#(secret("a").value)","short"]}
            """#.utf8)
        var added = query
        added[kSecAttrAccount as String] = "dev"
        added[kSecValueData as String] = data
        added[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        XCTAssertEqual(SecItemAdd(added as CFDictionary, nil), errSecSuccess)
        let salvaged = DeviceKeyring(pending: [secret("a"), secret("c")])
        XCTAssertEqual(try keys.load(), salvaged)
        XCTAssertEqual(try attributes().count, 1)
        try keys.save(salvaged)
        XCTAssertEqual(try keys.load(), salvaged)
        XCTAssertEqual(try attributes().count, 1)
    }

    func testTheItemIsThisDevicesOnlyAndReadableAfterTheFirstUnlock() throws {
        try keys.save(keyring)
        let item = try XCTUnwrap(try attributes().first)
        XCTAssertEqual(item[kSecAttrAccessGroup as String] as? String, "group.app.tadayo")
        XCTAssertEqual(
            item[kSecAttrAccessible as String] as? String,
            kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String)
        XCTAssertNotEqual((item[kSecAttrSynchronizable as String] as? NSNumber)?.boolValue, true)
        XCTAssertEqual(item[kSecAttrAccount as String] as? String, "dev")
        XCTAssertEqual(item[kSecAttrService as String] as? String, service)
    }

    func testEachEnvironmentKeepsItsOwn() throws {
        let prod = KeychainDeviceKeys(environment: "prod", service: service)
        defer { try? prod.delete() }
        try keys.save(keyring)
        XCTAssertEqual(try prod.load(), DeviceKeyring())
        try prod.delete()
        XCTAssertEqual(try keys.load(), keyring)
    }

    /// The item's whole shape: the current secret with its ended flag and the pending secrets, as
    /// their values, and nothing else: no token, no account, no zone.
    func testTheItemHoldsTheSecretsAndTheEndedFlagOnly() throws {
        try keys.save(keyring)
        let data = try XCTUnwrap(try storedData())
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(fields.keys), ["current", "pending"])
        let current = try XCTUnwrap(fields["current"] as? [String: Any])
        XCTAssertEqual(Set(current.keys), ["secret", "ended"])
        XCTAssertEqual(current["secret"] as? String, secret("c").value)
        XCTAssertEqual(fields["pending"] as? [String], [secret("a").value, secret("b").value])
    }

    func testTheStoreIsTheBuildsEnvironments() {
        XCTAssertEqual(KeychainDeviceKeys(info: ["TadayoEnvironment": "dev"])?.environment, "dev")
        XCTAssertEqual(
            KeychainDeviceKeys(info: ["TadayoEnvironment": "dev"])?.service, "app.tadayo.devices")
        XCTAssertNil(KeychainDeviceKeys(info: ["TadayoEnvironment": ""]))
        XCTAssertNil(KeychainDeviceKeys(info: [:]))
    }

    private var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccessGroup as String: "group.app.tadayo",
        ]
    }

    private func attributes() throws -> [[String: Any]] {
        var query = query
        query[kSecReturnAttributes as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitAll
        var found: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &found)
        if status == errSecItemNotFound { return [] }
        XCTAssertEqual(status, errSecSuccess)
        return found as? [[String: Any]] ?? []
    }

    private func storedData() throws -> Data? {
        var query = query
        query[kSecAttrAccount as String] = "dev"
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var found: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &found)
        if status == errSecItemNotFound { return nil }
        XCTAssertEqual(status, errSecSuccess)
        return found as? Data
    }
}
