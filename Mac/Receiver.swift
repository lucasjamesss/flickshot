import AppKit
import CoreBluetooth

/// The Mac's side of the Bluetooth link.
///
/// It offers one service with one value, the "beacon": the number of the channel on which screenshots are accepted.
/// The beacon is repeated every few seconds. That is what keeps the iPhone app awake in the background.
final class Receiver: NSObject, CBPeripheralManagerDelegate {
    enum State: Equatable {
        case waiting, connected, bluetoothOff, notAllowed, failed(String)

        var text: String {
            switch self {
            case .waiting: "Not connected"
            case .connected: "Connected"
            case .bluetoothOff: "Bluetooth is off"
            case .notAllowed: "Allow Bluetooth in Settings"
            case .failed(let why): "Bluetooth problem: \(why)"
            }
        }
    }

    static let beaconID = CBUUID(string: "F11C0001-5C07-4B1E-9A53-0A4C6D3E8B71")
    private static let beaconPause: TimeInterval = 4

    var onState: (State) -> Void = { _ in }
    /// Has to answer true once the screenshot is safely stored, or false if that failed.
    var onShot: (Shot, @escaping (Bool) -> Void) -> Void = { _, answer in answer(false) }
    private(set) var pairing: Pairing

    private var manager: CBPeripheralManager!
    private var beacon: CBMutableCharacteristic?
    private var psm: CBL2CAPPSM?
    private var channels: [ObjectIdentifier: FrameChannel] = [:]
    private var replay = ReplayGuard()
    private var timer: Timer?
    private var screenIsOn = true

    init(pairing: Pairing) { self.pairing = pairing }

    func start() {
        manager = CBPeripheralManager(delegate: self, queue: .main)
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.screenIsOn = false
        }
        center.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.screenIsOn = true
            self?.sendBeacon()
        }
        let timer = Timer(timeInterval: Self.beaconPause, repeats: true) { [weak self] _ in self?.sendBeacon() }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func use(_ fresh: Pairing) {
        pairing = fresh
        channels.values.forEach { $0.close() }
        if psm != nil { offerService() }
    }

    private func sendBeacon() {
        guard screenIsOn, let beacon, let psm, !(beacon.subscribedCentrals ?? []).isEmpty else { return }
        _ = manager.updateValue(psm.data, for: beacon, onSubscribedCentrals: nil)
    }

    private func offerService() {
        manager.stopAdvertising()
        manager.removeAllServices()
        let beacon = CBMutableCharacteristic(type: Self.beaconID, properties: [.read, .notify], value: nil,
                                             permissions: .readable)
        let service = CBMutableService(type: CBUUID(nsuuid: pairing.serviceID), primary: true)
        service.characteristics = [beacon]
        self.beacon = beacon
        manager.add(service)
        onState(.waiting)
    }

    // MARK: CBPeripheralManagerDelegate

    func peripheralManagerDidUpdateState(_ manager: CBPeripheralManager) {
        switch manager.state {
        case .poweredOn: manager.publishL2CAPChannel(withEncryption: false)   // screenshots are encrypted by Flickshot itself
        case .unauthorized: onState(.notAllowed)
        case .poweredOff:
            psm = nil
            channels.values.forEach { $0.close() }
            onState(.bluetoothOff)
        default: break
        }
    }

    func peripheralManager(_ manager: CBPeripheralManager, didPublishL2CAPChannel psm: CBL2CAPPSM, error: Error?) {
        if let error { return onState(.failed(error.localizedDescription)) }
        self.psm = psm
        offerService()
    }

    func peripheralManager(_ manager: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        if let error { return onState(.failed(error.localizedDescription)) }
        manager.startAdvertising([CBAdvertisementDataServiceUUIDsKey: [service.uuid]])
    }

    func peripheralManagerDidStartAdvertising(_ manager: CBPeripheralManager, error: Error?) {
        if let error { onState(.failed(error.localizedDescription)) } else { logger.notice("advertising") }
    }

    func peripheralManager(_ manager: CBPeripheralManager, didReceiveRead request: CBATTRequest) {
        guard request.characteristic.uuid == Self.beaconID, let psm else {
            return manager.respond(to: request, withResult: .attributeNotFound)
        }
        request.value = psm.data
        manager.respond(to: request, withResult: .success)
    }

    func peripheralManager(_ manager: CBPeripheralManager, central: CBCentral, didSubscribeTo c: CBCharacteristic) {
        // Without this a background app on the iPhone gets a slow connection, and a picture takes many seconds.
        manager.setDesiredConnectionLatency(.low, for: central)
        onState(.connected)
        sendBeacon()
    }

    func peripheralManager(_ manager: CBPeripheralManager, central: CBCentral, didUnsubscribeFrom c: CBCharacteristic) {
        if (beacon?.subscribedCentrals ?? []).isEmpty { onState(.waiting) }
    }

    func peripheralManager(_ manager: CBPeripheralManager, didOpen channel: CBL2CAPChannel?, error: Error?) {
        guard let channel, let input = channel.inputStream, let output = channel.outputStream else {
            return logger.error("channel: \(error?.localizedDescription ?? "none", privacy: .public)")
        }
        let frames = FrameChannel(input: input, output: output, owner: channel)
        let id = ObjectIdentifier(frames)
        channels[id] = frames
        frames.onClose = { [weak self] in self?.channels[id] = nil }
        frames.onFrame = { [weak self, weak frames] data in
            guard let self, let frames else { return }
            self.receive(data, on: frames)
        }
    }

    private func receive(_ data: Data, on channel: FrameChannel) {
        guard let shot = try? Shot(sealed: data, key: pairing.toMac) else {
            logger.error("refused a message that is not from the paired iPhone")
            return channel.close()
        }
        switch replay.check(shot.info, now: .now) {
        case .stale: return logger.error("refused an old message")
        case .repeated: confirm(shot, on: channel)   // the receipt got lost, so send it again
        case .new:
            let sent = Date.now.timeIntervalSince(shot.info.sent), flicked = Date.now.timeIntervalSince(shot.info.saved ?? shot.info.sent)
            logger.notice("""
                received \(shot.picture.count) bytes, \(sent, format: .fixed(precision: 1)) s after sending, \
                \(flicked, format: .fixed(precision: 1)) s after the flick
                """)
            onShot(shot) { [weak self, weak channel] stored in
                guard let self else { return }
                if stored { channel.map { self.confirm(shot, on: $0) } } else { self.replay.forget(shot.info.id) }
            }
        }
    }

    private func confirm(_ shot: Shot, on channel: FrameChannel) {
        if let receipt = try? Receipt.sealed(for: shot.info.id, with: pairing.toPhone) { channel.send(receipt) }
    }
}

private extension CBL2CAPPSM {
    var data: Data { withUnsafeBytes(of: bigEndian) { Data($0) } }
}
