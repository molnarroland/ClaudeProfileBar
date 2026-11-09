// Renders the app icon into ClaudeProfileBar/Assets.xcassets/AppIcon.appiconset.
// Run from the project folder:  swift make-icon.swift
import AppKit

let out = URL(filePath: "ClaudeProfileBar/Assets.xcassets/AppIcon.appiconset")

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px) / 1024              // drawn on a 1024 grid

    // macOS icon shape: 824pt rounded square centred on the 1024 canvas.
    let tile = NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
    let shape = NSBezierPath(roundedRect: tile, xRadius: 185 * s, yRadius: 185 * s)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = .black.withAlphaComponent(0.3)
    shadow.shadowOffset = NSSize(width: 0, height: -10 * s)
    shadow.shadowBlurRadius = 24 * s
    shadow.set()
    NSColor.black.setFill(); shape.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Two halves split on the diagonal: Personal (top left) and Work (bottom right).
    shape.addClip()
    NSGradient(starting: NSColor(srgbRed: 0.98, green: 0.62, blue: 0.40, alpha: 1),
               ending:   NSColor(srgbRed: 0.85, green: 0.36, blue: 0.27, alpha: 1))!
        .draw(in: tile, angle: -90)
    let work = NSBezierPath()
    work.move(to: NSPoint(x: tile.maxX, y: tile.maxY))
    work.line(to: NSPoint(x: tile.maxX, y: tile.minY))
    work.line(to: NSPoint(x: tile.minX, y: tile.minY))
    work.close()
    NSGraphicsContext.saveGraphicsState()
    work.addClip()
    NSGradient(starting: NSColor(srgbRed: 0.33, green: 0.47, blue: 0.95, alpha: 1),
               ending:   NSColor(srgbRed: 0.17, green: 0.25, blue: 0.62, alpha: 1))!
        .draw(in: tile, angle: -90)
    NSGraphicsContext.restoreGraphicsState()

    // Thin light seam along the diagonal.
    let seam = NSBezierPath()
    seam.move(to: NSPoint(x: tile.minX, y: tile.minY))
    seam.line(to: NSPoint(x: tile.maxX, y: tile.maxY))
    seam.lineWidth = 10 * s
    NSColor.white.withAlphaComponent(0.55).setStroke(); seam.stroke()

    func glyph(_ name: String, center: NSPoint, size: CGFloat) {
        let config = NSImage.SymbolConfiguration(pointSize: size * s, weight: .semibold)
            .applying(.init(paletteColors: [.white]))
        guard let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) else { return }
        let r = NSRect(x: center.x * s - img.size.width / 2, y: center.y * s - img.size.height / 2,
                       width: img.size.width, height: img.size.height)
        img.draw(in: r)
    }
    glyph("person.fill", center: NSPoint(x: 360, y: 650), size: 230)
    glyph("briefcase.fill", center: NSPoint(x: 664, y: 360), size: 210)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

var images: [String] = []
for pt in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(pt)x\(pt)\(scale == 2 ? "@2x" : "").png"
        try! render(pt * scale).write(to: out.appending(path: name))
        images.append(#"{"idiom":"mac","size":"\#(pt)x\#(pt)","scale":"\#(scale)x","filename":"\#(name)"}"#)
    }
}
try! #"{"images":[\#(images.joined(separator: ","))],"info":{"author":"xcode","version":1}}"#
    .write(to: out.appending(path: "Contents.json"), atomically: true, encoding: .utf8)
print("Wrote \(images.count) icon sizes to \(out.path)")
