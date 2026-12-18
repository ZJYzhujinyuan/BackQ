import Foundation
import AppKit
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

// MARK: - Basics

let SRGB = CGColorSpace(name: CGColorSpace.sRGB)!
/// Relative to the repository root; run the renderer from there.
let ICON_PATH = FileManager.default.currentDirectoryPath + "/design/icon-1024.png"

func col(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
    let b = CGFloat(hex & 0xFF) / 255.0
    return CGColor(colorSpace: SRGB, components: [r, g, b, alpha])!
}

func fadeCol(_ c: CGColor, _ a: CGFloat) -> CGColor {
    let comps = c.components ?? [1, 1, 1, 1]
    let r = comps.count >= 3 ? comps[0] : 1
    let g = comps.count >= 3 ? comps[1] : 1
    let b = comps.count >= 3 ? comps[2] : 1
    return CGColor(colorSpace: SRGB, components: [r, g, b, c.alpha * a])!
}

func clamp(_ x: Double, _ a: Double = 0, _ b: Double = 1) -> Double { min(max(x, a), b) }
func prog(_ t: Double, _ start: Double, _ dur: Double) -> Double {
    if dur <= 0 { return t >= start ? 1 : 0 }
    return clamp((t - start) / dur)
}
func easeOut(_ x: Double) -> Double { 1 - pow(1 - clamp(x), 3) }
func easeIn(_ x: Double) -> Double { pow(clamp(x), 3) }
func easeInOut(_ x: Double) -> Double {
    let v = clamp(x)
    return v < 0.5 ? 4 * v * v * v : 1 - pow(-2 * v + 2, 3) / 2
}
func easeOutBack(_ x: Double) -> Double {
    let v = clamp(x)
    let c1 = 1.70158
    let c3 = c1 + 1
    return 1 + c3 * pow(v - 1, 3) + c1 * pow(v - 1, 2)
}
func bump(_ t: Double, _ start: Double, rise: Double = 0.05, hold: Double = 0.06, fall: Double = 0.14) -> Double {
    if t < start || t > start + rise + hold + fall { return 0 }
    if t < start + rise { return easeOut((t - start) / rise) }
    if t < start + rise + hold { return 1 }
    return 1 - easeInOut((t - start - rise - hold) / fall)
}

func font(_ size: CGFloat, _ weight: NSFont.Weight = .medium) -> NSFont {
    NSFont.systemFont(ofSize: size, weight: weight)
}

enum Align { case left, center, right }

// MARK: - Primitives

func fillRect(_ ctx: CGContext, _ rect: CGRect, _ color: CGColor) {
    ctx.setFillColor(color)
    ctx.fill(rect)
}

func fillRR(_ ctx: CGContext, _ rect: CGRect, _ radius: CGFloat, fill: CGColor, stroke: CGColor? = nil, lineWidth: CGFloat = 1) {
    let r = min(radius, min(rect.width, rect.height) / 2)
    let path = CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
    ctx.addPath(path)
    ctx.setFillColor(fill)
    ctx.fillPath()
    if let stroke {
        ctx.addPath(path)
        ctx.setStrokeColor(stroke)
        ctx.setLineWidth(lineWidth)
        ctx.strokePath()
    }
}

func strokeRR(_ ctx: CGContext, _ rect: CGRect, _ radius: CGFloat, _ color: CGColor, _ lineWidth: CGFloat) {
    let r = min(radius, min(rect.width, rect.height) / 2)
    let path = CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
    ctx.addPath(path)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(lineWidth)
    ctx.strokePath()
}

func circleFill(_ ctx: CGContext, _ center: CGPoint, _ radius: CGFloat, _ color: CGColor) {
    ctx.setFillColor(color)
    ctx.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
}

