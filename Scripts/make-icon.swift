// Fits the generated artwork (Resources/IconArtwork.png: a squircle tile on a
// transparent background, made with fal) to the macOS icon grid: an 824 pt
// body on a 1024 pt canvas, with a soft drop shadow.
// Usage: swift Scripts/make-icon.swift [Resources/IconArtwork.png] [Resources/AppIcon.png]
import AppKit

let args = CommandLine.arguments
let source = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: args.count > 1 ? args[1] : "Resources/IconArtwork.png")))!
let outPath = args.count > 2 ? args[2] : "Resources/AppIcon.png"

// The tile's bounds: everything that isn't (nearly) transparent.
var minX = source.pixelsWide, minY = source.pixelsHigh, maxX = 0, maxY = 0
for y in stride(from: 0, to: source.pixelsHigh, by: 2) {
    for x in stride(from: 0, to: source.pixelsWide, by: 2) where (source.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.5 {
        minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
    }
}
let side = max(maxX - minX, maxY - minY)
let crop = CGRect(x: (minX + maxX - side) / 2, y: (minY + maxY - side) / 2, width: side, height: side)
let tile = NSImage(cgImage: source.cgImage!.cropping(to: crop)!, size: NSSize(width: side, height: side))

let canvas: CGFloat = 1024, body: CGFloat = 824, inset = (canvas - body) / 2
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(canvas), pixelsHigh: Int(canvas),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSGraphicsContext.current?.imageInterpolation = .high
let drop = NSShadow()
drop.shadowOffset = NSSize(width: 0, height: -10)
drop.shadowBlurRadius = 20
drop.shadowColor = NSColor.black.withAlphaComponent(0.3)
drop.set()
tile.draw(in: NSRect(x: inset, y: inset + 6, width: body, height: body))
NSGraphicsContext.restoreGraphicsState()

try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: outPath))
print("wrote \(outPath) from \(crop)")
