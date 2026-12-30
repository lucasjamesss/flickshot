import os
import Photos
import SwiftUI
import UIKit

let logger = Logger(subsystem: "flickshot", category: "phone")

/// Joins the two halves: the watcher finds flicked screenshots, the link carries them to the Mac.
final class PhoneModel: ObservableObject {
    @Published private(set) var isPaired: Bool
    @Published private(set) var state: MacLink.State = .searching
    @Published private(set) var access = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    @Published private(set) var recent: [ScreenshotWatcher.Seen] = []
    @Published private(set) var delivered: Set<String> = []
    /// A code that was scanned or pasted and still needs a yes.
    @Published var offered: Pairing?
    @Published var limit: Double {
        didSet {
            UserDefaults.standard.set(limit, forKey: "limit")
            watcher.rule.limit = limit
            refresh()
        }
    }

    private let store = PairingStore()
    private let link = MacLink()
    private let watcher: ScreenshotWatcher

    init() {
        let limit = UserDefaults.standard.object(forKey: "limit") as? Double ?? FlickRule.defaultLimit
        self.limit = limit
        watcher = ScreenshotWatcher(rule: FlickRule(limit: limit))
        // tools/install_phone.sh starts the app with the code of the Mac it was built on. Only a computer that this
        // iPhone trusts for development can pass arguments, so this needs no question. Links do ask first.
        let arguments = ProcessInfo.processInfo.arguments
        if let at = arguments.firstIndex(of: "--pair"), at + 1 < arguments.count,
           let given = URL(string: arguments[at + 1]).flatMap(Pairing.init(url:)), given != store.load() {
            try? store.save(given)
        }
        let pairing = store.load()
        isPaired = pairing != nil

        link.onState = { [weak self] in self?.state = $0 }
        link.onBeacon = { [weak self] in self?.watcher.look() }
        link.onDelivered = { [weak self] in self?.delivered.insert($0) }
        watcher.onFlick = { [weak self] flick in self?.link.send(flick) }
        watcher.onChange = { [weak self] in self?.refresh() }
        if let pairing { link.start(pairing) }
        if access == .authorized { watcher.start(); refresh() }
    }

    /// Called whenever the app comes to the front. Asks for photos by itself once a Mac is paired.
    func appear() {
        refresh()
        if isPaired, access == .notDetermined { askForPhotos() }
    }

    func refresh() {
        guard UIApplication.shared.applicationState != .background else { return }
        access = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        recent = watcher.recent()
    }

    func askForPhotos() {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
            DispatchQueue.main.async {
                self.access = status
                if status == .authorized { self.watcher.start(); self.refresh() }
            }
        }
    }

    func offer(_ url: URL) { offered = Pairing(url: url) }

    func acceptOffer() {
        guard let pairing = offered else { return }
        offered = nil
        do {
            try store.save(pairing)
            isPaired = true
            link.start(pairing)
            if PHPhotoLibrary.authorizationStatus(for: .readWrite) == .authorized { watcher.start() }
            appear()
        } catch { logger.error("cannot save the pairing: \(error.localizedDescription, privacy: .public)") }
    }

    func unpair() {
        link.stop()
        store.clear()
        isPaired = false
    }
}
