// Draws the app icon for both apps:  swift tools/make_icon.swift
import AppKit

func draw(_ side: CGFloat, mac: Bool) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(side), pixelsHigh: Int(side), bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let unit = side / 1024
    // macOS icons have a margin and their own round corners; iOS cuts the corners itself.
    let box = mac ? NSRect(x: 100 * unit, y: 100 * unit, width: 824 * unit, height: 824 * unit) : NSRect(x: 0, y: 0, width: side, height: side)
    let k = box.width / 1024
    let ground = NSBezierPath(roundedRect: box, xRadius: mac ? 186 * unit : 0, yRadius: mac ? 186 * unit : 0)
    ground.addClip()
    NSGradient(starting: NSColor(red: 1, green: 0.48, blue: 0.10, alpha: 1), ending: NSColor(red: 0.90, green: 0.16, blue: 0.10, alpha: 1))!
        .draw(in: box, angle: -60)
    let move = NSAffineTransform()
    move.translateX(by: box.minX, yBy: box.minY)
    move.scale(by: k)
    move.concat()
    NSColor.white.withAlphaComponent(0.55).setFill()
    for (x, y, w) in [(110.0, 640.0, 250.0), (70, 500, 230), (130, 360, 190)] {
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: 44), xRadius: 22, yRadius: 22).fill()
    }
    let turn = NSAffineTransform()
    turn.translateX(by: 620, yBy: 512)
    turn.rotate(byDegrees: -14)
    turn.concat()
    NSColor.white.setFill()
    NSBezierPath(roundedRect: NSRect(x: -190, y: -330, width: 380, height: 660), xRadius: 70, yRadius: 70).fill()
    NSColor(red: 0.13, green: 0.10, blue: 0.10, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: -156, y: -296, width: 312, height: 592), xRadius: 42, yRadius: 42).fill()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

func write(_ folder: String, _ images: [(name: String, side: CGFloat, entry: String)], mac: Bool) throws {
    let set = "\(folder)/Assets.xcassets/AppIcon.appiconset"
    try FileManager.default.createDirectory(atPath: set, withIntermediateDirectories: true)
    for image in images { try draw(image.side, mac: mac).write(to: URL(fileURLWithPath: "\(set)/\(image.name).png")) }
    let list = images.map { "{\"filename\":\"\($0.name).png\",\($0.entry)}" }.joined(separator: ",\n")
    let info = "\"info\":{\"author\":\"xcode\",\"version\":1}"
    try "{\"images\":[\n\(list)\n],\(info)}\n".write(toFile: "\(set)/Contents.json", atomically: true, encoding: .utf8)
    try "{\(info)}\n".write(toFile: "\(folder)/Assets.xcassets/Contents.json", atomically: true, encoding: .utf8)
}

var mac: [(name: String, side: CGFloat, entry: String)] = []
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        mac.append(("\(size)@\(scale)x", CGFloat(size * scale), "\"idiom\":\"mac\",\"size\":\"\(size)x\(size)\",\"scale\":\"\(scale)x\""))
    }
}
try write("Mac", mac, mac: true)
try write("Phone", [("icon", 1024, "\"idiom\":\"universal\",\"platform\":\"ios\",\"size\":\"1024x1024\"")], mac: false)
