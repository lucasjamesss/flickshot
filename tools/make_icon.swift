// Draws the app icon for both apps:
//   swiftc tools/make_icon.swift Shared/Mark.swift -parse-as-library -o build/make_icon && build/make_icon
import AppKit

@main
enum MakeIcon {
    static func draw(_ side: CGFloat, mac: Bool) -> Data {
        let context = CGContext(data: nil, width: Int(side), height: Int(side), bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: (mac ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue)!
        // macOS icons have a margin and their own round corners; iOS cuts the corners itself.
        let margin = mac ? side * 100 / 1024 : 0
        let box = CGRect(x: margin, y: margin, width: side - 2 * margin, height: side - 2 * margin)
        let corner = mac ? box.width * 0.2257 : 0
        context.setFillColor(CGColor(srgbRed: 0.11, green: 0.11, blue: 0.115, alpha: 1))
        context.addPath(CGPath(roundedRect: box, cornerWidth: corner, cornerHeight: corner, transform: nil))
        context.fillPath()
        let mark = box.width * 0.56
        // The tile sticks out on the left, so the mark sits a little to the right of the middle to look centred.
        Mark.draw(in: context, box: CGRect(x: box.midX - mark / 2 + box.width * 0.015, y: box.midY - mark / 2, width: mark, height: mark),
                  color: CGColor(srgbRed: 0.95, green: 0.95, blue: 0.94, alpha: 1))
        return NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
    }

    static func write(_ folder: String, _ images: [(name: String, side: CGFloat, entry: String)], mac: Bool) throws {
        let set = "\(folder)/Assets.xcassets/AppIcon.appiconset"
        try FileManager.default.createDirectory(atPath: set, withIntermediateDirectories: true)
        for image in images { try draw(image.side, mac: mac).write(to: URL(fileURLWithPath: "\(set)/\(image.name).png")) }
        let list = images.map { "{\"filename\":\"\($0.name).png\",\($0.entry)}" }.joined(separator: ",\n")
        let info = "\"info\":{\"author\":\"xcode\",\"version\":1}"
        try "{\"images\":[\n\(list)\n],\(info)}\n".write(toFile: "\(set)/Contents.json", atomically: true, encoding: .utf8)
        try "{\(info)}\n".write(toFile: "\(folder)/Assets.xcassets/Contents.json", atomically: true, encoding: .utf8)
    }

    static func main() throws {
        var mac: [(name: String, side: CGFloat, entry: String)] = []
        for size in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                mac.append(("\(size)@\(scale)x", CGFloat(size * scale),
                            "\"idiom\":\"mac\",\"size\":\"\(size)x\(size)\",\"scale\":\"\(scale)x\""))
            }
        }
        try write("Mac", mac, mac: true)
        try write("Phone", [("icon", 1024, "\"idiom\":\"universal\",\"platform\":\"ios\",\"size\":\"1024x1024\"")], mac: false)
    }
}
