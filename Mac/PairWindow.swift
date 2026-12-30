import AppKit
import CoreImage.CIFilterBuiltins

final class PairWindow: NSWindow {
    var onNewCode: () -> Void = {}
    private let picture = NSImageView()
    private var link = ""

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 340, height: 440), styleMask: [.titled, .closable],
                   backing: .buffered, defer: false)
        title = "Pair iPhone"
        isReleasedWhenClosed = false
        picture.imageScaling = .scaleNone
        let text = NSTextField(wrappingLabelWithString:
            "Install Flickshot on your iPhone, then point its Camera at this code.\nAnyone with this code can send pictures to this Mac.")
        text.alignment = .center
        text.preferredMaxLayoutWidth = 280
        let copy = NSButton(title: "Copy Code", target: self, action: #selector(copyLink))
        let fresh = NSButton(title: "New Code", target: self, action: #selector(newCode))
        fresh.toolTip = "Unpairs every iPhone that uses the present code."
        let buttons = NSStackView(views: [copy, fresh])
        let stack = NSStackView(views: [picture, text, buttons])
        stack.orientation = .vertical
        stack.spacing = 18
        stack.edgeInsets = NSEdgeInsets(top: 24, left: 24, bottom: 24, right: 24)
        contentView = stack
    }

    func show(_ pairing: Pairing) {
        link = pairing.url.absoluteString
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(link.utf8)
        guard let code = filter.outputImage?.transformed(by: .init(scaleX: 7, y: 7)) else { return }
        let rep = NSCIImageRep(ciImage: code)
        let image = NSImage(size: rep.size)
        image.addRepresentation(rep)
        picture.image = image
    }

    @objc private func copyLink() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(link, forType: .string)
    }
    @objc private func newCode() { onNewCode() }
}