func circleStroke(_ ctx: CGContext, _ center: CGPoint, _ radius: CGFloat, _ color: CGColor, _ lineWidth: CGFloat) {
    ctx.setStrokeColor(color)
    ctx.setLineWidth(lineWidth)
    ctx.addArc(center: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()
}

func linearGradient(_ ctx: CGContext, rect: CGRect, radius: CGFloat, colors: [CGColor], locations: [CGFloat], from: CGPoint, to: CGPoint) {
    ctx.saveGState()
    let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.addPath(path)
    ctx.clip()
    if let g = CGGradient(colorsSpace: SRGB, colors: colors as CFArray, locations: locations) {
        ctx.drawLinearGradient(g, start: from, end: to, options: [])
    }
    ctx.restoreGState()
}

func withAlpha(_ ctx: CGContext, _ alpha: Double, _ body: () -> Void) {
    let a = CGFloat(clamp(alpha))
    if a <= 0.001 { return }
    ctx.saveGState()
    ctx.setAlpha(a)
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    body()
    ctx.endTransparencyLayer()
    ctx.restoreGState()
}

// MARK: - Text

func textWidth(_ s: String, font: NSFont, kern: CGFloat = 0) -> CGFloat {
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .kern: kern]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: attrs))
    return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
}

func drawText(_ ctx: CGContext, _ s: String, font: NSFont, color: CGColor, x: CGFloat, baseline: CGFloat, align: Align = .left, kern: CGFloat = 0) {
    if color.alpha <= 0.003 { return }
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor(cgColor: color) ?? NSColor.white,
        .kern: kern,
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: attrs))
    let w = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
    var px = x
    switch align {
    case .left: break
    case .center: px -= w / 2
    case .right: px -= w
    }
    ctx.saveGState()
    ctx.textMatrix = .identity
    ctx.translateBy(x: px, y: baseline)
    ctx.scaleBy(x: 1, y: -1)
    ctx.textPosition = .zero
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

func drawTextMid(_ ctx: CGContext, _ s: String, font: NSFont, color: CGColor, cx: CGFloat, cy: CGFloat, kern: CGFloat = 0) {
    let baseline = cy + (font.ascender + font.descender) / 2
    drawText(ctx, s, font: font, color: color, x: cx, baseline: baseline, align: .center, kern: kern)
}

func drawCaption(_ ctx: CGContext, _ s: String, t: Double, from: Double, to: Double, cx: CGFloat, cy: CGFloat, size: CGFloat = 30, color: CGColor = col(0xF5F5F7, 0.92), weight: NSFont.Weight = .semibold) {
    let aIn = prog(t, from, 0.25)
    let aOut = 1 - prog(t, to - 0.2, 0.2)
    let a = min(aIn, aOut)
    if a <= 0.002 { return }
    let dy = (1 - easeOut(prog(t, from, 0.25))) * 12
    drawTextMid(ctx, s, font: font(size, weight), color: fadeCol(color, CGFloat(a)), cx: cx, cy: cy + CGFloat(dy))
}

// MARK: - Images / Symbols

var imageCache: [String: CGImage] = [:]

func loadImage(_ path: String) -> CGImage? {
    if let c = imageCache[path] { return c }
    guard let img = NSImage(contentsOfFile: path),
          let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
    imageCache[path] = cg
    return cg
}

func drawImage(_ ctx: CGContext, _ img: CGImage, in rect: CGRect) {
    ctx.saveGState()
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
    ctx.restoreGState()
}

var symbolCache: [String: CGImage] = [:]

func symbolImage(_ name: String, weight: NSFont.Weight, color: CGColor) -> CGImage? {
    let comps = color.components ?? [1, 1, 1, 1]
    let key = "\(name)|\(weight.rawValue)|\(Int(comps[0] * 255))-\(Int(comps[1] * 255))-\(Int(comps[2] * 255))-\(Int(color.alpha * 255))"
    if let c = symbolCache[key] { return c }
    guard let base = NSImage(systemSymbolName: name, accessibilityDescription: nil) else { return nil }
    let cfg = NSImage.SymbolConfiguration(pointSize: 96, weight: weight)
    guard let sym = base.withSymbolConfiguration(cfg),
          let cg = sym.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
    let w = cg.width, h = cg.height
    guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: SRGB,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    c.setFillColor(color)
    c.fill(CGRect(x: 0, y: 0, width: w, height: h))
    c.setBlendMode(.destinationIn)
    c.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
    guard let out = c.makeImage() else { return nil }
    symbolCache[key] = out
    return out
}

