// Draws the 1024px app icon: a glowing green prompt on a dark tube.
// Usage: swift Tools/make-icon.swift Terminal84/Assets.xcassets/AppIcon.appiconset/icon.png
import AppKit

let size = 1024
// Opaque bitmap: app icons may not have an alpha channel.
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
let s = CGFloat(size)
let green = NSColor(red: 0.26, green: 1.0, blue: 0.38, alpha: 1)

NSColor(red: 0.012, green: 0.035, blue: 0.020, alpha: 1).setFill()
ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))

// Soft phosphor bloom in the middle of the tube.
let bloom = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                       colors: [green.withAlphaComponent(0.20).cgColor, green.withAlphaComponent(0).cgColor] as CFArray,
                       locations: [0, 1])!
ctx.drawRadialGradient(bloom, startCenter: CGPoint(x: s/2, y: s/2), startRadius: 0,
                       endCenter: CGPoint(x: s/2, y: s/2), endRadius: s * 0.62, options: [])

let font = NSFont.monospacedSystemFont(ofSize: 400, weight: .bold)
let glyphs = NSAttributedString(string: ">_", attributes: [.font: font, .foregroundColor: green])
let bounds = glyphs.size()
let origin = CGPoint(x: (s - bounds.width) / 2, y: (s - bounds.height) / 2 + 10)
for (radius, alpha) in [(60.0, 0.55), (22.0, 0.8), (6.0, 1.0)] {
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: radius, color: green.withAlphaComponent(alpha).cgColor)
    glyphs.draw(at: origin)
    ctx.restoreGState()
}

// Scanlines.
NSColor.black.withAlphaComponent(0.35).setFill()
var y: CGFloat = 0
while y < s { ctx.fill(CGRect(x: 0, y: y, width: s, height: 4)); y += 12 }

// Dark edges of the glass.
let vignette = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                          colors: [NSColor.black.withAlphaComponent(0).cgColor, NSColor.black.withAlphaComponent(0.7).cgColor] as CFArray,
                          locations: [0, 1])!
ctx.drawRadialGradient(vignette, startCenter: CGPoint(x: s/2, y: s/2), startRadius: s * 0.38,
                       endCenter: CGPoint(x: s/2, y: s/2), endRadius: s * 0.75, options: [.drawsAfterEndLocation])
NSGraphicsContext.restoreGraphicsState()

let png = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
try! png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
