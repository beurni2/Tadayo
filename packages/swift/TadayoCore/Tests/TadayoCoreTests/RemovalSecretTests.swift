import Foundation
import Testing

@testable import TadayoCore

/// The removal secret (`docs/plans/ios-b2-spike-push.md` section 1.1; the contract's
/// `RemovalSecret`; TECH-DESIGN section 6 (a)): 32 random bytes in base64url, 43 characters, a new
/// one each time, and never written where a log could read it (T52).
@Suite struct RemovalSecretTests {
    /// A generator that gives the same words each time, so the encoding can be checked.
    struct Counting: RandomNumberGenerator {
        var word: UInt64 = 0
        mutating func next() -> UInt64 {
            defer { word &+= 0x0101_0101_0101_0101 }
            return word
        }
    }

    @Test func itIs32BytesInBase64URLWithoutPadding() throws {
        var generator = Counting()
        let secret = RemovalSecret.make(using: &generator)
        #expect(secret.value.count == 43)
        // Bytes 0 to 7 are 0, 8 to 15 are 1, 16 to 23 are 2 and 24 to 31 are 3, each word's lowest
        // byte first: base64url of those 32 bytes, "=" dropped.
        let bytes = (0..<32).map { UInt8($0 / 8) }
        let expected = Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        #expect(secret.value == expected)
        #expect(secret.value.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" })
    }

    @Test func eachSecretIsNew() {
        let secrets = Set((0..<200).map { _ in RemovalSecret.make() })
        #expect(secrets.count == 200)
        for secret in secrets {
            #expect(RemovalSecret(secret.value) == secret)
        }
    }

    @Test func onlyTheContractsShapeIsASecret() {
        let fortyThree = String(repeating: "a", count: 43)
        #expect(RemovalSecret(fortyThree) != nil)
        #expect(RemovalSecret(String(repeating: "Z9_-", count: 32)) != nil)
        for text in [
            String(repeating: "a", count: 42), String(repeating: "a", count: 129), "",
            String(repeating: "a", count: 42) + "=", String(repeating: "a", count: 42) + "+",
            String(repeating: "a", count: 42) + "/", String(repeating: "a", count: 42) + " ",
            String(repeating: "a", count: 42) + "é",
        ] {
            #expect(RemovalSecret(text) == nil, "\(text.count) characters")
        }
    }

    @Test func itsValueIsNeverInItsDescriptionOrADump() throws {
        let secret = RemovalSecret.make()
        let described = "\(secret) \(String(describing: secret)) \(String(reflecting: secret))"
        var dumped = ""
        dump(secret, to: &dumped)
        for text in [described, dumped] {
            #expect(!text.contains(secret.value))
            #expect(text.contains("RemovalSecret"))
        }
    }

    @Test func itIsKeptAsItsValueAndAMisshapenOneIsRefusedWithoutIt() throws {
        let secret = RemovalSecret.make()
        let data = try JSONEncoder().encode([secret])
        #expect(String(decoding: data, as: UTF8.self) == "[\"\(secret.value)\"]")
        #expect(try JSONDecoder().decode([RemovalSecret].self, from: data) == [secret])
        let bad = Data("[\"short+secret\"]".utf8)
        do {
            _ = try JSONDecoder().decode([RemovalSecret].self, from: bad)
            Issue.record("a misshapen secret decoded")
        } catch {
            #expect(!"\(error)".contains("short+secret"))
        }
    }

    @Test func aKeyringThatDoesntDecodeWholeKeepsEverySecretStillInShape() throws {
        let a = RemovalSecret(String(repeating: "a", count: 43))!
        let b = RemovalSecret(String(repeating: "b", count: 43))!
        let c = RemovalSecret(String(repeating: "c", count: 43))!
        // A current secret with no ended flag is in a state nobody knows: only removed.
        let damaged = Data(
            #"""
            {"current":{"secret":"\#(c.value)"},"pending":["\#(a.value)","short+secret",7,"\#(b.value)","\#(a.value)"]}
            """#.utf8)
        #expect((try? JSONDecoder().decode(DeviceKeyring.self, from: damaged)) == nil)
        #expect(DeviceKeyring(salvaging: damaged) == DeviceKeyring(pending: [a, b, c]))
        // The ended flag is kept when it can be read; a whole keyring salvages as itself.
        let other = Data(
            #"""
            {"current":{"secret":"\#(c.value)","ended":true},"pending":[7],"later":1}
            """#.utf8)
        #expect(
            DeviceKeyring(salvaging: other) == DeviceKeyring(current: .init(secret: c, ended: true))
        )
        let whole = DeviceKeyring(current: .init(secret: c, ended: true), pending: [a])
        #expect(DeviceKeyring(salvaging: try JSONEncoder().encode(whole)) == whole)
        let flagged = Data(
            #"""
            {"current":{"secret":"\#(a.value)","ended":"no"},"pending":["\#(a.value)"]}
            """#.utf8)
        #expect(DeviceKeyring(salvaging: flagged) == DeviceKeyring(pending: [a]))
        let misshapen = Data(#"{"current":{"secret":"short","ended":true},"pending":"a"}"#.utf8)
        #expect(DeviceKeyring(salvaging: misshapen) == DeviceKeyring())
        for notAnObject in ["not a keyring", "[]", "\"text\"", ""] {
            #expect(DeviceKeyring(salvaging: Data(notAnObject.utf8)) == nil, "\(notAnObject)")
        }
    }
}