func drawSymbol(_ ctx: CGContext, name: String, rect: CGRect, color: CGColor, weight: NSFont.Weight = .medium) {
    guard let img = symbolImage(name, weight: weight, color: color) else { return }
    let iw = CGFloat(img.width), ih = CGFloat(img.height)
    let sc = min(rect.width / iw, rect.height / ih)
    let dw = iw * sc, dh = ih * sc
    drawImage(ctx, img, in: CGRect(x: rect.midX - dw / 2, y: rect.midY - dh / 2, width: dw, height: dh))
}

let iconImg: CGImage? = loadImage(ICON_PATH)

func drawLogo(_ ctx: CGContext, center: CGPoint, size: CGFloat, scale: CGFloat = 1) {
    guard let img = iconImg else { return }
    let s = size * scale
    let rect = CGRect(x: center.x - s / 2, y: center.y - s / 2, width: s, height: s)
    let r = s * 0.225
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil))
    ctx.clip()
    drawImage(ctx, img, in: rect)
    ctx.restoreGState()
    strokeRR(ctx, rect.insetBy(dx: 0.75, dy: 0.75), r, col(0xFFFFFF, 0.14), 1.5)
}

// MARK: - Background

func drawBackground(_ ctx: CGContext, W: CGFloat, H: CGFloat) {
    fillRect(ctx, CGRect(x: 0, y: 0, width: W, height: H), col(0x08090B))
    if let g = CGGradient(colorsSpace: SRGB, colors: [col(0x1F242B, 0.95), col(0x0A0B0D, 0)] as CFArray, locations: [0, 1]) {
        ctx.saveGState()
        ctx.drawRadialGradient(g, startCenter: CGPoint(x: W * 0.5, y: H * 0.33), startRadius: 0,
                               endCenter: CGPoint(x: W * 0.5, y: H * 0.33), endRadius: W * 0.66, options: [.drawsAfterEndLocation])
        ctx.restoreGState()
    }
    if let v = CGGradient(colorsSpace: SRGB, colors: [col(0x000000, 0), col(0x000000, 0.5)] as CFArray, locations: [0.55, 1]) {
        ctx.saveGState()
        ctx.drawRadialGradient(v, startCenter: CGPoint(x: W / 2, y: H / 2), startRadius: 0,
                               endCenter: CGPoint(x: W / 2, y: H / 2), endRadius: hypot(W, H) / 2, options: [.drawsAfterEndLocation])
        ctx.restoreGState()
    }
    ctx.setFillColor(col(0xFFFFFF, 0.04))
    var y: CGFloat = 36
    while y < H {
        var x: CGFloat = 36
        while x < W {
            ctx.fillEllipse(in: CGRect(x: x - 1, y: y - 1, width: 2, height: 2))
            x += 56
        }
        y += 56
    }
}

// MARK: - Components

func drawPill(_ ctx: CGContext, text: String, x: CGFloat, cy: CGFloat, align: Align = .center, size: CGFloat = 26,
              weight: NSFont.Weight = .semibold, fg: CGColor = col(0xF5F5F7), bg: CGColor = col(0xFFFFFF, 0.07),
              stroke: CGColor = col(0xFFFFFF, 0.12), padH: CGFloat = 26, height: CGFloat = 52,
              alpha: CGFloat = 1, dot: CGColor? = nil, scale: CGFloat = 1) {
    if alpha <= 0.002 { return }
    let f = font(size, weight)
    let tw = textWidth(text, font: f)
    let dotW: CGFloat = dot != nil ? 20 : 0
    let w = (tw + dotW + padH * 2) * scale
    let h = height * scale
    var left = x
    switch align {
    case .center: left = x - w / 2
    case .left: left = x
    case .right: left = x - w
    }
    let rect = CGRect(x: left, y: cy - h / 2, width: w, height: h)
    ctx.saveGState()
    fillRR(ctx, rect, h / 2, fill: fadeCol(bg, alpha), stroke: fadeCol(stroke, alpha), lineWidth: 1.5)
    var tx = rect.midX
    if let dot {
        let dc = CGPoint(x: left + (padH + 5) * scale, y: cy)
        circleFill(ctx, dc, 5 * scale, fadeCol(dot, alpha))
        tx = left + (padH + dotW + tw / 2) * scale
    }
    drawTextMid(ctx, text, font: font(size * scale, weight), color: fadeCol(fg, alpha), cx: tx, cy: cy - 1)
    ctx.restoreGState()
}

