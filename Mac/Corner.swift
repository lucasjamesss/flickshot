import AppKit

/// Shows screenshots in the bottom right corner, the way macOS shows its own.
final class Corner {
    /// The largest size of a thumbnail.
    static let box = CGSize(width: 220, height: 240)
    private static let most = 3
    /// Distance to the edges of the screen, and the room the shadow needs around the thumbnail.
    private static let gap: CGFloat = 16, room: CGFloat = 24

    private struct Card { let file: URL, panel: NSPanel, height: CGFloat }
    private var cards: [Card] = []   // newest first, newest at the bottom
    private var observer: NSObjectProtocol?

    init() {
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
                self?.arrange(animated: false)
            }
    }

    func show(_ file: URL, _ preview: NSImage) {
        guard preview.size.width > 0, preview.size.height > 0 else { return }
        let scale = min(Self.box.width / preview.size.width, Self.box.height / preview.size.height)
        let size = NSSize(width: max(60, preview.size.width * scale), height: max(60, preview.size.height * scale))

        // The window reaches the edge of the screen and never moves for the slide-in; only a layer inside it does.
        // The graphics chip moves layers by itself, so nothing this app is busy with can make it stutter.
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: Self.room + size.width + Self.gap, height: size.height + 2 * Self.room),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false

        let slider = NSView(frame: NSRect(origin: .zero, size: panel.frame.size))
        slider.wantsLayer = true
        let holder = NSView(frame: NSRect(origin: NSPoint(x: Self.room, y: Self.room), size: size))
        holder.wantsLayer = true
        holder.shadow = NSShadow()   // makes AppKit leave the layer's shadow alone
        holder.layer?.shadowColor = .black
        holder.layer?.shadowOpacity = 0.35
        holder.layer?.shadowRadius = 9
        holder.layer?.shadowOffset = CGSize(width: 0, height: -3)
        holder.layer?.shadowPath = CGPath(roundedRect: CGRect(origin: .zero, size: size), cornerWidth: 10, cornerHeight: 10, transform: nil)
        let view = Thumbnail(file: file, image: preview, size: size)
        view.onClose = { [weak self] in self?.remove(file) }
        holder.addSubview(view)
        slider.addSubview(holder)
        panel.contentView = NSView(frame: slider.frame)
        panel.contentView?.wantsLayer = true
        panel.contentView?.addSubview(slider)

        cards.insert(Card(file: file, panel: panel, height: size.height), at: 0)
        while cards.count > Self.most { cards.removeLast().panel.orderOut(nil) }
        arrange(animated: true)
        panel.orderFrontRegardless()

        let slide = CASpringAnimation(keyPath: "transform.translation.x")
        slide.fromValue = size.width + Self.room + Self.gap
        slide.toValue = 0
        slide.stiffness = 260
        slide.damping = 27
        slide.duration = slide.settlingDuration
        slider.layer?.add(slide, forKey: "slide")
    }

    func remove(_ file: URL) {
        guard let index = cards.firstIndex(where: { $0.file == file }) else { return }
        cards.remove(at: index).panel.orderOut(nil)
        arrange(animated: true)
    }

    private func arrange(animated: Bool) {
        guard let area = NSScreen.screens.first?.visibleFrame else { return }
        var y = area.minY + Self.gap
        for card in cards {
            let place = NSRect(origin: NSPoint(x: area.maxX - card.panel.frame.width, y: y - Self.room), size: card.panel.frame.size)
            if animated, card.panel.isVisible {
                NSAnimationContext.runAnimationGroup { $0.duration = 0.2; card.panel.animator().setFrame(place, display: false) }
            } else {
                card.panel.setFrame(place, display: false)
            }
            y += card.height + 10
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
        layerContentsRedrawPolicy = .onSetNeedsDisplay   // drawn once, then only moved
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
