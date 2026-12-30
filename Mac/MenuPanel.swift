import AppKit
import SwiftUI

/// The floating window that holds the panel. It hangs under the menu bar icon and closes on a click elsewhere.
final class MenuPanel: NSPanel {
    private var outsideClicks: Any?
    private var hiddenAt = Date.distantPast
    private var sizeWatch: NSObjectProtocol?
    private weak var anchor: NSStatusBarButton?
    private let host: NSHostingView<PanelView>

    init(model: PanelModel) {
        host = NSHostingView(rootView: PanelView(model: model))
        super.init(contentRect: NSRect(x: 0, y: 0, width: PanelView.width, height: 300),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        level = .popUpMenu
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]

        let glass = NSVisualEffectView()
        glass.material = .popover
        glass.state = .active
        glass.wantsLayer = true
        glass.layer?.cornerRadius = 13
        glass.layer?.cornerCurve = .continuous
        glass.layer?.masksToBounds = true
        host.translatesAutoresizingMaskIntoConstraints = false
        glass.addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: glass.leadingAnchor), host.trailingAnchor.constraint(equalTo: glass.trailingAnchor),
            host.topAnchor.constraint(equalTo: glass.topAnchor), host.bottomAnchor.constraint(equalTo: glass.bottomAnchor),
        ])
        contentView = glass
        host.postsFrameChangedNotifications = true
        sizeWatch = NotificationCenter.default.addObserver(forName: NSView.frameDidChangeNotification, object: host, queue: .main) {
            [weak self] _ in self?.place()
        }
    }

    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { hide() }

    func toggle(under button: NSStatusBarButton) {
        if isVisible { return hide() }
        // The click on the icon can also count as a click elsewhere, which has just closed the panel.
        guard Date.now.timeIntervalSince(hiddenAt) > 0.25 else { return }
        show(under: button)
    }

    func show(under button: NSStatusBarButton) {
        anchor = button
        host.layoutSubtreeIfNeeded()
        setContentSize(host.fittingSize)
        place()
        alphaValue = 0
        makeKeyAndOrderFront(nil)
        button.highlight(true)
        NSAnimationContext.runAnimationGroup { $0.duration = 0.14; animator().alphaValue = 1 }
        if outsideClicks == nil {
            outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in self?.hide() }
        }
    }

    func hide() {
        hiddenAt = .now
        orderOut(nil)
        anchor?.highlight(false)
        outsideClicks.map(NSEvent.removeMonitor)
        outsideClicks = nil
    }

    private func place() {
        guard let anchor, let window = anchor.window, let screen = window.screen ?? NSScreen.main else { return }
        let icon = window.convertToScreen(anchor.convert(anchor.bounds, to: nil))
        let x = min(max(icon.midX - frame.width / 2, screen.visibleFrame.minX + 8), screen.visibleFrame.maxX - frame.width - 8)
        setFrameTopLeftPoint(NSPoint(x: x, y: icon.minY - 6))
        invalidateShadow()
    }
}