func drawKeycap(_ ctx: CGContext, center: CGPoint, size: CGFloat, label: String, pressed: Double = 0, glow: Double = 0) {
    let p = CGFloat(clamp(pressed))
    let s = size * (1 - 0.07 * p)
    let rect = CGRect(x: center.x - s / 2, y: center.y - s / 2 + size * 0.025 * p, width: s, height: s)
    let r = s * 0.24
    if glow > 0.01 {
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: size * 0.42, color: col(0xFFFFFF, 0.38 * CGFloat(clamp(glow))))
        ctx.setFillColor(col(0x3A3D42))
        ctx.addPath(CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil))
        ctx.fillPath()
        ctx.restoreGState()
    }
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: size * 0.09), blur: size * 0.2, color: col(0x000000, 0.6))
    ctx.setFillColor(col(0x2B2D31))
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()
    linearGradient(ctx, rect: rect, radius: r, colors: [col(0x51545A), col(0x292B2F)], locations: [0, 1],
                   from: CGPoint(x: rect.midX, y: rect.minY), to: CGPoint(x: rect.midX, y: rect.maxY))
    strokeRR(ctx, rect.insetBy(dx: 0.75, dy: 0.75), r, col(0xFFFFFF, 0.18), 1.5)
    if p > 0.01 {
        fillRR(ctx, rect, r, fill: col(0xFFFFFF, 0.11 * p))
    }
    drawTextMid(ctx, label, font: font(s * 0.46, .semibold), color: col(0xFFFFFF, 0.95), cx: rect.midX, cy: rect.midY - 1)
}

func drawHoldRing(_ ctx: CGContext, center: CGPoint, radius: CGFloat, progress: Double, width: CGFloat = 7, alpha: CGFloat = 1) {
    let a = CGFloat(clamp(alpha))
    if a <= 0.002 { return }
    let p = clamp(progress)
    ctx.saveGState()
    ctx.setStrokeColor(col(0xFFFFFF, 0.14 * a))
    ctx.setLineWidth(width)
    ctx.addArc(center: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()
    if p > 0.002 {
        let start = -Double.pi / 2
        let n = max(2, Int(140 * p))
        let path = CGMutablePath()
        for i in 0...n {
            let ang = start + p * 2 * Double.pi * Double(i) / Double(n)
            let pt = CGPoint(x: center.x + radius * CGFloat(cos(ang)), y: center.y + radius * CGFloat(sin(ang)))
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        ctx.addPath(path)
        ctx.setStrokeColor(p >= 0.999 ? col(0x30D158, a) : col(0xFFFFFF, 0.95 * a))
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()
    }
    ctx.restoreGState()
}

func drawCheck(_ ctx: CGContext, center: CGPoint, radius: CGFloat, scale: CGFloat = 1, alpha: CGFloat = 1) {
    let a = CGFloat(clamp(alpha))
    let r = radius * scale
    if a <= 0.002 || r <= 0.5 { return }
    ctx.saveGState()
    ctx.setAlpha(a)
    ctx.setShadow(offset: .zero, blur: r * 0.7, color: col(0x30D158, 0.55))
    ctx.setFillColor(col(0x30D158))
    ctx.fillEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
    ctx.restoreGState()
    ctx.saveGState()
    let p = CGMutablePath()
    p.move(to: CGPoint(x: center.x - r * 0.42, y: center.y + r * 0.02))
    p.addLine(to: CGPoint(x: center.x - r * 0.12, y: center.y + r * 0.32))
    p.addLine(to: CGPoint(x: center.x + r * 0.44, y: center.y - r * 0.30))
    ctx.addPath(p)
    ctx.setStrokeColor(col(0xFFFFFF, a))
    ctx.setLineWidth(r * 0.22)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.strokePath()
    ctx.restoreGState()
}

func drawSegmented(_ ctx: CGContext, rect: CGRect, labels: [String], progress: CGFloat, alpha: CGFloat = 1) {
    let a = CGFloat(clamp(alpha))
    if a <= 0.002 { return }
    ctx.saveGState()
    fillRR(ctx, rect, 12, fill: col(0xFFFFFF, 0.07 * a), stroke: col(0xFFFFFF, 0.09 * a), lineWidth: 1)
    let inset: CGFloat = 4
    let segW = (rect.width - inset * 2) / CGFloat(labels.count)
    let thumbX = rect.minX + inset + segW * progress
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 2), blur: 6, color: col(0x000000, 0.35 * a))
    fillRR(ctx, CGRect(x: thumbX, y: rect.minY + inset, width: segW, height: rect.height - inset * 2), 9, fill: col(0xFFFFFF, 0.18 * a))
    ctx.restoreGState()
    for (i, label) in labels.enumerated() {
        let cx = rect.minX + inset + segW * (CGFloat(i) + 0.5)
        let amount: CGFloat = i == 0 ? (1 - progress) : progress
        let c = col(0xFFFFFF, (0.55 + 0.4 * amount) * a)
        drawTextMid(ctx, label, font: font(rect.height * 0.42, .semibold), color: c, cx: cx, cy: rect.midY - 1)
    }
    ctx.restoreGState()
}

