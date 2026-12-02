#!/usr/bin/env swift
// BackQ icon pipeline — compliant with the Apple App Icons design spec
// (HIG 2026-10-28, see "Apple App 图标 AI 设计规范.md"):
//
//   * Outputs FULL-BLEED, UNMASKED square artwork. The SYSTEM applies the
//     rounded-rect mask and the Liquid Glass specular/refraction effects.
//     Therefore: no self-rounded canvas, no baked highlights, shadows,
//     bevels, blur, glow, borders or photographic material.
//   * Single core motif: a keycap built from two solid overlapping rounded
//     squares; depth comes from opacity, not from baked shading.
//   * Brand mnemonic "Q" rendered as glyph OUTLINES (text-as-outlines rule).
//   * Palette: three neutrals (graphite background gradient, silver keycap,
//     graphite Q) so the silhouette survives clear/tinted appearance variants.
//   * Hard edges only; large simple shapes carry the semantics.
//
// Outputs:
//   <icon-out.png>   flattened 1024x1024 default icon (unmasked square)
//   <layers-dir>/background.png   opaque full-bleed background layer
//   <layers-dir>/foreground.png   transparent foreground group (keycap + Q)
//
// Usage: swift make-icon.swift -- <icon-out.png> <layers-dir>
import AppKit
import CoreText

let raw = CommandLine.arguments
let args: [String]
if let sep = raw.lastIndex(of: "--") {
    args = Array(raw[(sep + 1)...])
} else if raw.first?.hasSuffix(".swift") == true {
    args = Array(raw.dropFirst())
} else {
    args = []
}
guard args.count >= 2 else {
    FileHandle.standardError.write(Data("usage: swift make-icon.swift -- <icon-out.png> <layers-dir>\n".utf8))
    exit(1)
}
let iconOut = args[0]
let layersDir = args[1]
try? FileManager.default.createDirectory(atPath: layersDir, withIntermediateDirectories: true)

let canvas: CGFloat = 1024

// MARK: - Palette (3 neutrals, sRGB)
func srgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha)
}
let bgTop = srgb(0x3A3A3C)      // light graphite gradient, top
let bgBottom = srgb(0x2C2C2E)   // graphite, bottom (not pure black)
let wallColor = srgb(0x8E8E93, 0.55)   // keycap wall: depth via opacity
let topColor = srgb(0xF5F5F7)         // keycap top: solid silver
let qColor = srgb(0x2C2C2E)           // Q knocked out in background graphite

func makeContext() -> (NSBitmapImageRep, CGContext)? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(canvas), pixelsHigh: Int(canvas),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ), let ctx = NSGraphicsContext(bitmapImageRep: rep)?.cgContext else { return nil }
    return (rep, ctx)
}

func write(_ rep: NSBitmapImageRep, to path: String) {
    guard let data = rep.representation(using: .png, properties: [:]) else { exit(1) }
    do { try data.write(to: URL(fileURLWithPath: path)) } catch { exit(1) }
    print("wrote \(path)")
}

// MARK: - Background layer: opaque, full-bleed, subtle vertical gradient
func drawBackground(_ ctx: CGContext) {
    let comps = (bgTop.cgColor.components ?? [0, 0, 0, 1]) + (bgBottom.cgColor.components ?? [0, 0, 0, 1])
    guard let gradient = CGGradient(colorSpace: CGColorSpaceCreateDeviceRGB(),
                                    colorComponents: comps, locations: [0, 1], count: 2) else { exit(1) }
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 1024), end: CGPoint(x: 512, y: 0), options: [])
}

// MARK: - Foreground group: solid overlapping shapes + Q outlines
func qOutlinePath() -> CGPath {
    let heavy = NSFont.systemFont(ofSize: 340, weight: .heavy)
    let desc = heavy.fontDescriptor.withDesign(.rounded) ?? heavy.fontDescriptor
    let font = NSFont(descriptor: desc, size: 340) ?? heavy
    let ct = font as CTFont
    let glyph = CTFontGetGlyphWithName(ct, "Q" as CFString)
    var identity = CGAffineTransform.identity
    guard let path = CTFontCreatePathForGlyph(ct, glyph, &identity) else { exit(1) }
    let box = path.boundingBoxOfPath
    let scale = 300 / box.height
    var scaleT = CGAffineTransform(scaleX: scale, y: scale)
    guard let scaled = path.copy(using: &scaleT) else { exit(1) }
    let b2 = scaled.boundingBoxOfPath
    var moveT = CGAffineTransform(translationX: 512 - b2.midX, y: 512 - b2.midY)
    guard let centered = scaled.copy(using: &moveT) else { exit(1) }
    return centered
}

func drawForeground(_ ctx: CGContext) {
    // Keycap wall: larger rounded square, semi-transparent (depth via opacity).
    let wall = CGPath(roundedRect: CGRect(x: 162, y: 162, width: 700, height: 700),
                      cornerWidth: 150, cornerHeight: 150, transform: nil)
    ctx.addPath(wall)
    ctx.setFillColor(wallColor.cgColor)
    ctx.fillPath()
    // Keycap top: smaller solid rounded square, hard edges.
    let top = CGPath(roundedRect: CGRect(x: 232, y: 232, width: 560, height: 560),
                     cornerWidth: 120, cornerHeight: 120, transform: nil)
    ctx.addPath(top)
    ctx.setFillColor(topColor.cgColor)
    ctx.fillPath()
    // Brand mnemonic Q as outlines, centered on the keycap top.
    ctx.addPath(qOutlinePath())
    ctx.setFillColor(qColor.cgColor)
    ctx.fillPath()
}

// MARK: - Render the three deliverables
guard let (bgRep, bgCtx) = makeContext() else { exit(1) }
drawBackground(bgCtx)
write(bgRep, to: layersDir + "/background.png")

guard let (fgRep, fgCtx) = makeContext() else { exit(1) }
drawForeground(fgCtx)
write(fgRep, to: layersDir + "/foreground.png")

guard let (flatRep, flatCtx) = makeContext() else { exit(1) }
drawBackground(flatCtx)
drawForeground(flatCtx)
write(flatRep, to: iconOut)