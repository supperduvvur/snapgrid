// Draws the app icon and writes Resources/AppIcon.icns.
// Usage: swift scripts/make-icon.swift   (run from the repository root)
import AppKit

func drawIcon(size: CGFloat) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = size / 1024 // Design on a 1024 canvas.

    // Rounded-square background, macOS icon grid (824pt body, 100pt margin).
    let body = NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
    let bodyPath = NSBezierPath(roundedRect: body, xRadius: 185 * s, yRadius: 185 * s)
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
    shadow.shadowBlurRadius = 20 * s
    shadow.shadowOffset = NSSize(width: 0, height: -10 * s)
    NSGraphicsContext.saveGraphicsState()
    shadow.set()
    NSColor.black.setFill()
    bodyPath.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(
        starting: NSColor(srgbRed: 0.33, green: 0.56, blue: 1.0, alpha: 1),
        ending: NSColor(srgbRed: 0.20, green: 0.25, blue: 0.78, alpha: 1)
    )!.draw(in: bodyPath, angle: -90)

    // A display with three tiled windows; the left one is highlighted.
    let screen = NSRect(x: 210 * s, y: 260 * s, width: 604 * s, height: 504 * s)
    NSColor.white.withAlphaComponent(0.18).setFill()
    NSBezierPath(roundedRect: screen, xRadius: 48 * s, yRadius: 48 * s).fill()

    let inset = 28 * s
    let gap = 24 * s
    let inner = screen.insetBy(dx: inset, dy: inset)
    let halfWidth = (inner.width - gap) / 2
    let halfHeight = (inner.height - gap) / 2
    let left = NSRect(x: inner.minX, y: inner.minY, width: halfWidth, height: inner.height)
    let topRight = NSRect(x: inner.minX + halfWidth + gap, y: inner.minY + halfHeight + gap, width: halfWidth, height: halfHeight)
    let bottomRight = NSRect(x: inner.minX + halfWidth + gap, y: inner.minY, width: halfWidth, height: halfHeight)

    NSColor.white.setFill()
    NSBezierPath(roundedRect: left, xRadius: 26 * s, yRadius: 26 * s).fill()
    NSColor.white.withAlphaComponent(0.5).setFill()
    NSBezierPath(roundedRect: topRight, xRadius: 26 * s, yRadius: 26 * s).fill()
    NSBezierPath(roundedRect: bottomRight, xRadius: 26 * s, yRadius: 26 * s).fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let fileManager = FileManager.default
let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? fileManager.removeItem(at: iconset)
try fileManager.createDirectory(at: iconset, withIntermediateDirectories: true)

for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        let png = drawIcon(size: CGFloat(base * scale)).representation(using: .png, properties: [:])!
        try png.write(to: iconset.appendingPathComponent(name))
    }
}
try drawIcon(size: 1024).representation(using: .png, properties: [:])!
    .write(to: URL(fileURLWithPath: "Resources/AppIcon.png"))

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", "Resources/AppIcon.icns"]
try iconutil.run()
iconutil.waitUntilExit()
print(iconutil.terminationStatus == 0 ? "Wrote Resources/AppIcon.icns" : "iconutil failed")
