import CoreImage.CIFilterBuiltins
import SwiftUI

/// The panel under the menu bar icon. System greys only, so it suits a light and a dark Mac.
struct PanelView: View {
    static let width: CGFloat = 248
    @ObservedObject var model: PanelModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Flickshot").font(.system(size: 13, weight: .semibold))
                Spacer()
                Text(model.state.text).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
            }
            switch model.page {
            case .home: home
            case .pair: pair
            }
            HStack(spacing: 4) {
                IconButton("qrcode", "Pair iPhone", isOn: model.page == .pair) { model.page = model.page == .pair ? .home : .pair }
                IconButton("folder", "Open folder") { model.onOpenFolder(); model.onDone() }
                Spacer()
                IconButton("ellipsis", "More") { model.onMore() }
            }
            .padding(.horizontal, -6)
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 9)
        .frame(width: Self.width)
    }

    @ViewBuilder private var home: some View {
        if model.shots.isEmpty {
            VStack(spacing: 12) {
                Text("Take a screenshot on your iPhone\nand swipe it away.")
                    .font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                if model.state != .connected { Button("Pair iPhone") { model.page = .pair }.buttonStyle(PillButton()) }
            }
            .frame(maxWidth: .infinity).padding(.vertical, 22)
        } else {
            HStack(alignment: .top, spacing: 10) {
                ForEach(model.shots, id: \.self) { DragPicture(file: $0, box: CGSize(width: 65, height: 139), onOpen: model.onDone) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var pair: some View {
        VStack(spacing: 12) {
            Image(nsImage: Self.code(for: model.pairing))
                .interpolation(.none).resizable().frame(width: 164, height: 164)
                .background(.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text("Install the iPhone app, then scan this\nwith the Camera. Keep it private.")
                .font(.system(size: 11)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                Button("Copy") { model.copyCode() }
                Button("New code") { model.onNewCode() }.help("Unpairs every iPhone that uses this code")
            }
            .buttonStyle(PillButton())
        }
        .frame(maxWidth: .infinity)
    }

    static func code(for pairing: Pairing) -> NSImage {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(pairing.url.absoluteString.utf8)
        // Enlarged in whole steps, so that the squares stay sharp, with the white edge that scanners need.
        guard let output = filter.outputImage?.transformed(by: .init(scaleX: 10, y: 10)),
              let image = CIContext().createCGImage(output.composited(over: CIImage(color: .white).cropped(to: output.extent.insetBy(dx: -20, dy: -20))),
                                                    from: output.extent.insetBy(dx: -20, dy: -20)) else { return NSImage() }
        return NSImage(cgImage: image, size: .zero)
    }
}

private struct IconButton: View {
    let symbol: String, name: String, isOn: Bool, action: () -> Void
    @State private var hovering = false

    init(_ symbol: String, _ name: String, isOn: Bool = false, action: @escaping () -> Void) {
        self.symbol = symbol; self.name = name; self.isOn = isOn; self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium))
                .foregroundStyle(isOn || hovering ? .primary : .secondary)
                .frame(width: 28, height: 24)
                .background(.primary.opacity(isOn ? 0.12 : hovering ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(name)
        .accessibilityLabel(name)
    }
}

private struct PillButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 11, weight: .medium)).padding(.horizontal, 11).padding(.vertical, 5)
            .background(.primary.opacity(configuration.isPressed ? 0.2 : 0.1), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

/// A stored screenshot that can be dragged out of the panel or clicked open.
private struct DragPicture: NSViewRepresentable {
    let file: URL
    let box: CGSize
    let onOpen: () -> Void

    func makeNSView(context: Context) -> Thumbnail {
        let image = ShotShelf.preview(of: file, height: box.height * 2) ?? NSImage(size: box)
        let size = image.size.width > 0 ? image.size : box
        let scale = min(box.width / size.width, box.height / size.height)
        let view = Thumbnail(file: file, image: image, size: NSSize(width: size.width * scale, height: size.height * scale),
                             corner: 7, hasCross: false)
        view.onOpen = onOpen
        return view
    }
    func updateNSView(_ view: Thumbnail, context: Context) {}
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: Thumbnail, context: Context) -> CGSize? { nsView.fixedSize }
}
