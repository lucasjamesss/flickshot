import XCTest
@testable import Shared

final class FlickRuleTests: XCTestCase {
    private let taken = Date(timeIntervalSince1970: 1_000)
    private func verdict(held: TimeInterval, age: TimeInterval = 1) -> FlickRule.Verdict {
        let saved = taken.addingTimeInterval(held)
        return FlickRule().verdict(taken: taken, saved: saved, now: saved.addingTimeInterval(age))
    }

    func testQuickGoneMeansFlicked() {
        XCTAssertEqual(verdict(held: 0.8), .flicked)
        XCTAssertEqual(verdict(held: 3.9), .flicked)
        XCTAssertEqual(verdict(held: -0.4), .flicked, "dates can be rounded to whole seconds")
    }
    func testTimedOutMeansLeftAlone() {
        XCTAssertEqual(verdict(held: 4), .leftAlone)
        XCTAssertEqual(verdict(held: 5.3), .leftAlone)
        XCTAssertEqual(verdict(held: 5.3, age: 9_000), .leftAlone)
    }
    func testOldFlickIsNotSent() { XCTAssertEqual(verdict(held: 1, age: 121), .tooOld) }
}

final class PairingTests: XCTestCase {
    func testLinkRoundTrip() {
        for _ in 0..<200 {
            let p = Pairing()
            XCTAssertEqual(Pairing(url: p.url), p)
        }
    }
    func testBadLinks() {
        for text in ["flickshot://pair", "flickshot://pair?key=abc", "https://pair?key=\(Pairing().url.query!)",
                     "flickshot://other?key=AAAA"] {
            XCTAssertNil(Pairing(url: URL(string: text)!), text)
        }
    }
    func testKeysDiffer() {
        let a = Pairing(), b = Pairing()
        XCTAssertNotEqual(a.serviceID, b.serviceID)
        XCTAssertNotEqual(a.toMac, a.toPhone)
        XCTAssertEqual(a.serviceID, Pairing(secret: a.secret)!.serviceID)
    }
    func testStoreIsPrivate() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = PairingStore(folder: folder), p = Pairing()
        XCTAssertNil(store.load())
        try store.save(p); try store.save(p)
        XCTAssertEqual(store.load(), p)
        let mode = try FileManager.default.attributesOfItem(atPath: folder.appendingPathComponent("pairing").path)
        XCTAssertEqual(mode[.posixPermissions] as? Int, 0o600)
        store.clear()
        XCTAssertNil(store.load())
    }
}

final class MessageTests: XCTestCase {
    private let pairing = Pairing()
    private func shot(_ size: Int = 5_000, sent: Date = .now) -> Shot {
        Shot(info: .init(id: UUID(), taken: sent, saved: sent, sent: sent, format: "heic"),
             picture: Data((0..<size).map { _ in UInt8.random(in: 0...255) }))
    }

    func testShotRoundTrip() throws {
        let s = shot()
        XCTAssertEqual(try Shot(sealed: s.sealed(with: pairing.toMac), key: pairing.toMac), s)
    }
    func testWrongKeyOrChangedByteIsRefused() throws {
        var data = try shot().sealed(with: pairing.toMac)
        XCTAssertThrowsError(try Shot(sealed: data, key: Pairing().toMac))
        XCTAssertThrowsError(try Shot(sealed: data, key: pairing.toPhone))
        data[data.count / 2] ^= 1
        XCTAssertThrowsError(try Shot(sealed: data, key: pairing.toMac))
        XCTAssertThrowsError(try Shot(sealed: Data([1, 2]), key: pairing.toMac))
    }
    func testReceipt() throws {
        let id = UUID()
        XCTAssertEqual(try Receipt.open(Receipt.sealed(for: id, with: pairing.toPhone), key: pairing.toPhone), id)
    }
    func testFramesSurviveAnyCut() throws {
        let bodies = [Data(), Data([7]), Data(repeating: 9, count: 3_000)]
        let bytes = bodies.map(Wire.frame).reduce(Data(), +)
        for step in [1, 3, 5, 1_000, bytes.count] {
            var reader = FrameReader(), got: [Data] = [], at = 0
            while at < bytes.count { got += try reader.add(bytes[at..<min(at + step, bytes.count)]); at += step }
            XCTAssertEqual(got, bodies, "step \(step)")
        }
    }
    func testHugeFrameIsRefused() {
        var reader = FrameReader()
        XCTAssertThrowsError(try reader.add(Data([0xFF, 0xFF, 0xFF, 0xFF])))
    }
    func testReplayIsRefused() {
        var replay = ReplayGuard()
        let now = Date.now, s = shot(sent: now)
        XCTAssertEqual(replay.check(s.info, now: now), .new)
        XCTAssertEqual(replay.check(s.info, now: now.addingTimeInterval(5)), .repeated)
        XCTAssertEqual(replay.check(shot(sent: now.addingTimeInterval(-700)).info, now: now), .stale)
    }
}

final class FrameChannelTests: XCTestCase {
    /// A real transfer over two pairs of joined streams with a small buffer, as Bluetooth has.
    func testShotAndReceiptCrossTheChannel() throws {
        func pair() -> (InputStream, OutputStream) {
            var i: InputStream?, o: OutputStream?
            Stream.getBoundStreams(withBufferSize: 2_048, inputStream: &i, outputStream: &o)
            return (i!, o!)
        }
        let up = pair(), down = pair(), pairing = Pairing()
        let phone = FrameChannel(input: down.0, output: up.1), mac = FrameChannel(input: up.0, output: down.1)
        let shots = (0..<3).map { _ in
            Shot(info: .init(id: UUID(), taken: .now, saved: .now, sent: .now, format: "heic"), picture: Data(repeating: 5, count: 400_000))
        }
        var received: [Shot] = [], receipts: [UUID] = []
        let done = expectation(description: "receipts"), closed = expectation(description: "closed")
        mac.onFrame = { frame in
            let s = try! Shot(sealed: frame, key: pairing.toMac)
            received.append(s)
            mac.send(try! Receipt.sealed(for: s.info.id, with: pairing.toPhone))
        }
        phone.onFrame = { frame in
            receipts.append(try! Receipt.open(frame, key: pairing.toPhone))
            if receipts.count == shots.count { done.fulfill() }
        }
        for s in shots { phone.send(try s.sealed(with: pairing.toMac)) }
        wait(for: [done], timeout: 20)
        XCTAssertEqual(received, shots)
        XCTAssertEqual(receipts, shots.map(\.info.id))
        mac.onClose = { closed.fulfill() }
        phone.close()
        wait(for: [closed], timeout: 5)
    }
}
