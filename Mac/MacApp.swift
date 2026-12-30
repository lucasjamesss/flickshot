import AppKit
import os
import ServiceManagement

let logger = Logger(subsystem: "flickshot", category: "mac")

/// The menu bar app: receives screenshots, stores them and shows them in the corner.
final class MacApp: NSObject, NSApplicationDelegate {
    private let store = PairingStore()
    private let shelf = ShotShelf(folder: URL.picturesDirectory.appendingPathComponent("Flickshot"))
    private let corner = Corner()
    private var model: PanelModel!
    private var panel: MenuPanel!
    private var receiver: Receiver!
    private var statusItem: NSStatusItem!
    private var activity: NSObjectProtocol?

    func applicationDidFinishLaunching(_ note: Notification) {
        // Without this macOS slows timers down and may quit an app that has no window.
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep, .automaticTerminationDisabled],
            reason: "Waiting for screenshots")

        let known = store.load()
        let pairing = known ?? Pairing()
        if known == nil { save(pairing) }
        model = PanelModel(pairing: pairing)
        model.shots = shelf.latest(3)
        model.onMore = { [weak self] in self?.showMenu() }
        model.onOpenFolder = { [weak self] in self?.openFolder() }
        model.onDone = { [weak self] in self?.panel.hide() }
        model.onNewCode = { [weak self] in self?.useNewCode() }
        panel = MenuPanel(model: model)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = .mark(size: 18, filled: false)
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePanel)
        statusItem.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])

        receiver = Receiver(pairing: pairing)
        receiver.onState = { [weak self] state in self?.show(state) }
        receiver.onShot = { [weak self] shot in self?.accept(shot) ?? false }
        receiver.start()
    }

    private func accept(_ shot: Shot) -> Bool {
        guard let file = shelf.keep(shot) else { return false }
        corner.show(file)
        model.shots = shelf.latest(3)
        slideTile()
        return true
    }

    private func show(_ state: Receiver.State) {
        logger.notice("state: \(state.text, privacy: .public)")
        if state == .connected { model.page = .home }
        model.state = state
        // A solid tile means connected, an outline means not.
        statusItem.button?.image = .mark(size: 18, filled: state == .connected)
    }

    /// The tile in the menu bar icon slides out of its phone once, as the screenshot just did.
    private func slideTile() {
        let steps = 14
        for step in 0...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(step) * 0.025) { [weak self] in
                guard let self else { return }
                let rest = 1 - CGFloat(step) / CGFloat(steps)
                self.statusItem.button?.image = .mark(size: 18, slide: 1 - rest * rest, filled: self.model.state == .connected || step < steps)
            }
        }
    }

    private func save(_ pairing: Pairing) {
        do { try store.save(pairing) } catch { logger.error("cannot save the pairing: \(error.localizedDescription, privacy: .public)") }
    }

    private func useNewCode() {
        let fresh = Pairing()
        save(fresh)
        receiver.use(fresh)
        model.pairing = fresh
    }

    private func openFolder() {
        try? FileManager.default.createDirectory(at: shelf.folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(shelf.folder)
    }

    private func showMenu() {
        let menu = NSMenu()
        let login = menu.addItem(withTitle: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(withTitle: "Quit Flickshot", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch { logger.error("login item: \(error.localizedDescription, privacy: .public)") }
    }

    @objc private func togglePanel() {
        guard let button = statusItem.button else { return }
        // A right click goes straight to the menu.
        if NSApp.currentEvent?.type == .rightMouseDown { panel.hide(); return showMenu() }
        if !panel.isVisible {
            model.shots = shelf.latest(3)
            model.page = .home
        }
        panel.toggle(under: button)
    }
}
