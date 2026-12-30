import CryptoKit
import Foundation

/// One secret shared by one Mac and its iPhones. The Mac makes it and shows it as a QR code.
///
/// The Bluetooth service ID is worked out from the secret, so an iPhone only ever finds its own Mac.
public struct Pairing: Equatable {
    public static let scheme = "flickshot"
    public let secret: Data

    public init() {
        secret = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
    }

    public init?(secret: Data) {
        guard secret.count == 32 else { return nil }
        self.secret = secret
    }

    /// Reads "flickshot://pair?key=…".
    public init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme, url.host == "pair",
              let text = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "key" })?.value else { return nil }
        var base64 = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        guard let data = Data(base64Encoded: base64) else { return nil }
        self.init(secret: data)
    }

    public var url: URL {
        let text = secret.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return URL(string: "\(Self.scheme)://pair?key=\(text)")!
    }

    public var serviceID: UUID {
        let b = derive("service", bytes: 16).withUnsafeBytes { [UInt8]($0) }
        return UUID(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7],
                           b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]))
    }

    /// Each direction has its own key, so a message can never be played back to its sender.
    public var toMac: SymmetricKey { derive("to-mac", bytes: 32) }
    public var toPhone: SymmetricKey { derive("to-phone", bytes: 32) }

    private func derive(_ purpose: String, bytes: Int) -> SymmetricKey {
        HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: secret), salt: Data("flickshot-1".utf8),
                               info: Data(purpose.utf8), outputByteCount: bytes)
    }
}

/// Keeps the pairing in a file that only this app and user can read.
public struct PairingStore {
    private let file: URL

    public init(folder: URL? = nil) {
        let base = folder ?? URL.applicationSupportDirectory.appendingPathComponent("Flickshot")
        file = base.appendingPathComponent("pairing")
    }

    public func load() -> Pairing? {
        (try? Data(contentsOf: file)).flatMap(Pairing.init(secret:))
    }

    public func save(_ pairing: Pairing) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
                               attributes: [.posixPermissions: 0o700])
        #if os(iOS)
        // Readable after the first unlock, because the app also runs while the phone is locked.
        try pairing.secret.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try pairing.secret.write(to: file, options: .atomic)
        #endif
        try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }

    public func clear() {
        try? FileManager.default.removeItem(at: file)
    }
}
