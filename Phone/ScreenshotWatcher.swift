import ImageIO
import Photos
import UIKit
import UniformTypeIdentifiers

/// A screenshot that was flicked away and has to go to the Mac.
struct Flick {
    let assetID: String
    let shot: Shot
}

/// Finds new screenshots in Photos and decides with `FlickRule` which ones were flicked.
final class ScreenshotWatcher: NSObject, PHPhotoLibraryChangeObserver {
    struct Seen: Identifiable {
        let asset: PHAsset
        let held: TimeInterval
        let flicked: Bool
        var id: String { asset.localIdentifier }
    }

    var rule: FlickRule
    var onFlick: (Flick) -> Void = { _ in }
    var onChange: () -> Void = {}
    private var handled: Set<String> = []
    private var started = false

    init(rule: FlickRule) { self.rule = rule }

    func start() {
        guard !started else { return }
        started = true
        PHPhotoLibrary.shared().register(self)
        look()
    }

    func photoLibraryDidChange(_ change: PHChange) {
        DispatchQueue.main.async { self.look(); self.onChange() }
    }

    /// Sends every flicked screenshot that was not handled yet.
    func look() {
        guard started else { return }
        let now = Date.now
        for asset in screenshots(since: now.addingTimeInterval(-rule.freshness - 60), most: 20)
        where !handled.contains(asset.localIdentifier) {
            guard let taken = asset.creationDate else { continue }
            handled.insert(asset.localIdentifier)
            let verdict = rule.verdict(taken: taken, saved: asset.addedDate, now: now)
            let held = asset.addedDate.timeIntervalSince(taken)
            logger.notice("screenshot held \(held, format: .fixed(precision: 2)) s: \(String(describing: verdict), privacy: .public)")
            if verdict == .flicked { load(asset, taken: taken) }
        }
    }

    /// The latest screenshots with how long each thumbnail stayed up, for the list in the app.
    func recent() -> [Seen] {
        screenshots(since: .now.addingTimeInterval(-7 * 86_400), most: 12).compactMap { asset in
            guard let taken = asset.creationDate else { return nil }
            let held = asset.addedDate.timeIntervalSince(taken)
            return Seen(asset: asset, held: held, flicked: held < rule.limit)
        }
    }

    private func screenshots(since date: Date, most: Int) -> [PHAsset] {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "(mediaSubtypes & %d) != 0 AND creationDate > %@",
                                        PHAssetMediaSubtype.photoScreenshot.rawValue, date as NSDate)
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.fetchLimit = most
        var assets: [PHAsset] = []
        PHAsset.fetchAssets(with: .image, options: options).enumerateObjects { asset, _, _ in assets.append(asset) }
        return assets
    }

    private func load(_ asset: PHAsset, taken: Date) {
        // Asks iOS for time to finish, in case the app is in the background.
        var task = UIBackgroundTaskIdentifier.invalid
        let finish = { UIApplication.shared.endBackgroundTask(task); task = .invalid }
        task = UIApplication.shared.beginBackgroundTask(expirationHandler: finish)
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = false
        options.deliveryMode = .highQualityFormat
        PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { data, _, _, info in
            guard let data else {
                logger.error("cannot read the screenshot: \(String(describing: info?[PHImageErrorKey]), privacy: .public)")
                DispatchQueue.main.async { self.handled.remove(asset.localIdentifier); finish() }
                return
            }
            DispatchQueue.global(qos: .userInitiated).async {
                let small = Self.compressed(data)
                let shot = Shot(info: .init(id: Self.shotID(for: asset), taken: taken, saved: asset.addedDate, sent: .now, format: small.format), picture: small.data)
                DispatchQueue.main.async {
                    logger.notice("sending \(small.data.count) bytes instead of \(data.count)")
                    self.onFlick(Flick(assetID: asset.localIdentifier, shot: shot))
                    // Keeps the app running while Bluetooth carries the picture.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: finish)
                }
            }
        }
    }

    /// The same screenshot always gets the same ID, so the Mac can refuse a copy if iOS restarted this app meanwhile.
    static func shotID(for asset: PHAsset) -> UUID { UUID(uuidString: String(asset.localIdentifier.prefix(36))) ?? UUID() }

    /// Bluetooth is slow, so the picture goes as HEIC, or as JPEG when iOS refuses HEIC in the background.
    static func compressed(_ original: Data) -> (data: Data, format: String) {
        guard let source = CGImageSourceCreateWithData(original as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return (original, "png") }
        for type in [UTType.heic, .jpeg] {
            let out = NSMutableData()
            guard let to = CGImageDestinationCreateWithData(out, type.identifier as CFString, 1, nil) else { continue }
            CGImageDestinationAddImage(to, image, [kCGImageDestinationLossyCompressionQuality: 0.6] as CFDictionary)
            if CGImageDestinationFinalize(to), out.length > 0, out.length < original.count {
                return (out as Data, type.preferredFilenameExtension ?? "jpg")
            }
        }
        return (original, "png")
    }
}