func drawAppTile(_ ctx: CGContext, rect: CGRect, symbol: String, name: String, active: Double) {
    let a = CGFloat(clamp(active))
    let r = rect.width * 0.2
    fillRR(ctx, rect, r, fill: col(0x17191C), stroke: col(0xFFFFFF, 0.06 + 0.07 * a), lineWidth: 1.5)
    drawSymbol(ctx, name: symbol, rect: rect.insetBy(dx: rect.width * 0.27, dy: rect.width * 0.27), color: col(0xFFFFFF, 0.25 + 0.65 * a))
    if a > 0.01 {
        let dc = CGPoint(x: rect.maxX - rect.width * 0.15, y: rect.minY + rect.width * 0.15)
        circleFill(ctx, dc, rect.width * 0.075, col(0x30D158, a))
    }
    drawTextMid(ctx, name, font: font(rect.width * 0.19, .medium), color: col(0xF5F5F7, 0.38 + 0.55 * a), cx: rect.midX, cy: rect.maxY + rect.width * 0.2)
}

// MARK: - Mock windows

func drawTrafficLights(_ ctx: CGContext, y: CGFloat) {
    circleFill(ctx, CGPoint(x: 22, y: y), 6, col(0xFF5F57))
    circleFill(ctx, CGPoint(x: 42, y: y), 6, col(0xFEBC2E))
    circleFill(ctx, CGPoint(x: 62, y: y), 6, col(0x28C840))
}

