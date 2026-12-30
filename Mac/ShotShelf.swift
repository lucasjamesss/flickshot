import AppKit
import ImageIO
import UniformTypeIdentifiers

/// The folder where received screenshots are kept, as PNG, because every app accepts that.
struct ShotShelf {
    let folder: URL

    /// Slow: converts and writes the whole picture. Not for the main thread.
    func keep(_ shot: Shot, as file: URL) -> Bool {
        let data = NSMutableData()
        guard let source = CGImageSourceCreateWithData(shot.picture as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let out = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            logger.error("the picture cannot be read")
            return false
        }
        CGImageDestinationAddImage(out, image, nil)
        guard CGImageDestinationFinalize(out) else { return false }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: file, options: .atomic)
            return true
        } catch {
            logger.error("cannot store the picture: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    /// The stored screenshots, newest first.
    func latest(_ count: Int) -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.creationDateKey])) ?? []
        return Array(files.filter { $0.pathExtension == "png" }.sorted { date($0) > date($1) }.prefix(count))
    }

    /// A small version for the panel, read without loading the whole picture.
    static func preview(of file: URL, height: CGFloat) -> NSImage? {
        CGImageSourceCreateWithURL(file as CFURL, nil).flatMap { preview(of: $0, height: height) }
    }
    static func preview(of picture: Data, height: CGFloat) -> NSImage? {
        CGImageSourceCreateWithData(picture as CFData, nil).flatMap { preview(of: $0, height: height) }
    }

    private static func preview(of source: CGImageSource, height: CGFloat) -> NSImage? {
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: height * 1.5,
              ] as CFDictionary) else { return nil }
        return NSImage(cgImage: image, size: .zero)
    }

    private func date(_ url: URL) -> Date { (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast }

    func freeName(for taken: Date) -> URL {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let base = "iPhone Screenshot \(format.string(from: taken))"
        var file = folder.appendingPathComponent("\(base).png"), n = 2
        while FileManager.default.fileExists(atPath: file.path) {
            file = folder.appendingPathComponent("\(base) (\(n)).png"); n += 1
        }
        return file
    }
}
