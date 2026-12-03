import Foundation

/// The secret that alone can remove one sign-in's device registration (`docs/TECH-DESIGN.md`
/// section 6 (a); the contract's `RemovalSecret`; `docs/plans/ios-b2-spike-push.md` section 1.1):
/// made new at each sign-in, never one an earlier sign-in held, sent with each `registerDevice` of
/// that sign-in and with its removal, and kept in the keychain on this device only. The server
/// keeps only its hash.
///
/// 32 random bytes from the system's generator, which is cryptographically secure on iOS and
/// Linux, in base64url without padding: 43 characters. Its `description`, `debugDescription` and
/// mirror hide it, so an interpolation or a dump never writes it anywhere (T52); only a request's
/// body and the keychain read `value`.
public struct RemovalSecret: Sendable, Hashable, Codable, CustomStringConvertible,
    CustomDebugStringConvertible, CustomReflectable
{
    public let value: String

    /// The contract's shape: 43 to 128 base64url characters. Nil for anything else.
    public init?(_ value: String) {
        guard (43...128).contains(value.utf8.count), value.utf8.allSatisfy(Self.isAllowed) else {
            return nil
        }
        self.value = value
    }

    /// A new secret, for a new sign-in.
    public static func make() -> RemovalSecret {
        var generator = SystemRandomNumberGenerator()
        return make(using: &generator)
    }

    static func make(using generator: inout some RandomNumberGenerator) -> RemovalSecret {
        var bytes = [UInt8]()
        bytes.reserveCapacity(32)
        for _ in 0..<4 {
            let word = generator.next()
            for shift in stride(from: 0, to: 64, by: 8) {
                bytes.append(UInt8(truncatingIfNeeded: word >> UInt64(shift)))
            }
        }
        let text = Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        // 32 bytes are always 43 base64url characters.
        return RemovalSecret(text)!
    }

    public var description: String { "RemovalSecret(hidden)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: []) }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let secret = RemovalSecret(try container.decode(String.self)) else {
            // Never the value, which a decoding error's description would carry into a log.
            throw DecodingError.dataCorruptedError(
                in: container, debugDescription: "Not a removal secret")
        }
        self = secret
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }

    private static func isAllowed(_ byte: UInt8) -> Bool {
        switch byte {
        case UInt8(ascii: "A")...UInt8(ascii: "Z"), UInt8(ascii: "a")...UInt8(ascii: "z"),
            UInt8(ascii: "0")...UInt8(ascii: "9"), UInt8(ascii: "-"), UInt8(ascii: "_"):
            true
        default:
            false
        }
    }
}