func drawWeChat(_ ctx: CGContext, rect: CGRect) {
    let s = rect.width / 800
    let H: CGFloat = 540
    ctx.saveGState()
    ctx.translateBy(x: rect.minX, y: rect.minY)
    ctx.scaleBy(x: s, y: s)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 18), blur: 40, color: col(0x000000, 0.55))
    ctx.setFillColor(col(0xF2F3F5))
    ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 800, height: H), cornerWidth: 22, cornerHeight: 22, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 800, height: H), cornerWidth: 22, cornerHeight: 22, transform: nil))
    ctx.clip()
    fillRect(ctx, CGRect(x: 0, y: 0, width: 800, height: 46), col(0xE3E5E9))
    drawTrafficLights(ctx, y: 23)
    drawTextMid(ctx, "某信", font: font(16, .semibold), color: col(0x1D1D1F), cx: 400, cy: 23)
    drawTextMid(ctx, "情景演示", font: font(13, .medium), color: col(0x8A8D93), cx: 744, cy: 23)
    // sidebar
    fillRect(ctx, CGRect(x: 0, y: 46, width: 190, height: H - 46), col(0xE9EBEF))
    fillRR(ctx, CGRect(x: 16, y: 62, width: 158, height: 30), 8, fill: col(0xDADDE3))
    for i in 0..<6 {
        let y = 112 + CGFloat(i) * 68
        if i == 1 { fillRR(ctx, CGRect(x: 10, y: y - 8, width: 170, height: 58), 10, fill: col(0xD4D7DE)) }
        let grad = [0xB7BCC6, 0xC6CBD4, 0xAFB5C0, 0xC2C7D0, 0xB9BEC8, 0xCBD0D8][i]
        circleFill(ctx, CGPoint(x: 36, y: y + 21), 19, col(UInt32(grad)))
        fillRR(ctx, CGRect(x: 64, y: y + 8, width: 84 + CGFloat((i * 13) % 22), height: 10), 5, fill: col(0x9DA3AE))
        fillRR(ctx, CGRect(x: 64, y: y + 26, width: 58 + CGFloat((i * 7) % 18), height: 8), 4, fill: col(0xC1C6CF))
    }
    // chat
    fillRect(ctx, CGRect(x: 190, y: 46, width: 610, height: H - 46), col(0xF6F7F9))
    fillRect(ctx, CGRect(x: 190, y: 46, width: 610, height: 44), col(0xEFF0F3))
    fillRect(ctx, CGRect(x: 190, y: 89, width: 610, height: 1), col(0xE0E2E7))
    drawText(ctx, "项目沟通群", font: font(16, .semibold), color: col(0x1D1D1F), x: 214, baseline: 74)
    func bubble(left: Bool, y: CGFloat, w: CGFloat, h: CGFloat, color: CGColor, bar: CGColor) {
        let x: CGFloat = left ? 216 : 776 - w
        fillRR(ctx, CGRect(x: x, y: y, width: w, height: h), 14, fill: color)
        var ly = y + 15
        var k = 0
        while ly < y + h - 18 {
            let bw = w - 32 - CGFloat((k * 37) % 44)
            fillRR(ctx, CGRect(x: x + 16, y: ly, width: max(36, bw), height: 8), 4, fill: bar)
            ly += 19
            k += 1
        }
    }
    bubble(left: true, y: 116, w: 310, h: 74, color: col(0xFFFFFF), bar: col(0xC6CAD2))
    bubble(left: false, y: 208, w: 350, h: 58, color: col(0x95EC69), bar: col(0x2E6B25, 0.55))
    bubble(left: true, y: 284, w: 270, h: 58, color: col(0xFFFFFF), bar: col(0xC6CAD2))
    bubble(left: false, y: 360, w: 230, h: 46, color: col(0x95EC69), bar: col(0x2E6B25, 0.55))
    fillRR(ctx, CGRect(x: 206, y: 474, width: 578, height: 48), 12, fill: col(0xFFFFFF), stroke: col(0xDADDE3), lineWidth: 1)
    ctx.restoreGState()
    ctx.restoreGState()
}

