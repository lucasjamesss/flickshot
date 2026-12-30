import CryptoKit
import Foundation

/// A screenshot on its way to the Mac.
public struct Shot: Equatable {
    public struct Info: Codable, Equatable {
        public var id: UUID
        public var taken: Date
        /// When the thumbnail went away, which is the moment of the flick.
        public var saved: Date?
        public var sent: Date
        /// File ending of the picture data, such as "heic".
        public var format: String

        public init(id: UUID, taken: Date, saved: Date?, sent: Date, format: String) {
            self.id = id; self.taken = taken; self.saved = saved; self.sent = sent; self.format = format
        }
    }

    public var info: Info
    public var picture: Data

    public init(info: Info, picture: Data) {
        self.info = info; self.picture = picture
    }

    /// Info length (4 bytes), info as JSON, then the picture; all of it encrypted.
    public func sealed(with key: SymmetricKey) throws -> Data {
        let head = try JSONEncoder().encode(info)
        return try Wire.seal(UInt32(head.count).bytes + head + picture, with: key)
    }

    public init(sealed: Data, key: SymmetricKey) throws {
        let plain = try Wire.open(sealed, with: key)
        guard plain.count >= 4 else { throw Wire.Problem.malformed }
        let headEnd = 4 + Int(UInt32(bytes: plain.prefix(4)))
        guard plain.count > headEnd else { throw Wire.Problem.malformed }
        info = try JSONDecoder().decode(Info.self, from: plain[4..<headEnd])
        picture = Data(plain[headEnd...])
    }
}

/// The Mac's answer once a screenshot is safely stored.
public enum Receipt {
    public static func sealed(for id: UUID, with key: SymmetricKey) throws -> Data {
        try Wire.seal(Data(id.uuidString.utf8), with: key)
    }

    public static func open(_ data: Data, key: SymmetricKey) throws -> UUID {
        guard let id = UUID(uuidString: String(decoding: try Wire.open(data, with: key), as: UTF8.self)) else {
            throw Wire.Problem.malformed
        }
        return id
    }
}

public enum Wire {
    public enum Problem: Error { case malformed, tooLarge }

    /// Larger than any screenshot; stops a stranger from filling the Mac's memory.
    public static let largestFrame = 30_000_000

    static func seal(_ data: Data, with key: SymmetricKey) throws -> Data {
        try ChaChaPoly.seal(data, using: key).combined
    }

    static func open(_ data: Data, with key: SymmetricKey) throws -> Data {
        // Fresh copy, so that indexes start at zero.
        Data(try ChaChaPoly.open(ChaChaPoly.SealedBox(combined: data), using: key))
    }

    public static func frame(_ body: Data) -> Data { UInt32(body.count).bytes + body }
}

/// Cuts a stream of bytes back into the frames that were sent.
public struct FrameReader {
    private var buffer = Data()

    public init() {}

    public mutating func add(_ bytes: Data) throws -> [Data] {
        buffer.append(bytes)
        var frames: [Data] = []
        while buffer.count >= 4 {
            let length = Int(UInt32(bytes: buffer.prefix(4)))
            guard length <= Wire.largestFrame else { throw Wire.Problem.tooLarge }
            guard buffer.count >= 4 + length else { break }
            frames.append(Data(buffer.dropFirst(4).prefix(length)))
            buffer = Data(buffer.dropFirst(4 + length))
        }
        return frames
    }
}

/// Refuses a screenshot that was already shown or that is old, so a recorded transfer cannot be played again.
public struct ReplayGuard {
    private var seen: [UUID: Date] = [:]
    private let window: TimeInterval

    public init(window: TimeInterval = 600) { self.window = window }

    public enum Answer { case new, repeated, stale }

    public mutating func check(_ info: Shot.Info, now: Date) -> Answer {
        seen = seen.filter { now.timeIntervalSince($0.value) < window * 2 }
        guard abs(now.timeIntervalSince(info.sent)) < window else { return .stale }
        guard seen[info.id] == nil else { return .repeated }
        seen[info.id] = now
        return .new
    }

    /// Lets a screenshot be tried again after it could not be stored.
    public mutating func forget(_ id: UUID) { seen[id] = nil }
}

extension UInt32 {
    var bytes: Data { withUnsafeBytes(of: bigEndian) { Data($0) } }
    init(bytes: Data) { self = bytes.reduce(0) { $0 << 8 | UInt32($1) } }
}
