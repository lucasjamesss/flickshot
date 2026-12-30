import AppKit

/// What the panel shows, and what its buttons do.
final class PanelModel: ObservableObject {
    enum Page { case home, pair }

    @Published var page = Page.home
    @Published var state = Receiver.State.waiting
    @Published var shots: [URL] = []
    @Published var pairing: Pairing

    var onNewCode: () -> Void = {}
    var onOpenFolder: () -> Void = {}
    /// Opens the menu with the rarely used commands.
    var onMore: () -> Void = {}
    /// Closes the panel.
    var onDone: () -> Void = {}

    init(pairing: Pairing) { self.pairing = pairing }

    func copyCode() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(pairing.url.absoluteString, forType: .string)
    }
}
