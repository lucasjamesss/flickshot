import Photos
import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var model: PhoneModel
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            List {
                Section { status }
                if model.access == .authorized, model.isPaired {
                    Section("Last screenshots") { screenshots }
                    Section { timing } footer: {
                        Text("Raise this if a flick is not sent. Lower it if a screenshot you left alone is sent.")
                    }
                    Section { Button("Unpair this Mac", role: .destructive) { model.unpair() } }
                }
            }
            .navigationTitle("Flickshot")
        }
        .tint(.orange)
        .onChange(of: phase) { if phase == .active { model.refresh() } }
        .alert("Pair with this Mac?", isPresented: Binding(get: { model.offered != nil }, set: { if !$0 { model.offered = nil } })) {
            Button("Pair") { model.acceptOffer() }
            Button("Cancel", role: .cancel) { model.offered = nil }
        } message: {
            Text("Screenshots you flick away will be sent to the Mac that shows this code.")
        }
    }

    @ViewBuilder private var status: some View {
        if model.access != .authorized {
            Label("Allow all photos", systemImage: "photo.on.rectangle").font(.headline)
            Text("Flickshot reads your screenshots to see which ones you flicked. Choose “Allow Full Access”.")
                .foregroundStyle(.secondary)
            if model.access == .notDetermined {
                Button("Allow photos") { model.askForPhotos() }
            } else {
                Button("Open Settings") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
            }
        } else if !model.isPaired {
            Label("Pair your Mac", systemImage: "qrcode.viewfinder").font(.headline)
            Text("Open Flickshot on your Mac and point your iPhone’s Camera at the code.").foregroundStyle(.secondary)
            PasteButton(payloadType: String.self) { texts in
                DispatchQueue.main.async { texts.first.flatMap { URL(string: $0) }.map(model.offer) }
            }
        } else {
            switch model.state {
            case .connected:
                Label("Connected to your Mac", systemImage: "checkmark.circle.fill").font(.headline).foregroundStyle(.green)
                Text("Take a screenshot and flick its thumbnail off the screen. Leave Flickshot open in the background.")
                    .foregroundStyle(.secondary)
            case .searching:
                Label("Looking for your Mac", systemImage: "antenna.radiowaves.left.and.right").font(.headline)
            case .bluetoothOff:
                Label("Bluetooth is off", systemImage: "exclamationmark.triangle").font(.headline)
            case .notAllowed:
                Label("Bluetooth is not allowed", systemImage: "exclamationmark.triangle").font(.headline)
                Button("Open Settings") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
            }
        }
    }

    @ViewBuilder private var screenshots: some View {
        if model.recent.isEmpty { Text("None in the last week").foregroundStyle(.secondary) }
        ForEach(model.recent) { seen in
            HStack(spacing: 14) {
                Miniature(asset: seen.asset)
                VStack(alignment: .leading) {
                    Text(model.delivered.contains(seen.id) ? "Sent" : seen.flicked ? "Flicked" : "Left alone")
                        .foregroundStyle(model.delivered.contains(seen.id) ? .green : .primary)
                    Text("Popup was up for \(max(0, seen.held), format: .number.precision(.fractionLength(1))) s")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var timing: some View {
        Stepper(value: $model.limit, in: 1...10, step: 0.5) {
            Text("A flick is under \(model.limit, format: .number.precision(.fractionLength(1))) s")
        }
    }
}

private struct Miniature: View {
    let asset: PHAsset
    @State private var image: UIImage?

    var body: some View {
        RoundedRectangle(cornerRadius: 6).fill(.quaternary)
            .overlay { if let image { Image(uiImage: image).resizable().scaledToFill() } }
            .frame(width: 34, height: 60)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .onAppear {
                PHImageManager.default().requestImage(for: asset, targetSize: .init(width: 102, height: 180),
                                                      contentMode: .aspectFill, options: nil) { result, _ in
                    if let result { image = result }
                }
            }
    }
}
