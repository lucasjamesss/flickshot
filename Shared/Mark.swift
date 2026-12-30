import CoreGraphics

/// The Flickshot mark: a paper plane leaving a phone.
///
/// It is built on one diagonal of 45 degrees through the phone's top right corner. The plane is mirrored across that diagonal,
/// both openings in the phone are equally long, and the back edges of the plane run parallel to the sides of the phone.
/// All icons are drawn from this one description. Lengths are measured from that corner, y upwards.
public enum Mark {
    static let width: CGFloat = 60, height: CGFloat = 84, corner: CGFloat = 15, line: CGFloat = 9
    static let opening: CGFloat = 36, wing: CGFloat = 48, nose: CGFloat = 9, slit: CGFloat = 3.2, rounding: CGFloat = 2.4

    /// - slide: 1 has the plane in its place, 0 has it still inside the phone.
    /// - filled: a solid plane, or only its outline.
    public static func draw(in context: CGContext, box: CGRect, color: CGColor, slide: CGFloat = 1, filled: Bool = true) {
        let across = width + line / 2 + nose, tall = height + line / 2 + nose
        let unit = min(box.width, box.height) / max(across, tall)
        context.saveGState()
        context.translateBy(x: box.midX + (across / 2 - nose) * unit, y: box.midY + (tall / 2 - nose) * unit)
        context.scaleBy(x: unit, y: unit)
        context.setStrokeColor(color)
        context.setFillColor(color)
        context.setLineCap(.round)
        context.setLineJoin(.round)

        let phone = CGMutablePath()
        phone.move(to: CGPoint(x: -opening, y: 0))
        phone.addArc(tangent1End: CGPoint(x: -width, y: 0), tangent2End: CGPoint(x: -width, y: -height), radius: corner)
        phone.addArc(tangent1End: CGPoint(x: -width, y: -height), tangent2End: CGPoint(x: 0, y: -height), radius: corner)
        phone.addArc(tangent1End: CGPoint(x: 0, y: -height), tangent2End: CGPoint(x: 0, y: 0), radius: corner)
        phone.addLine(to: CGPoint(x: 0, y: -opening))
        context.setLineWidth(line)
        context.addPath(phone)
        context.strokePath()

        // The plane flies along the diagonal and grows on the way.
        let size = 0.45 + 0.55 * slide, way = nose - 26 * (1 - slide)
        context.translateBy(x: way, y: way)
        context.scaleBy(x: size, y: size)
        let slope = tan(CGFloat.pi / 8), half = slit / CGFloat(2).squareRoot()
        let upper = [CGPoint(x: -half / (1 - slope), y: -half * slope / (1 - slope)), CGPoint(x: -wing, y: -wing * slope),
                     CGPoint(x: -wing * slope - half, y: -wing * slope)]
        let lower = upper.map { CGPoint(x: $0.y, y: $0.x) }
        if filled {
            context.setLineWidth(rounding)
            for side in [upper, lower] {
                context.addLines(between: side)
                context.closePath()
                context.drawPath(using: .fillStroke)
            }
        } else {
            context.setLineWidth(5)
            context.addLines(between: [.zero, upper[1], CGPoint(x: -wing * slope, y: -wing * slope), lower[1]])
            context.closePath()
            context.strokePath()
        }
        context.restoreGState()
    }
}
