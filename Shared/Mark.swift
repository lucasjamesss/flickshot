import CoreGraphics

/// The Flickshot mark: an F. Its stem and top are the corner of a screen, its middle arm is the screenshot that lands there.
/// The app icons and the menu bar icon are all drawn from this one description, on a square of 100 by 100.
public enum Mark {
    static let line: CGFloat = 9
    static let tile = CGRect(x: 44, y: 35, width: 34, height: 25)

    /// - slide: 1 has the tile in its place, 0 has it still outside on the right.
    /// - filled: a solid tile, or only its outline.
    public static func draw(in context: CGContext, box: CGRect, color: CGColor, slide: CGFloat = 1, filled: Bool = true) {
        let unit = min(box.width, box.height) / 100
        context.saveGState()
        context.translateBy(x: box.midX - 50 * unit, y: box.midY - 50 * unit)
        context.scaleBy(x: unit, y: unit)
        context.setStrokeColor(color)
        context.setFillColor(color)
        context.setLineWidth(line)
        context.setLineCap(.round)

        let corner = CGMutablePath()
        corner.move(to: CGPoint(x: 25, y: 12))
        corner.addLine(to: CGPoint(x: 25, y: 66))
        corner.addArc(tangent1End: CGPoint(x: 25, y: 88), tangent2End: CGPoint(x: 47, y: 88), radius: 22)
        corner.addLine(to: CGPoint(x: 77, y: 88))
        context.addPath(corner)
        context.strokePath()

        let tile = tile.offsetBy(dx: (1 - slide) * 60, dy: 0)
        if filled {
            context.addPath(CGPath(roundedRect: tile, cornerWidth: 7.5, cornerHeight: 7.5, transform: nil))
            context.fillPath()
        } else {
            let thin: CGFloat = 6
            context.setLineWidth(thin)
            context.addPath(CGPath(roundedRect: tile.insetBy(dx: thin / 2, dy: thin / 2), cornerWidth: 5, cornerHeight: 5, transform: nil))
            context.strokePath()
        }
        context.restoreGState()
    }
}
