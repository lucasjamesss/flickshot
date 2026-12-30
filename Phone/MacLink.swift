import CoreBluetooth
import UIKit

/// The iPhone's side of the Bluetooth link. It stays connected in the background and finds the Mac again by itself.
final class MacLink: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    enum State { case searching, connected, bluetoothOff, notAllowed }

    private static let beaconID = CBUUID(string: "F11C0001-5C07-4B1E-9A53-0A4C6D3E8B71")

    var onState: (State) -> Void = { _ in }
    /// The Mac's regular sign of life, which also wakes the app in the background.
    var onBeacon: () -> Void = {}
    var onDelivered: (String) -> Void = { _ in }

    private var central: CBCentralManager?
    private var pairing: Pairing?
    private var mac: CBPeripheral?
    private var psm: CBL2CAPPSM?
    private var channel: FrameChannel?
    private var opening = false
    private var waiting: [Flick] = []
    /// Shots already written to the open channel; the others still have to be.
    private var written: Set<UUID> = []
    /// Closes a channel on which nothing was confirmed for this long, so the shots can go again.
    private static let patience: TimeInterval = 40
    private var watchdog: Timer?
    private var knownMac: UUID? {
        get { UserDefaults.standard.string(forKey: "mac").flatMap(UUID.init) }
        set { UserDefaults.standard.set(newValue?.uuidString, forKey: "mac") }
    }
    private var serviceID: CBUUID? { pairing.map { CBUUID(nsuuid: $0.serviceID) } }

    func start(_ pairing: Pairing) {
        if self.pairing != nil, self.pairing != pairing { stop() }
        self.pairing = pairing
        if let central { centralManagerDidUpdateState(central) }
        else {
            central = CBCentralManager(delegate: self, queue: .main,
                                       options: [CBCentralManagerOptionRestoreIdentifierKey: "flickshot"])
        }
    }

    func stop() {
        pairing = nil
        waiting = []
        knownMac = nil
        central?.stopScan()
        let old = mac
        reset()
        mac = nil
        if let old { central?.cancelPeripheralConnection(old) }
        onState(.searching)
    }

    func send(_ flick: Flick) {
        waiting.append(flick)
        flush()
    }

    private func flush() {
        waiting.removeAll { Date.now.timeIntervalSince($0.shot.info.sent) > 120 }
        if channel != nil { return write() }
        // Opened before there is anything to send, because opening takes time too.
        guard let mac, mac.state == .connected, let psm, !opening else { return }
        opening = true
        mac.openL2CAPChannel(psm)
    }

    /// Puts every shot that is not on its way yet into the open channel.
    private func write() {
        guard let channel, let pairing else { return }
        for flick in waiting where !written.contains(flick.shot.info.id) {
            guard let data = try? flick.shot.sealed(with: pairing.toMac) else { continue }
            written.insert(flick.shot.info.id)
            channel.send(data)
            expectReceipt()
        }
    }

    private func expectReceipt() {
        watchdog?.invalidate()
        watchdog = Timer.scheduledTimer(withTimeInterval: Self.patience, repeats: false) { [weak self] _ in
            logger.error("no receipt in time; starting a new channel")
            self?.channel?.close()
        }
    }

    private func reset() {
        psm = nil
        opening = false
        channel?.close()
    }

    /// Goes back to the Mac used last. If that fails, looks for one that offers our service.
    private func find() {
        guard let central, central.state == .poweredOn, let serviceID else { return }
        if let near = central.retrieveConnectedPeripherals(withServices: [serviceID]).first
            ?? knownMac.flatMap({ central.retrievePeripherals(withIdentifiers: [$0]).first }) {
            connect(near)
        } else {
            central.scanForPeripherals(withServices: [serviceID])
        }
    }

    private func connect(_ peripheral: CBPeripheral) {
        mac = peripheral
        peripheral.delegate = self
        // Has no time limit: iOS completes it whenever the Mac comes into range.
        central?.connect(peripheral)
    }

    // MARK: CBCentralManagerDelegate

    func centralManager(_ central: CBCentralManager, willRestoreState state: [String: Any]) {
        if let restored = (state[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral])?.first {
            mac = restored
            restored.delegate = self
        }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            onState(.searching)
            if let mac, mac.state == .connected { centralManager(central, didConnect: mac) } else { find() }
        case .unauthorized: onState(.notAllowed)
        case .poweredOff: reset(); onState(.bluetoothOff)
        default: break
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi: NSNumber) {
        central.stopScan()
        if peripheral == mac, peripheral.state == .connected { return centralManager(central, didConnect: peripheral) }
        if let mac, mac != peripheral { central.cancelPeripheralConnection(mac) }
        connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard let serviceID else { return central.cancelPeripheralConnection(peripheral) }
        peripheral.discoverServices([serviceID])
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        guard peripheral == mac else { return }
        reset()
        onState(.searching)
        find()
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.find() }
    }

    // MARK: CBPeripheralDelegate

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let service = peripheral.services?.first(where: { $0.uuid == serviceID }) else {
            // The Mac is near but Flickshot is not running there. Stay connected, because then iOS reports at once when
            // it starts. Searching goes on as well, in case this is the wrong Mac.
            if let serviceID { central?.scanForPeripherals(withServices: [serviceID]) }
            return
        }
        central?.stopScan()
        peripheral.discoverCharacteristics([Self.beaconID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let beacon = service.characteristics?.first(where: { $0.uuid == Self.beaconID }) else { return }
        knownMac = peripheral.identifier
        peripheral.setNotifyValue(true, for: beacon)
        peripheral.readValue(for: beacon)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
        guard error == nil, let value = c.value, value.count == 2 else { return }
        let first = psm == nil
        psm = value.reduce(0) { $0 << 8 | CBL2CAPPSM($1) }
        if first { onState(.connected) }
        onBeacon()
        flush()
    }

    func peripheral(_ peripheral: CBPeripheral, didModifyServices invalidated: [CBService]) {
        guard let serviceID else { return }
        // The list names only services that went away. Without a beacon any change can mean that ours came back.
        guard psm == nil || invalidated.contains(where: { $0.uuid == serviceID }) else { return }
        reset()
        onState(.searching)
        peripheral.discoverServices([serviceID])
    }

    func peripheral(_ peripheral: CBPeripheral, didOpen opened: CBL2CAPChannel?, error: Error?) {
        opening = false
        guard let opened, let input = opened.inputStream, let output = opened.outputStream, let pairing else {
            logger.error("channel: \(error?.localizedDescription ?? "none", privacy: .public)")
            return   // the next beacon tries again
        }
        let frames = FrameChannel(input: input, output: output, owner: opened)
        channel = frames
        frames.onClose = { [weak self, weak frames] in
            // Anything without a receipt goes again with the next beacon.
            guard let self, self.channel === frames else { return }
            self.channel = nil
            self.written = []
            self.watchdog?.invalidate()
        }
        frames.onFrame = { [weak self] data in
            guard let self, let id = try? Receipt.open(data, key: pairing.toPhone),
                  let index = self.waiting.firstIndex(where: { $0.shot.info.id == id }) else { return }
            let done = self.waiting.remove(at: index)
            logger.notice("delivered in \(Date.now.timeIntervalSince(done.shot.info.sent), format: .fixed(precision: 1)) s")
            self.onDelivered(done.assetID)
            if self.waiting.isEmpty { self.watchdog?.invalidate() } else { self.expectReceipt() }
        }
        write()
    }
}
