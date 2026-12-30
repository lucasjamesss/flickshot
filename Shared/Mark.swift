import CoreGraphics

/// The Flickshot mark: a phone, and the screenshot tile leaving it at the bottom left.
/// The app icons and the menu bar icon are all drawn from this one description, on a square of 100 by 100.
public enum Mark {
    static let phone = CGRect(x: 32, y: 8, width: 48, height: 84)
    static let tile = CGRect(x: 14, y: 20, width: 30, height: 40)
    static let line: CGFloat = 7.5

    /// - slide: how far the tile has left the phone; 1 is its usual place, 0 is inside the phone.
    /// - filled: a solid tile, or only its outline.
    public static func draw(in context: CGContext, box: CGRect, color: CGColor, slide: CGFloat = 1, filled: Bool = true) {
        let unit = min(box.width, box.height) / 100
        context.saveGState()
        context.translateBy(x: box.midX - 50 * unit, y: box.midY - 50 * unit)
        context.scaleBy(x: unit, y: unit)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.setStrokeColor(color)
        context.setFillColor(color)
        context.setLineWidth(line)
        context.addPath(CGPath(roundedRect: phone, cornerWidth: 14, cornerHeight: 14, transform: nil))
        context.strokePath()

        let tile = tile.offsetBy(dx: (1 - slide) * 27, dy: 0)
        // Clears a gap around the tile, so that it stands free of the phone's edge.
        context.setBlendMode(.clear)
        context.addPath(CGPath(roundedRect: tile.insetBy(dx: -6, dy: -6), cornerWidth: 13, cornerHeight: 13, transform: nil))
        context.fillPath()
        context.setBlendMode(.normal)
        if filled {
            context.addPath(CGPath(roundedRect: tile, cornerWidth: 7, cornerHeight: 7, transform: nil))
            context.fillPath()
        } else {
            let half = line / 2
            context.addPath(CGPath(roundedRect: tile.insetBy(dx: half, dy: half), cornerWidth: 4, cornerHeight: 4, transform: nil))
            context.strokePath()
        }
        context.endTransparencyLayer()
        context.restoreGState()
    }
}
