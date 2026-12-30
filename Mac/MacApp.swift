import AppKit
import os
import ServiceManagement

let logger = Logger(subsystem: "flickshot", category: "mac")

/// The menu bar app: receives screenshots, stores them and shows them in the corner.
final class MacApp: NSObject, NSApplicationDelegate {
    private let store = PairingStore()
    private let shelf = ShotShelf(folder: URL.picturesDirectory.appendingPathComponent("Flickshot"))
    private let corner = Corner()
    private var receiver: Receiver!
    private var pairWindow: PairWindow?
    private var statusItem: NSStatusItem!
    private var activity: NSObjectProtocol?
    private let stateItem = NSMenuItem(title: "Starting…", action: nil, keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")

    func applicationDidFinishLaunching(_ note: Notification) {
        // Without this macOS slows timers down and may quit an app that has no window.
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep, .automaticTerminationDisabled],
            reason: "Waiting for screenshots")
        buildMenu()

        let known = store.load()
        let pairing = known ?? Pairing()
        if known == nil { save(pairing) }
        receiver = Receiver(pairing: pairing)
        receiver.onState = { [weak self] state in self?.show(state) }
        receiver.onShot = { [weak self] shot in
            guard let self, let file = self.shelf.keep(shot) else { return false }
            self.corner.show(file)
            return true
        }
        receiver.start()
        if known == nil { pair() }
    }

    private func save(_ pairing: Pairing) {
        do { try store.save(pairing) } catch { logger.error("cannot save the pairing: \(error.localizedDescription, privacy: .public)") }
    }

    private func buildMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "iphone.and.arrow.forward", accessibilityDescription: "Flickshot")
        let menu = NSMenu()
        menu.addItem(stateItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Show Last Screenshot", action: #selector(showLast), keyEquivalent: "")
        menu.addItem(withTitle: "Open Folder", action: #selector(openFolder), keyEquivalent: "")
        menu.addItem(withTitle: "Pair iPhone…", action: #selector(pair), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(loginItem)
        menu.addItem(withTitle: "Quit Flickshot", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        for item in menu.items where item !== stateItem && item.action != #selector(NSApplication.terminate(_:)) {
            item.target = self
        }
        statusItem.menu = menu
        refreshLogin()
    }

    private func show(_ state: Receiver.State) {
        logger.notice("state: \(state.text, privacy: .public)")
        stateItem.title = state.text
        statusItem.button?.appearsDisabled = state != .connected
        if state == .connected { pairWindow?.close() }
    }

    @objc private func showLast() { shelf.newest.map(corner.show) }
    @objc private func openFolder() {
        try? FileManager.default.createDirectory(at: shelf.folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(shelf.folder)
    }

    @objc private func pair() {
        let window = pairWindow ?? PairWindow()
        window.onNewCode = { [weak self, weak window] in
            guard let self else { return }
            let fresh = Pairing()
            self.save(fresh)
            self.receiver.use(fresh)
            window?.show(fresh)
        }
        pairWindow = window
        window.show(receiver.pairing)
        NSApp.activate()
        window.center()
        window.makeKeyAndOrderFront(nil)
    }

    private func refreshLogin() { loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off }
    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch { logger.error("login item: \(error.localizedDescription, privacy: .public)") }
        refreshLogin()
    }
}