func drawBuddy(_ ctx: CGContext, rect: CGRect) {
    let s = rect.width / 800
    let H: CGFloat = 540
    ctx.saveGState()
    ctx.translateBy(x: rect.minX, y: rect.minY)
    ctx.scaleBy(x: s, y: s)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 18), blur: 40, color: col(0x000000, 0.55))
    ctx.setFillColor(col(0xF2F3F5))
    ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 800, height: H), cornerWidth: 22, cornerHeight: 22, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 800, height: H), cornerWidth: 22, cornerHeight: 22, transform: nil))
    ctx.clip()
    fillRect(ctx, CGRect(x: 0, y: 0, width: 800, height: 46), col(0xE3E5E9))
    drawTrafficLights(ctx, y: 23)
    drawTextMid(ctx, "某 Buddy", font: font(16, .semibold), color: col(0x1D1D1F), cx: 400, cy: 23)
    drawTextMid(ctx, "情景演示", font: font(13, .medium), color: col(0x8A8D93), cx: 744, cy: 23)
    // sidebar
    fillRect(ctx, CGRect(x: 0, y: 46, width: 190, height: H - 46), col(0xE9EBEF))
    fillRR(ctx, CGRect(x: 18, y: 66, width: 44, height: 44), 12, fill: col(0x2B2F36))
    fillRR(ctx, CGRect(x: 74, y: 74, width: 82, height: 12), 6, fill: col(0x8E95A1))
    fillRR(ctx, CGRect(x: 74, y: 94, width: 54, height: 9), 4, fill: col(0xB6BCC6))
    for i in 0..<4 {
        let y = 150 + CGFloat(i) * 52
        if i == 0 { fillRR(ctx, CGRect(x: 10, y: y - 10, width: 170, height: 42), 10, fill: col(0xD4D7DE)) }
        fillRR(ctx, CGRect(x: 26, y: y + 4, width: 16, height: 16), 5, fill: col(0xA7ADB8))
        fillRR(ctx, CGRect(x: 54, y: y + 7, width: 84 + CGFloat((i * 11) % 20), height: 10), 5, fill: col(0x9DA3AE))
    }
    // main
    fillRect(ctx, CGRect(x: 190, y: 46, width: 610, height: H - 46), col(0xF6F7F9))
    drawText(ctx, "工作台", font: font(22, .bold), color: col(0x1D1D1F), x: 216, baseline: 96)
    drawText(ctx, "今日待办", font: font(13, .medium), color: col(0x8A8D93), x: 758, baseline: 94, align: .right)
    // card 1
    fillRR(ctx, CGRect(x: 214, y: 116, width: 350, height: 220), 16, fill: col(0xFFFFFF), stroke: col(0xE2E5EA), lineWidth: 1)
    for i in 0..<4 {
        let y = 142 + CGFloat(i) * 44
        let checked = i < 2
        fillRR(ctx, CGRect(x: 236, y: y, width: 20, height: 20), 6, fill: checked ? col(0x30D158) : col(0xFFFFFF), stroke: col(0xD0D4DB), lineWidth: 1.5)
        fillRR(ctx, CGRect(x: 270, y: y + 5, width: 190 + CGFloat((i * 47) % 60), height: 10), 5, fill: col(0xC6CAD2))
    }
    // card 2
    fillRR(ctx, CGRect(x: 584, y: 116, width: 196, height: 220), 16, fill: col(0xFFFFFF), stroke: col(0xE2E5EA), lineWidth: 1)
    circleStroke(ctx, CGPoint(x: 682, y: 196), 50, col(0xE2E5EA), 12)
    ctx.saveGState()
    ctx.setStrokeColor(col(0x30D158))
    ctx.setLineWidth(12)
    ctx.setLineCap(.round)
    ctx.addArc(center: CGPoint(x: 682, y: 196), radius: 50, startAngle: -.pi / 2, endAngle: -.pi / 2 + 4.2, clockwise: false)
    ctx.strokePath()
    ctx.restoreGState()
    drawTextMid(ctx, "67%", font: font(20, .bold), color: col(0x1D1D1F), cx: 682, cy: 196)
    fillRR(ctx, CGRect(x: 610, y: 276, width: 144, height: 10), 5, fill: col(0xC6CAD2))
    // card 3
    fillRR(ctx, CGRect(x: 214, y: 356, width: 566, height: 152), 16, fill: col(0xFFFFFF), stroke: col(0xE2E5EA), lineWidth: 1)
    for i in 0..<3 {
        let y = 384 + CGFloat(i) * 38
        fillRR(ctx, CGRect(x: 238, y: y, width: 140 + CGFloat((i * 31) % 60), height: 10), 5, fill: col(0xC6CAD2))
        fillRR(ctx, CGRect(x: 420, y: y, width: 200, height: 10), 5, fill: col(0xE1E4E9))
        fillRR(ctx, CGRect(x: 650, y: y, width: 100, height: 10), 5, fill: col(0xD3D7DD))
    }
    ctx.restoreGState()
    ctx.restoreGState()
}

