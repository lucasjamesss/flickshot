import AppKit

extension NSImage {
    /// The mark as a template, so macOS colours it to suit the menu bar.
    static func mark(size: CGFloat, slide: CGFloat = 1, filled: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { box in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            Mark.draw(in: context, box: box, color: .black, slide: slide, filled: filled)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Flickshot"
        return image
    }
}
