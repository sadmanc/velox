import AppKit
import CoreGraphics
import Foundation

// Renders the Velox app icon: deep indigo→violet gradient squircle with
// white waveform bars whose heights trace a "V".
// Usage: swift render_icon.swift <size> <output.png>

let args = CommandLine.arguments
guard args.count == 3, let size = Int(args[1]) else {
    print("usage: swift render_icon.swift <size> <output.png>")
    exit(1)
}
let outPath = args[2]
let S = CGFloat(size)

let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
guard let ctx = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
    space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
else {
    print("failed to create context")
    exit(1)
}

// macOS icons float inside the canvas with ~10% margin on each side.
let margin = S * 0.10
let rect = CGRect(x: margin, y: margin, width: S - margin * 2, height: S - margin * 2)
let cornerRadius = rect.width * 0.225

let squircle = CGPath(
    roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

// Soft drop shadow behind the tile.
ctx.saveGState()
ctx.setShadow(
    offset: CGSize(width: 0, height: -S * 0.012), blur: S * 0.035,
    color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.35))
ctx.addPath(squircle)
ctx.setFillColor(CGColor(red: 0.13, green: 0.10, blue: 0.32, alpha: 1))
ctx.fillPath()
ctx.restoreGState()

// Gradient fill: deep indigo (bottom-left) → electric violet (top-right).
ctx.saveGState()
ctx.addPath(squircle)
ctx.clip()
let gradient = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(red: 0.16, green: 0.09, blue: 0.42, alpha: 1),
        CGColor(red: 0.38, green: 0.16, blue: 0.86, alpha: 1),
        CGColor(red: 0.55, green: 0.30, blue: 0.98, alpha: 1),
    ] as CFArray,
    locations: [0.0, 0.62, 1.0])!
ctx.drawLinearGradient(
    gradient,
    start: CGPoint(x: rect.minX, y: rect.minY),
    end: CGPoint(x: rect.maxX, y: rect.maxY),
    options: [])

// Subtle top sheen.
let sheen = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.18),
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.0),
    ] as CFArray,
    locations: [0.0, 1.0])!
ctx.drawLinearGradient(
    sheen,
    start: CGPoint(x: rect.midX, y: rect.maxY),
    end: CGPoint(x: rect.midX, y: rect.midY),
    options: [])

// Waveform bars tracing a "V": tall at the edges, dipping to a point center.
// Heights as fractions of the tile height.
let heights: [CGFloat] = [0.52, 0.40, 0.28, 0.16, 0.28, 0.40, 0.52]
let barCount = heights.count
let barWidth = rect.width * 0.055
let gap = rect.width * 0.055
let totalWidth = CGFloat(barCount) * barWidth + CGFloat(barCount - 1) * gap
var x = rect.midX - totalWidth / 2
let midY = rect.midY

ctx.setShadow(
    offset: .zero, blur: S * 0.02,
    color: CGColor(red: 0.85, green: 0.75, blue: 1.0, alpha: 0.55))
ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.97))
for h in heights {
    let barHeight = rect.height * h
    let bar = CGRect(x: x, y: midY - barHeight / 2, width: barWidth, height: barHeight)
    let path = CGPath(
        roundedRect: bar, cornerWidth: barWidth / 2, cornerHeight: barWidth / 2, transform: nil)
    ctx.addPath(path)
    ctx.fillPath()
    x += barWidth + gap
}
ctx.restoreGState()

guard let image = ctx.makeImage() else {
    print("failed to render")
    exit(1)
}
let rep = NSBitmapImageRep(cgImage: image)
guard let png = rep.representation(using: .png, properties: [:]) else {
    print("failed to encode png")
    exit(1)
}
try! png.write(to: URL(fileURLWithPath: outPath))
print("wrote \(outPath) (\(size)x\(size))")