func drawDoc(_ ctx: CGContext, rect: CGRect, dim: CGFloat = 0) {
    let s = rect.width / 800
    let H: CGFloat = 540
    ctx.saveGState()
    ctx.translateBy(x: rect.minX, y: rect.minY)
    ctx.scaleBy(x: s, y: s)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 18), blur: 40, color: col(0x000000, 0.55))
    ctx.setFillColor(col(0xF2F3F5))
    ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 800, height: H), cornerWidth: 22, cornerHeight: 22, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 800, height: H), cornerWidth: 22, cornerHeight: 22, transform: nil))
    ctx.clip()
    fillRect(ctx, CGRect(x: 0, y: 0, width: 800, height: 46), col(0xE3E5E9))
    drawTrafficLights(ctx, y: 23)
    drawTextMid(ctx, "项目笔记 — 情景演示", font: font(15, .semibold), color: col(0x1D1D1F), cx: 400, cy: 23)
    fillRect(ctx, CGRect(x: 0, y: 46, width: 800, height: H - 46), col(0xF5F6F8))
    drawText(ctx, "项目笔记", font: font(26, .bold), color: col(0x1D1D1F), x: 54, baseline: 112)
    for i in 0..<11 {
        let y = 150 + CGFloat(i) * 30
        let w: CGFloat = i == 4 ? 360 : (i == 9 ? 420 : 600 + CGFloat((i * 53) % 80))
        fillRR(ctx, CGRect(x: 54, y: y, width: w, height: 10), 5, fill: col(0xD4D8DF))
    }
    fillRR(ctx, CGRect(x: 54, y: 150 + 5 * 30, width: 520, height: 14), 7, fill: col(0xE6C9A8, 0.9))
    if dim > 0 {
        fillRect(ctx, CGRect(x: 0, y: 0, width: 800, height: H), col(0x000000, CGFloat(dim)))
    }
    ctx.restoreGState()
    ctx.restoreGState()
}

func drawSaveDialog(_ ctx: CGContext, center: CGPoint, scale: CGFloat = 1) {
    let w: CGFloat = 480, h: CGFloat = 236
    let rect = CGRect(x: center.x - w * scale / 2, y: center.y - h * scale / 2, width: w * scale, height: h * scale)
    ctx.saveGState()
    ctx.translateBy(x: rect.minX, y: rect.minY)
    ctx.scaleBy(x: scale, y: scale)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 24), blur: 60, color: col(0x000000, 0.55))
    ctx.setFillColor(col(0xF5F5F7))
    ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: w, height: h), cornerWidth: 18, cornerHeight: 18, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()
    // icon
    let ir = CGRect(x: 26, y: 24, width: 50, height: 50)
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: ir, cornerWidth: 12, cornerHeight: 12, transform: nil))
    ctx.clip()
    if let img = iconImg { drawImage(ctx, img, in: ir) }
    ctx.restoreGState()
    drawText(ctx, "要存储“项目笔记”的更改吗？", font: font(21, .semibold), color: col(0x1D1D1F), x: 92, baseline: 48)
    drawText(ctx, "如果不存储，你的更改将会丢失。", font: font(15, .regular), color: col(0x6E6E73), x: 92, baseline: 78)
    // buttons
    let by: CGFloat = h - 66, bh: CGFloat = 38
    let buttons: [(String, CGFloat, Bool)] = [("不存储", 118, false), ("取消", 92, false), ("存储", 108, true)]
    var bx: CGFloat = w - 24
    for (title, bw, primary) in buttons.reversed() {
        bx -= bw
        let br = CGRect(x: bx, y: by, width: bw, height: bh)
        if primary {
            fillRR(ctx, br, 9, fill: col(0x1E2023))
            drawTextMid(ctx, title, font: font(15, .semibold), color: col(0xFFFFFF), cx: br.midX, cy: br.midY - 1)
        } else {
            fillRR(ctx, br, 9, fill: col(0xFFFFFF), stroke: col(0xD0D3D8), lineWidth: 1)
            drawTextMid(ctx, title, font: font(15, .medium), color: col(0x1D1D1F), cx: br.midX, cy: br.midY - 1)
        }
        bx -= 10
    }
    ctx.restoreGState()
}