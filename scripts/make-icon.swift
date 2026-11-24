// Renders the SnapAssist app icon at every size macOS needs and assembles AppIcon.icns.
// Usage: swift scripts/make-icon.swift <output-dir>
import AppKit

let outDir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Resources")
let iconset = outDir.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px) / 1024

    // macOS icon grid: 824pt squircle-ish rounded rect centred in 1024.
    let body = NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
    let bodyPath = NSBezierPath(roundedRect: body, xRadius: 185 * s, yRadius: 185 * s)

    // Drop shadow.
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
    shadow.shadowBlurRadius = 24 * s
    shadow.shadowOffset = NSSize(width: 0, height: -10 * s)
    shadow.set()
    NSColor(calibratedRed: 0.16, green: 0.20, blue: 0.42, alpha: 1).setFill()
    bodyPath.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Background gradient: deep indigo → blue.
    NSGradient(colors: [
        NSColor(calibratedRed: 0.13, green: 0.15, blue: 0.36, alpha: 1),
        NSColor(calibratedRed: 0.20, green: 0.38, blue: 0.86, alpha: 1),
    ])!.draw(in: bodyPath, angle: 70)

    // A "screen" with the snap layout panes.
    let screen = NSRect(x: 214 * s, y: 262 * s, width: 596 * s, height: 500 * s)
    let screenPath = NSBezierPath(roundedRect: screen, xRadius: 56 * s, yRadius: 56 * s)
    NSColor.white.withAlphaComponent(0.12).setFill()
    screenPath.fill()
    NSColor.white.withAlphaComponent(0.55).setStroke()
    screenPath.lineWidth = 14 * s
    screenPath.stroke()

    let inset: CGFloat = 46 * s, gap: CGFloat = 26 * s
    let inner = screen.insetBy(dx: inset, dy: inset)
    let leftW = (inner.width - gap) * 0.52
    let rightX = inner.minX + leftW + gap
    let rightW = inner.maxX - rightX
    let halfH = (inner.height - gap) / 2

    let main = NSRect(x: inner.minX, y: inner.minY, width: leftW, height: inner.height)
    let topRight = NSRect(x: rightX, y: inner.minY + halfH + gap, width: rightW, height: halfH)
    let bottomRight = NSRect(x: rightX, y: inner.minY, width: rightW, height: halfH)

    NSGradient(colors: [NSColor.white, NSColor(calibratedWhite: 0.88, alpha: 1)])!
        .draw(in: NSBezierPath(roundedRect: main, xRadius: 26 * s, yRadius: 26 * s), angle: 90)
    NSColor(calibratedRed: 0.42, green: 0.92, blue: 0.62, alpha: 1).setFill()
    NSBezierPath(roundedRect: topRight, xRadius: 26 * s, yRadius: 26 * s).fill()
    NSColor.white.withAlphaComponent(0.55).setFill()
    NSBezierPath(roundedRect: bottomRight, xRadius: 26 * s, yRadius: 26 * s).fill()

    // Stand.
    NSColor.white.withAlphaComponent(0.55).setFill()
    NSBezierPath(roundedRect: NSRect(x: 452 * s, y: 196 * s, width: 120 * s, height: 50 * s), xRadius: 12 * s, yRadius: 12 * s).fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let sizes: [(String, Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]
for (name, px) in sizes {
    try! render(px).write(to: iconset.appendingPathComponent("\(name).png"))
}
try! render(1024).write(to: outDir.appendingPathComponent("AppIcon-1024.png"))

let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", outDir.appendingPathComponent("AppIcon.icns").path]
try! task.run()
task.waitUntilExit()
try? FileManager.default.removeItem(at: iconset)
print(task.terminationStatus == 0 ? "Wrote \(outDir.path)/AppIcon.icns" : "iconutil failed")
exit(task.terminationStatus)
