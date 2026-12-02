#!/usr/bin/env swift
// BackQ icon pipeline: crop a full-bleed 1024px source image into the macOS
// squircle (superellipse) silhouette on a transparent 1024px canvas.
// Usage: swift make-icon.swift <input.png> <output.png>
import AppKit

// In `swift script.swift a b` interpreter mode, user arguments follow a "--"
// separator inside the frontend argument list; support both layouts.
let raw = CommandLine.arguments
let args: [String]
if let sep = raw.lastIndex(of: "--") {
    args = Array(raw[(sep + 1)...])
} else if raw.first?.hasSuffix(".swift") == true {
    args = Array(raw.dropFirst())
} else {
    args = []
}
guard args.count >= 2, let input = NSImage(contentsOfFile: args[0]) else {
    FileHandle.standardError.write(Data("usage: swift make-icon.swift <input.png> <output.png>\n".utf8))
    exit(1)
}

let canvas: CGFloat = 1024
let body: CGFloat = 824          // Apple macOS icon grid: 824pt body in 1024pt canvas
let overdraw: CGFloat = 1.04     // draw slightly larger to avoid edge slivers

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(canvas), pixelsHigh: Int(canvas),
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
) else { exit(1) }

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
guard let ctx = NSGraphicsContext.current?.cgContext else { exit(1) }

// Superellipse |x/a|^n + |y/a|^n = 1, n = 5 approximates Apple's continuous corner.
let n: CGFloat = 5
let a = body / 2
let cx = canvas / 2, cy = canvas / 2
let path = CGMutablePath()
let steps = 720
for i in 0...steps {
    let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
    let ct = cos(t), st = sin(t)
    let x = cx + a * pow(abs(ct), 2 / n) * (ct >= 0 ? 1 : -1)
    let y = cy + a * pow(abs(st), 2 / n) * (st >= 0 ? 1 : -1)
    if i == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
}
path.closeSubpath()
ctx.addPath(path)
ctx.clip()

let drawSide = body * overdraw
let drawRect = CGRect(x: cx - drawSide / 2, y: cy - drawSide / 2, width: drawSide, height: drawSide)
if let cg = input.cgImage(forProposedRect: nil, context: nil, hints: nil) {
    ctx.interpolationQuality = .high
    ctx.draw(cg, in: drawRect)
}
NSGraphicsContext.restoreGraphicsState()

guard let data = rep.representation(using: .png, properties: [:]) else { exit(1) }
do { try data.write(to: URL(fileURLWithPath: args[1])) } catch { exit(1) }
print("wrote \(args[1])")