import AppKit
import ImageIO
import UniformTypeIdentifiers

/// The folder where received screenshots are kept, as PNG, because every app accepts that.
struct ShotShelf {
    let folder: URL

    func keep(_ shot: Shot) -> URL? {
        let data = NSMutableData()
        guard let source = CGImageSourceCreateWithData(shot.picture as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let out = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            logger.error("the picture cannot be read")
            return nil
        }
        CGImageDestinationAddImage(out, image, nil)
        guard CGImageDestinationFinalize(out) else { return nil }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let file = freeName(for: shot.info.taken)
            try data.write(to: file, options: .atomic)
            return file
        } catch {
            logger.error("cannot store the picture: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    var newest: URL? {
        let key = URLResourceKey.creationDateKey
        return (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [key]))?
            .filter { $0.pathExtension == "png" }
            .max { date($0) < date($1) }
    }

    private func date(_ url: URL) -> Date { (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast }

    private func freeName(for taken: Date) -> URL {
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
