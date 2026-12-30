import AppKit

/// Shows screenshots in the bottom right corner, the way macOS shows its own.
final class Corner {
    private static let most = 3
    private var panels: [NSPanel] = []   // newest first, newest at the bottom
    private var observer: NSObjectProtocol?

    init() {
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
                self?.arrange()
            }
    }

    func show(_ file: URL) {
        guard let image = NSImage(contentsOf: file), image.size.width > 0, image.size.height > 0,
              let screen = NSScreen.screens.first else { return }
        let scale = min(220 / image.size.width, 240 / image.size.height)
        let size = NSSize(width: max(60, image.size.width * scale), height: max(60, image.size.height * scale))
        let panel = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        let view = Thumbnail(file: file, image: image, size: size)
        view.onClose = { [weak self, weak panel] in panel.map { self?.remove($0) } }
        panel.contentView = view
        panels.insert(panel, at: 0)
        while panels.count > Self.most { panels.removeLast().orderOut(nil) }

        // It flies in from the edge of the screen.
        panel.setFrameOrigin(NSPoint(x: screen.frame.maxX, y: screen.visibleFrame.minY + 16))
        panel.orderFrontRegardless()
        arrange(animated: true)
    }

    private func remove(_ panel: NSPanel) {
        panels.removeAll { $0 === panel }
        panel.orderOut(nil)
        arrange(animated: true)
    }

    private func arrange(animated: Bool = false) {
        guard let area = NSScreen.screens.first?.visibleFrame else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = animated ? 0.35 : 0
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1)
            var y = area.minY + 16
            for panel in panels {
                let frame = NSRect(origin: NSPoint(x: area.maxX - panel.frame.width - 16, y: y), size: panel.frame.size)
                panel.animator().setFrame(frame, display: true)
                y += frame.height + 10
            }
        }
    }
}

/// Drag it anywhere, click to open it, or close it with the cross.
final class Thumbnail: NSView, NSDraggingSource {
    var onClose: () -> Void = {}
    var onOpen: () -> Void = {}
    let fixedSize: NSSize
    private let file: URL, image: NSImage
    private let hasCross: Bool
    private let cross = NSButton()
    private var pressedAt: NSPoint?

    init(file: URL, image: NSImage, size: NSSize, corner: CGFloat = 10, hasCross: Bool = true) {
        self.file = file; self.image = image; self.hasCross = hasCross; fixedSize = size
        super.init(frame: NSRect(origin: .zero, size: size))
        wantsLayer = true
        layer?.cornerRadius = corner
        layer?.masksToBounds = true
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.gray.withAlphaComponent(0.35).cgColor
        toolTip = "Drag it anywhere. Click to open."
        cross.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: "Close")?
            .withSymbolConfiguration(.init(pointSize: 18, weight: .bold)
                .applying(.init(paletteColors: [.white, .black.withAlphaComponent(0.7)])))
        cross.isBordered = false
        cross.target = self
        cross.action = #selector(close)
        cross.frame = NSRect(x: 5, y: size.height - 29, width: 24, height: 24)
        cross.isHidden = true
        addSubview(cross)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways], owner: self))
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    @objc private func close() { onClose() }
    override func draw(_ dirty: NSRect) { image.draw(in: bounds) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseEntered(with event: NSEvent) { cross.isHidden = !hasCross }
    override func mouseExited(with event: NSEvent) { cross.isHidden = true }

    override func mouseDown(with event: NSEvent) { pressedAt = event.locationInWindow }
    override func mouseUp(with event: NSEvent) {
        if pressedAt != nil { NSWorkspace.shared.open(file); onOpen() }
        pressedAt = nil
    }
    override func mouseDragged(with event: NSEvent) {
        guard let start = pressedAt,
              hypot(event.locationInWindow.x - start.x, event.locationInWindow.y - start.y) > 4 else { return }
        pressedAt = nil
        let item = NSDraggingItem(pasteboardWriter: file as NSURL)
        item.setDraggingFrame(bounds, contents: image)
        beginDraggingSession(with: [item], event: event, source: self)
    }

    /// In the corner the whole window fades; in the panel only this picture.
    private func fade(to alpha: CGFloat) {
        if hasCross { window?.alphaValue = alpha } else { alphaValue = alpha }
    }

    // Copy only, so a drop can never move the file away.
    func draggingSession(_ s: NSDraggingSession, sourceOperationMaskFor c: NSDraggingContext) -> NSDragOperation { .copy }
    func draggingSession(_ s: NSDraggingSession, willBeginAt p: NSPoint) { fade(to: 0.3) }
    func draggingSession(_ s: NSDraggingSession, endedAt p: NSPoint, operation: NSDragOperation) {
        fade(to: 1)
        if operation != [] { onClose() }
    }
}
