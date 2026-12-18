import Foundation
import AppKit
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

// MARK: - Shared scene helpers

func drawRipple(_ ctx: CGContext, center: CGPoint, startRadius: CGFloat, extra: CGFloat, progress: Double, alpha: CGFloat = 0.3, lineWidth: CGFloat = 2.5) {
    guard progress > 0, progress < 1 else { return }
    let r = startRadius + CGFloat(easeOut(progress)) * extra
    ctx.saveGState()
    ctx.setStrokeColor(col(0xFFFFFF, alpha * CGFloat(1 - progress)))
    ctx.setLineWidth(lineWidth)
    ctx.addArc(center: center, radius: r, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()
    ctx.restoreGState()
}

func drawGlow(_ ctx: CGContext, center: CGPoint, radius: CGFloat, alpha: CGFloat) {
    guard alpha > 0.002 else { return }
    if let g = CGGradient(colorsSpace: SRGB, colors: [col(0xFFFFFF, 0.12 * alpha), col(0xFFFFFF, 0)] as CFArray, locations: [0, 1]) {
        ctx.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
    }
}

// MARK: - Landscape scenes (1920x1080, 50s)

func scenePainL(_ ctx: CGContext, _ t: Double) {
    let winRect = CGRect(x: 560, y: 120, width: 800, height: 540)
    let quitP = easeInOut(prog(t, 11.28, 0.55))
    var shake: CGFloat = 0
    for s in [1.05, 4.5, 5.3, 6.05] {
        let u = t - s
        if u > 0 && u < 0.25 { shake += CGFloat(sin(u * 90) * 4.0 * (1 - u / 0.25)) }
    }
    withAlpha(ctx, 1 - quitP) {
        let sc = 1 - 0.045 * quitP
        let sr = winRect.insetBy(dx: winRect.width * (1 - sc) / 2, dy: winRect.height * (1 - sc) / 2)
            .offsetBy(dx: shake, dy: CGFloat(quitP * 10))
        drawWeChat(ctx, rect: sr)
    }
    // badge
    drawPill(ctx, text: "情景演示", x: 112, cy: 66, align: .left, size: 20, weight: .medium,
             fg: col(0xFFFFFF, 0.55), bg: col(0xFFFFFF, 0.06), stroke: col(0xFFFFFF, 0.09), padH: 18, height: 40)

    let k1 = CGPoint(x: 884, y: 812), k2 = CGPoint(x: 1036, y: 812)
    let taps: [(Double, Double)] = [(1.05, 0.16), (4.5, 0.14), (5.3, 0.13), (6.05, 0.13)]
    var press: Double = 0
    for (s, d) in taps { press = max(press, bump(t, s, rise: 0.05, hold: d, fall: 0.14)) }
    let holdStart = 9.3, holdEnd = 11.25
    let holdDown = prog(t, holdStart, 0.08) * (1 - prog(t, holdEnd, 0.1))
    press = max(press, holdDown)
    drawKeycap(ctx, center: k1, size: 96, label: "⌘", pressed: press)
    drawKeycap(ctx, center: k2, size: 96, label: "Q", pressed: press, glow: holdDown * 0.8)
    for (s, _) in taps { drawRipple(ctx, center: k2, startRadius: 62, extra: 520, progress: prog(t, s, 0.55)) }
    if t > holdStart - 0.1 && t < holdEnd + 0.7 {
        let hp = prog(t, holdStart + 0.05, holdEnd - holdStart - 0.05)
        drawHoldRing(ctx, center: k2, radius: 72, progress: hp, width: 8, alpha: 1 - prog(t, holdEnd + 0.25, 0.3))
    }
    if t >= 11.35 {
        let p = easeOut(prog(t, 11.35, 0.45))
        drawTextMid(ctx, "原来，要长按才能退出", font: font(76, .bold), color: col(0xF5F5F7, CGFloat(p)), cx: 960, cy: 392)
        let lw = 360 * CGFloat(p)
        fillRR(ctx, CGRect(x: 960 - lw / 2, y: 456, width: lw, height: 4), 2, fill: col(0xFFFFFF, 0.25))
    }
    drawCaption(ctx, "按一下 ⌘Q，退出软件", t: t, from: 0.35, to: 4.0, cx: 960, cy: 1000, size: 32)
    drawCaption(ctx, "没反应", t: t, from: 4.2, to: 5.2, cx: 960, cy: 1000, size: 34)
    drawCaption(ctx, "再按一次", t: t, from: 5.3, to: 6.0, cx: 960, cy: 1000, size: 34)
    drawCaption(ctx, "还是没反应", t: t, from: 6.1, to: 8.95, cx: 960, cy: 1000, size: 34)
    drawCaption(ctx, "一直按住，进度环填满才退出", t: t, from: 9.2, to: 11.15, cx: 960, cy: 1000, size: 32)
    drawCaption(ctx, "直到长按，它才终于退出", t: t, from: 11.45, to: 13.0, cx: 960, cy: 1000, size: 32)
}

func sceneRevealL(_ ctx: CGContext, _ t: Double) {
    let lt = t - 13.0
    let gp = easeOut(prog(lt, 0, 0.8))
    drawGlow(ctx, center: CGPoint(x: 960, y: 360), radius: 480, alpha: CGFloat(gp))
    let lp = prog(lt, 0.0, 0.6)
    if lp > 0 {
        withAlpha(ctx, easeOut(lp)) {
            drawLogo(ctx, center: CGPoint(x: 960, y: 356), size: 230, scale: CGFloat(0.75 + 0.25 * easeOutBack(lp)))
        }
    }
    let tp = easeOut(prog(lt, 0.3, 0.5))
    if tp > 0 { drawTextMid(ctx, "还我快捷键 BackQ", font: font(80, .bold), color: col(0xF5F5F7, CGFloat(tp)), cx: 960, cy: 566 + CGFloat((1 - tp) * 18)) }
    let sp = easeOut(prog(lt, 0.55, 0.5))
    if sp > 0 { drawTextMid(ctx, "把 ⌘Q 还给用户，按一下立即退出", font: font(34, .medium), color: col(0xA1A1A6, CGFloat(sp)), cx: 960, cy: 656 + CGFloat((1 - sp) * 12)) }

    let pills = ["系统级接管", "标准退出", "完全离线"]
    let starts = [1.05, 1.2, 1.35]
    let pf = font(24, .semibold)
    let widths = pills.map { textWidth($0, font: pf) + 52 }
    let gap: CGFloat = 16
    let total = widths.reduce(0, +) + gap * 2
    var x = 960 - total / 2
    for (i, s) in pills.enumerated() {
        let p = prog(lt, starts[i], 0.38)
        if p > 0 {
            withAlpha(ctx, easeOut(p)) {
                drawPill(ctx, text: s, x: x + widths[i] / 2, cy: 752 + CGFloat((1 - easeOut(p)) * 10), size: 24,
                         fg: col(0xF5F5F7, 0.9), padH: 26, height: 50, scale: CGFloat(0.9 + 0.1 * easeOutBack(p)))
            }
        }
        x += widths[i] + gap
    }
    if lt > 1.3 {
        let press = bump(lt, 2.75, rise: 0.05, hold: 0.06, fall: 0.16)
        withAlpha(ctx, easeOut(prog(lt, 1.35, 0.4))) {
            drawKeycap(ctx, center: CGPoint(x: 900, y: 866), size: 68, label: "⌘", pressed: press)
            drawKeycap(ctx, center: CGPoint(x: 984, y: 866), size: 68, label: "Q", pressed: press, glow: press)
        }
        drawRipple(ctx, center: CGPoint(x: 984, y: 866), startRadius: 46, extra: 150, progress: prog(lt, 2.75, 0.6), alpha: 0.22)
    }
    drawCaption(ctx, "按一下 ⌘Q，它替你发出标准退出请求", t: lt, from: 2.6, to: 4.85, cx: 960, cy: 1000, size: 30)
}

func sceneCompareL(_ ctx: CGContext, _ t: Double) {
    let lt = t - 18.0
    let lx: CGFloat = 110, rx: CGFloat = 990, py: CGFloat = 118, pw: CGFloat = 820, ph: CGFloat = 786
    fillRR(ctx, CGRect(x: lx, y: py, width: pw, height: ph), 30, fill: col(0x111316), stroke: col(0xFFFFFF, 0.07), lineWidth: 1.5)
    fillRR(ctx, CGRect(x: rx, y: py, width: pw, height: ph), 30, fill: col(0x121518), stroke: col(0x30D158, 0.20), lineWidth: 1.5)

    drawPill(ctx, text: "接管前", x: lx + 30, cy: py + 52, align: .left, size: 24, fg: col(0xF5F5F7, 0.78),
             bg: col(0xFFFFFF, 0.07), stroke: col(0xFFFFFF, 0.10), padH: 22, height: 46)
    drawText(ctx, "长按才能退出", font: font(24, .medium), color: col(0xA1A1A6), x: lx + pw - 32, baseline: py + 62, align: .right)
    drawPill(ctx, text: "BackQ 接管中", x: rx + 30, cy: py + 52, align: .left, size: 24, fg: col(0xD9FFE2),
             bg: col(0x30D158, 0.14), stroke: col(0x30D158, 0.30), padH: 22, height: 46, dot: col(0x30D158))
    drawText(ctx, "按一下即可", font: font(24, .medium), color: col(0xA1A1A6), x: rx + pw - 32, baseline: py + 62, align: .right)

    let winW: CGFloat = 500
    let lWin = CGRect(x: lx + (pw - winW) / 2, y: py + 128, width: winW, height: winW * 540 / 800)
    let rWin = CGRect(x: rx + (pw - winW) / 2, y: py + 128, width: winW, height: winW * 540 / 800)

    let holdStart = 0.75, holdDur = 3.6
    let lQuit = easeInOut(prog(lt, holdStart + holdDur, 0.5))
    withAlpha(ctx, 1 - lQuit) {
        drawWeChat(ctx, rect: lWin.insetBy(dx: lWin.width * CGFloat(lQuit) * 0.02, dy: lWin.height * CGFloat(lQuit) * 0.02))
    }
    let press = bump(lt, 2.05, rise: 0.05, hold: 0.06, fall: 0.15)
    let rQuit = easeInOut(prog(lt, 2.2, 0.5))
    withAlpha(ctx, 1 - rQuit) {
        drawWeChat(ctx, rect: rWin.insetBy(dx: rWin.width * CGFloat(rQuit) * 0.02, dy: rWin.height * CGFloat(rQuit) * 0.02))
    }
    let cp = prog(lt, 2.85, 0.45)
    if cp > 0 {
        withAlpha(ctx, easeOut(cp)) {
            drawCheck(ctx, center: CGPoint(x: rWin.midX, y: rWin.midY), radius: 46, scale: CGFloat(0.5 + 0.5 * easeOutBack(cp)))
        }
    }

    let lq = CGPoint(x: lx + pw / 2 + 56, y: py + ph - 116)
    let lcmd = CGPoint(x: lx + pw / 2 - 56, y: py + ph - 116)
    let holdProg = prog(lt, holdStart + 0.1, holdDur - 0.05)
    let lPress = prog(lt, holdStart, 0.08) * (1 - prog(lt, holdStart + holdDur, 0.12))
    drawKeycap(ctx, center: lcmd, size: 72, label: "⌘", pressed: lPress > 0.01 ? lPress : 0)
    drawKeycap(ctx, center: lq, size: 72, label: "Q", pressed: lPress, glow: lPress * 0.8)
    drawHoldRing(ctx, center: lq, radius: 54, progress: holdProg, width: 6)
    let rq = CGPoint(x: rx + pw / 2 + 56, y: py + ph - 116)
    let rcmd = CGPoint(x: rx + pw / 2 - 56, y: py + ph - 116)
    drawKeycap(ctx, center: rcmd, size: 72, label: "⌘", pressed: press)
    drawKeycap(ctx, center: rq, size: 72, label: "Q", pressed: press, glow: press)

    drawTextMid(ctx, "按住约 2 秒，才能退出", font: font(24, .medium), color: col(0xA1A1A6), cx: lx + pw / 2 + 20, cy: py + ph - 30)
    drawTextMid(ctx, "按一下，立即退出", font: font(26, .semibold), color: col(0x30D158, CGFloat(prog(lt, 2.8, 0.3))), cx: rx + pw / 2 + 20, cy: py + ph - 30)

    drawCaption(ctx, "同一款应用，左边还在等长按", t: lt, from: 0.35, to: 3.5, cx: 960, cy: 1000, size: 30)
    drawCaption(ctx, "右边，按一下已经退出", t: lt, from: 3.6, to: 5.4, cx: 960, cy: 1000, size: 30)
    drawCaption(ctx, "标准退出请求，不是强杀", t: lt, from: 5.6, to: 7.0, cx: 960, cy: 1000, size: 30)
}

func sceneBuddyL(_ ctx: CGContext, _ t: Double) {
    let lt = t - 25.0
    let quitP = easeInOut(prog(lt, 1.15, 0.55))
    if lt < 4.0 {
        let win = CGRect(x: 550, y: 130, width: 820, height: 553.5)
        withAlpha(ctx, 1 - quitP) {
            drawBuddy(ctx, rect: win.insetBy(dx: win.width * CGFloat(quitP) * 0.02, dy: win.height * CGFloat(quitP) * 0.02))
        }
        let press = bump(lt, 1.0, rise: 0.05, hold: 0.06, fall: 0.15)
        let k1 = CGPoint(x: 890, y: 800), k2 = CGPoint(x: 1030, y: 800)
        withAlpha(ctx, 1 - prog(lt, 1.9, 0.3)) {
            drawKeycap(ctx, center: k1, size: 88, label: "⌘", pressed: press)
            drawKeycap(ctx, center: k2, size: 88, label: "Q", pressed: press, glow: press)
        }
        drawRipple(ctx, center: k2, startRadius: 55, extra: 420, progress: prog(lt, 1.0, 0.55), alpha: 0.3)
    }
    drawCaption(ctx, "换一个应用，同样生效", t: lt, from: 0.3, to: 2.0, cx: 960, cy: 1000, size: 30)
    let hp = easeOut(prog(lt, 1.75, 0.5))
    if hp > 0 {
        drawTextMid(ctx, "某 Buddy，也一样", font: font(68, .bold), color: col(0xF5F5F7, CGFloat(hp)), cx: 960, cy: 244 + CGFloat((1 - hp) * 16))
    }
    let cardW: CGFloat = 430, cardH: CGFloat = 240, gap: CGFloat = 60
    let startX = 960 - (cardW * 2 + gap) / 2
    let apps: [(String, String)] = [("bubble.left.and.bubble.right.fill", "某信"), ("checklist", "某 Buddy")]
    for (i, app) in apps.enumerated() {
        let p = easeOut(prog(lt, 2.55 + Double(i) * 0.15, 0.5))
        if p <= 0 { continue }
        let rect = CGRect(x: startX + CGFloat(i) * (cardW + gap), y: 420 + CGFloat((1 - p) * 24), width: cardW, height: cardH)
        withAlpha(ctx, p) {
            fillRR(ctx, rect, 28, fill: col(0x131518), stroke: col(0xFFFFFF, 0.08), lineWidth: 1.5)
            let tr = CGRect(x: rect.minX + 36, y: rect.minY + 44, width: 84, height: 84)
            fillRR(ctx, tr, 22, fill: col(0xFFFFFF, 0.08))
            drawSymbol(ctx, name: app.0, rect: tr.insetBy(dx: 22, dy: 22), color: col(0xF5F5F7, 0.92))
            drawText(ctx, app.1, font: font(34, .semibold), color: col(0xF5F5F7), x: rect.minX + 142, baseline: rect.minY + 82)
            drawText(ctx, "按一下 ⌘Q，立即退出", font: font(22, .medium), color: col(0xA1A1A6), x: rect.minX + 142, baseline: rect.minY + 118)
            drawCheck(ctx, center: CGPoint(x: rect.maxX - 56, y: rect.maxY - 54), radius: 22)
        }
    }
    drawCaption(ctx, "不必再等着长按了", t: lt, from: 1.9, to: 2.6, cx: 960, cy: 910, size: 30)
    drawCaption(ctx, "聊天、办公、日常应用，一次接管", t: lt, from: 3.2, to: 6.0, cx: 960, cy: 1000, size: 30)
}

func sceneScopeL(_ ctx: CGContext, _ t: Double) {
    let lt = t - 31.0
    let card = CGRect(x: 440, y: 96, width: 1040, height: 760)
    fillRR(ctx, card, 36, fill: col(0x121417), stroke: col(0xFFFFFF, 0.08), lineWidth: 1.5)
    let pulse = CGFloat(0.75 + 0.25 * sin(lt * 2.4))
    circleFill(ctx, CGPoint(x: 512, y: 162), 14, col(0x30D158, 0.22 * pulse))
    circleFill(ctx, CGPoint(x: 512, y: 162), 8, col(0x30D158))
    drawText(ctx, "接管中", font: font(36, .bold), color: col(0xF5F5F7), x: 540, baseline: 175)
    drawText(ctx, "BackQ", font: font(24, .semibold), color: col(0x6E6E73), x: 1432, baseline: 173, align: .right)
    fillRect(ctx, CGRect(x: 488, y: 216, width: 944, height: 1), col(0xFFFFFF, 0.07))

    drawText(ctx, "接管范围", font: font(32, .semibold), color: col(0xF5F5F7), x: 488, baseline: 300)
    let listP = easeInOut(prog(lt, 3.0, 0.4))
    drawSegmented(ctx, rect: CGRect(x: 1108, y: 258, width: 324, height: 62), labels: ["全局", "仅名单"], progress: CGFloat(listP))
    let hintA = 1 - prog(lt, 3.0, 0.2), hintB = prog(lt, 3.2, 0.25)
    if hintA > 0.01 { drawText(ctx, "对所有前台应用生效（保护名单除外）", font: font(24, .medium), color: col(0xA1A1A6, CGFloat(hintA)), x: 488, baseline: 360) }
    if hintB > 0.01 { drawText(ctx, "仅对名单内的应用生效", font: font(24, .medium), color: col(0xA1A1A6, CGFloat(hintB)), x: 488, baseline: 360) }

    let tiles: [(String, String)] = [("globe", "浏览器"), ("bubble.left.and.bubble.right.fill", "某信"), ("checklist", "某 Buddy"), ("music.note", "音乐"), ("doc.text.fill", "文稿")]
    let ts: CGFloat = 136, tgap: CGFloat = 40
    let totalW = ts * 5 + tgap * 4
    let sx = 960 - totalW / 2
    for (i, tile) in tiles.enumerated() {
        let isListed = (i == 1 || i == 2)
        let active: Double = listP <= 0.001 ? 1 : (isListed ? 1 : 1 - listP)
        drawAppTile(ctx, rect: CGRect(x: sx + CGFloat(i) * (ts + tgap), y: 430, width: ts, height: ts), symbol: tile.0, name: tile.1, active: active)
    }
    let exP = easeOut(prog(lt, 4.9, 0.4))
    if exP > 0 {
        let y: CGFloat = 700
        fillRR(ctx, CGRect(x: 488, y: y, width: 944, height: 76), 18, fill: col(0xFFFFFF, 0.04), stroke: col(0xFFFFFF, 0.07), lineWidth: 1)
        drawText(ctx, "排除应用", font: font(26, .semibold), color: col(0xF5F5F7, 0.9 * CGFloat(exP)), x: 516, baseline: y + 46)
        drawText(ctx, "保护名单与排除项，随时可添加、移除", font: font(24, .medium), color: col(0xA1A1A6, CGFloat(exP)), x: 1412, baseline: y + 46, align: .right)
    }
    drawCaption(ctx, "全局接管所有前台应用", t: lt, from: 0.35, to: 3.0, cx: 960, cy: 1000, size: 30)
    drawCaption(ctx, "也可以只接管名单里的应用，还能随时排除", t: lt, from: 3.3, to: 7.0, cx: 960, cy: 1000, size: 30)
}

func sceneStandardL(_ ctx: CGContext, _ t: Double) {
    let lt = t - 38.0
    let win = CGRect(x: 140, y: 170, width: 760, height: 513)
    drawDoc(ctx, rect: win, dim: 0.38)
    let dp = prog(lt, 0.35, 0.4)
    if dp > 0 {
        withAlpha(ctx, easeOut(dp)) {
            drawSaveDialog(ctx, center: CGPoint(x: win.midX, y: win.midY), scale: CGFloat(0.92 + 0.08 * easeOutBack(dp)))
        }
    }
    let cards: [(String, String, String, Double)] = [
        ("checkmark.shield", "标准退出，绝不强杀", "等效 Dock 右键退出，保留应用自身的确认", 0.5),
        ("eye.slash", "关窗后，后台继续接管", "Dock 不常驻，⌘Q 保护照常运行", 2.2),
    ]
    for (i, c) in cards.enumerated() {
        let p = easeOut(prog(lt, c.3, 0.5))
        if p <= 0 { continue }
        let rect = CGRect(x: 980, y: 190 + CGFloat(i) * 250, width: 800, height: 220)
        withAlpha(ctx, p) {
            fillRR(ctx, rect, 28, fill: col(0x121417), stroke: col(0xFFFFFF, 0.08), lineWidth: 1.5)
            let tr = CGRect(x: rect.minX + 40, y: rect.minY + 48, width: 72, height: 72)
            fillRR(ctx, tr, 20, fill: col(0xFFFFFF, 0.07))
            drawSymbol(ctx, name: c.0, rect: tr.insetBy(dx: 18, dy: 18), color: col(0xF5F5F7, 0.92))
            drawText(ctx, c.1, font: font(40, .bold), color: col(0xF5F5F7), x: rect.minX + 140, baseline: rect.minY + 80)
            drawText(ctx, c.2, font: font(24, .medium), color: col(0xA1A1A6), x: rect.minX + 140, baseline: rect.minY + 128)
        }
    }
    drawCaption(ctx, "它不是强杀，保存确认仍然保留", t: lt, from: 0.4, to: 2.2, cx: 960, cy: 1000, size: 30)
    drawCaption(ctx, "关闭窗口后，接管继续在后台运行", t: lt, from: 2.4, to: 5.0, cx: 960, cy: 1000, size: 30)
}

func sceneEndL(_ ctx: CGContext, _ t: Double) {
    let lt = t - 43.0
    drawGlow(ctx, center: CGPoint(x: 960, y: 320), radius: 540, alpha: 1)
    let lp = easeOut(prog(lt, 0.0, 0.5))
    if lp > 0 {
        withAlpha(ctx, lp) { drawLogo(ctx, center: CGPoint(x: 960, y: 290), size: 176, scale: CGFloat(0.86 + 0.14 * easeOutBack(prog(lt, 0, 0.55)))) }
    }
    let tp = easeOut(prog(lt, 0.2, 0.5))
    if tp > 0 { drawTextMid(ctx, "还我快捷键 BackQ", font: font(70, .bold), color: col(0xF5F5F7, CGFloat(tp)), cx: 960, cy: 452 + CGFloat((1 - tp) * 14)) }
    let sp = easeOut(prog(lt, 0.35, 0.5))
    if sp > 0 { drawTextMid(ctx, "把 ⌘Q 还给用户，按一下立即退出", font: font(32, .medium), color: col(0xA1A1A6, CGFloat(sp)), cx: 960, cy: 536) }

    let rows = [["全开源 · MIT", "完全离线 · 无网络上传"], ["标准退出 · 绝不强杀", "本地运行 · 开源透明 · 安全可靠"]]
    let starts = [[0.9, 1.1], [1.3, 1.5]]
    let pf = font(28, .semibold)
    for (r, row) in rows.enumerated() {
        let widths = row.map { textWidth($0, font: pf) + 64 }
        let gap: CGFloat = 20
        let total = widths.reduce(0, +) + gap
        var x = 960 - total / 2
        let cy = 626 + CGFloat(r) * 78
        for (i, s) in row.enumerated() {
            let p = prog(lt, starts[r][i], 0.4)
            if p > 0 {
                withAlpha(ctx, easeOut(p)) {
                    drawPill(ctx, text: s, x: x + widths[i] / 2, cy: cy + CGFloat((1 - easeOut(p)) * 10), size: 28,
                             fg: col(0xF5F5F7, 0.92), bg: col(0xFFFFFF, 0.06), stroke: col(0xFFFFFF, 0.12),
                             padH: 32, height: 62, scale: CGFloat(0.92 + 0.08 * easeOutBack(p)))
                }
            }
            x += widths[i] + gap
        }
    }
    let cp = prog(lt, 1.95, 0.5)
    if cp > 0 {
        withAlpha(ctx, easeOut(cp)) {
            let w: CGFloat = 600, h: CGFloat = 100
            let rect = CGRect(x: 960 - w / 2, y: 842 - h / 2 + CGFloat((1 - easeOut(cp)) * 16), width: w, height: h)
            fillRR(ctx, rect, 50, fill: col(0xFFFFFF, 0.09), stroke: col(0xFFFFFF, 0.30), lineWidth: 1.5)
            drawTextMid(ctx, "项目地址见评论区", font: font(46, .bold), color: col(0xF5F5F7), cx: 960, cy: rect.midY - 2)
        }
    }
    let fp = easeOut(prog(lt, 2.4, 0.5))
    if fp > 0 {
        drawTextMid(ctx, "macOS 26+ · Apple Silicon · 需辅助功能权限，仅识别 ⌘Q", font: font(21, .medium), color: col(0x6E6E73, CGFloat(fp)), cx: 960, cy: 970)
    }
}

// MARK: - Portrait scenes (1080x1920, 40s)

func scenePainP(_ ctx: CGContext, _ t: Double) {
    let win = CGRect(x: 90, y: 360, width: 900, height: 607.5)
    let quitP = easeInOut(prog(t, 9.22, 0.5))
    var shake: CGFloat = 0
    for s in [0.85, 3.45, 4.15, 4.8] {
        let u = t - s
        if u > 0 && u < 0.25 { shake += CGFloat(sin(u * 90) * 5.0 * (1 - u / 0.25)) }
    }
    withAlpha(ctx, 1 - quitP) {
        let sc = 1 - 0.04 * quitP
        let sr = win.insetBy(dx: win.width * (1 - sc) / 2, dy: win.height * (1 - sc) / 2).offsetBy(dx: shake, dy: CGFloat(quitP * 8))
        drawWeChat(ctx, rect: sr)
    }
    let k1 = CGPoint(x: 446, y: 1362), k2 = CGPoint(x: 626, y: 1362)
    let taps: [(Double, Double)] = [(0.85, 0.15), (3.45, 0.14), (4.15, 0.13), (4.8, 0.13)]
    var press: Double = 0
    for (s, d) in taps { press = max(press, bump(t, s, rise: 0.05, hold: d, fall: 0.14)) }
    let hs = 7.28, he = 9.18
    let holdDown = prog(t, hs, 0.08) * (1 - prog(t, he, 0.1))
    press = max(press, holdDown)
    drawKeycap(ctx, center: k1, size: 124, label: "⌘", pressed: press)
    drawKeycap(ctx, center: k2, size: 124, label: "Q", pressed: press, glow: holdDown * 0.8)
    for (s, _) in taps { drawRipple(ctx, center: k2, startRadius: 88, extra: 300, progress: prog(t, s, 0.6), alpha: 0.24, lineWidth: 2.5) }
    if t > hs - 0.1 && t < he + 0.7 {
        let hp = prog(t, hs + 0.05, he - hs - 0.05)
        drawHoldRing(ctx, center: k2, radius: 92, progress: hp, width: 10, alpha: 1 - prog(t, he + 0.2, 0.3))
    }
    let cp = easeOut(prog(t, 9.0, 0.45))
    if cp > 0 {
        drawTextMid(ctx, "原来，要长按才能退出", font: font(58, .bold), color: col(0xF5F5F7, CGFloat(cp)), cx: 540, cy: 1085 + CGFloat((1 - cp) * 12))
    }
    drawCaption(ctx, "按 ⌘Q，退出软件", t: t, from: 0.3, to: 3.2, cx: 540, cy: 1085, size: 46)
    drawCaption(ctx, "没反应", t: t, from: 3.36, to: 4.1, cx: 540, cy: 1085, size: 48)
    drawCaption(ctx, "再按一次", t: t, from: 4.16, to: 4.74, cx: 540, cy: 1085, size: 48)
    drawCaption(ctx, "还是没反应", t: t, from: 4.86, to: 7.1, cx: 540, cy: 1085, size: 48)
    drawCaption(ctx, "一直按住…", t: t, from: 7.24, to: 8.9, cx: 540, cy: 1085, size: 44)
}

func sceneRevealP(_ ctx: CGContext, _ t: Double) {
    let lt = t - 10.0
    let gp = easeOut(prog(lt, 0, 0.8))
    drawGlow(ctx, center: CGPoint(x: 540, y: 640), radius: 560, alpha: CGFloat(gp))
    let lp = prog(lt, 0, 0.55)
    if lp > 0 {
        withAlpha(ctx, easeOut(lp)) {
            drawLogo(ctx, center: CGPoint(x: 540, y: 640), size: 280, scale: CGFloat(0.75 + 0.25 * easeOutBack(lp)))
        }
    }
    let tp = easeOut(prog(lt, 0.3, 0.5))
    if tp > 0 { drawTextMid(ctx, "还我快捷键 BackQ", font: font(68, .bold), color: col(0xF5F5F7, CGFloat(tp)), cx: 540, cy: 890 + CGFloat((1 - tp) * 16)) }
    let sp = easeOut(prog(lt, 0.5, 0.5))
    if sp > 0 { drawTextMid(ctx, "把 ⌘Q 还给用户", font: font(34, .medium), color: col(0xA1A1A6, CGFloat(sp)), cx: 540, cy: 976) }
    let pp = prog(lt, 0.9, 0.45)
    if pp > 0 {
        withAlpha(ctx, easeOut(pp)) {
            drawPill(ctx, text: "按一下，立即退出", x: 540, cy: 1126, size: 34, fg: col(0xF5F5F7, 0.95),
                     bg: col(0xFFFFFF, 0.07), stroke: col(0xFFFFFF, 0.14), padH: 34, height: 72,
                     scale: CGFloat(0.92 + 0.08 * easeOutBack(pp)))
        }
    }
    let kp = easeOut(prog(lt, 1.6, 0.45))
    if kp > 0 {
        let press = bump(lt, 2.4, rise: 0.05, hold: 0.06, fall: 0.16)
        withAlpha(ctx, kp) {
            drawKeycap(ctx, center: CGPoint(x: 480, y: 1380), size: 96, label: "⌘", pressed: press)
            drawKeycap(ctx, center: CGPoint(x: 604, y: 1380), size: 96, label: "Q", pressed: press, glow: press)
        }
        drawRipple(ctx, center: CGPoint(x: 604, y: 1380), startRadius: 64, extra: 190, progress: prog(lt, 2.4, 0.6), alpha: 0.26)
    }
}

func sceneWeChatP(_ ctx: CGContext, _ t: Double) {
    let lt = t - 14.0
    let win = CGRect(x: 90, y: 380, width: 900, height: 607.5)
    let holdStart = 0.4, holdDur = 2.0
    let lQuit = easeInOut(prog(lt, holdStart + holdDur, 0.45))
    if lt < 2.95 {
        withAlpha(ctx, 1 - lQuit) { drawWeChat(ctx, rect: win) }
    }
    let inP = easeOut(prog(lt, 2.95, 0.4))
    let rQuit = easeInOut(prog(lt, 3.6, 0.45))
    if inP > 0 && lt < 4.7 {
        withAlpha(ctx, inP * (1 - rQuit)) {
            drawWeChat(ctx, rect: win.insetBy(dx: win.width * CGFloat(rQuit) * 0.02, dy: win.height * CGFloat(rQuit) * 0.02))
        }
    }
    let cp = prog(lt, 4.2, 0.45)
    if cp > 0 && lt < 6.85 {
        withAlpha(ctx, easeOut(cp)) {
            drawCheck(ctx, center: CGPoint(x: win.midX, y: win.midY), radius: 52, scale: CGFloat(0.5 + 0.5 * easeOutBack(cp)))
        }
    }
    if lt < 2.5 {
        drawPill(ctx, text: "接管前 · 要长按", x: 540, cy: 300, size: 28, fg: col(0xF5F5F7, 0.78), bg: col(0xFFFFFF, 0.06),
                 stroke: col(0xFFFFFF, 0.10), padH: 26, height: 56, alpha: CGFloat(1 - prog(lt, 2.35, 0.15)))
    } else {
        drawPill(ctx, text: "BackQ 接管中", x: 540, cy: 300, size: 28, fg: col(0xD9FFE2), bg: col(0x30D158, 0.14),
                 stroke: col(0x30D158, 0.30), padH: 26, height: 56, alpha: CGFloat(prog(lt, 2.5, 0.2)), dot: col(0x30D158))
    }
    let k1 = CGPoint(x: 446, y: 1330), k2 = CGPoint(x: 626, y: 1330)
    let holdProg = prog(lt, holdStart + 0.08, holdDur - 0.08)
    let lPress = prog(lt, holdStart, 0.08) * (1 - prog(lt, holdStart + holdDur, 0.12))
    let press = bump(lt, 3.55, rise: 0.05, hold: 0.06, fall: 0.15)
    let kPress = lt < 2.7 ? lPress : press
    drawKeycap(ctx, center: k1, size: 124, label: "⌘", pressed: kPress)
    drawKeycap(ctx, center: k2, size: 124, label: "Q", pressed: kPress, glow: (lt < 2.7 ? lPress : press) * 0.8)
    if lt < 2.7 { drawHoldRing(ctx, center: k2, radius: 92, progress: holdProg, width: 10) }
    drawRipple(ctx, center: k2, startRadius: 88, extra: 300, progress: prog(lt, 3.55, 0.55), alpha: 0.24, lineWidth: 2.5)
    drawCaption(ctx, "以前：要一直按住", t: lt, from: 0.4, to: 2.2, cx: 540, cy: 1085, size: 44)
    drawCaption(ctx, "某信：按一下，立即退出", t: lt, from: 4.0, to: 7.0, cx: 540, cy: 1070, size: 48)
    drawCaption(ctx, "标准退出请求，不是强杀", t: lt, from: 4.7, to: 6.9, cx: 540, cy: 1146, size: 30, color: col(0xA1A1A6, 0.95), weight: .medium)
}

func sceneBuddyP(_ ctx: CGContext, _ t: Double) {
    let lt = t - 21.0
    let win = CGRect(x: 90, y: 380, width: 900, height: 607.5)
    let inP = easeOut(prog(lt, 0, 0.35))
    let quitP = easeInOut(prog(lt, 1.3, 0.45))
    withAlpha(ctx, inP * (1 - quitP)) {
        drawBuddy(ctx, rect: win.insetBy(dx: win.width * CGFloat(quitP) * 0.02, dy: win.height * CGFloat(quitP) * 0.02))
    }
    let press = bump(lt, 1.15, rise: 0.05, hold: 0.06, fall: 0.15)
    let k1 = CGPoint(x: 446, y: 1330), k2 = CGPoint(x: 626, y: 1330)
    drawKeycap(ctx, center: k1, size: 124, label: "⌘", pressed: press)
    drawKeycap(ctx, center: k2, size: 124, label: "Q", pressed: press, glow: press * 0.8)
    drawRipple(ctx, center: k2, startRadius: 88, extra: 300, progress: prog(lt, 1.15, 0.55), alpha: 0.24, lineWidth: 2.5)
    let cp = prog(lt, 1.95, 0.45)
    if cp > 0 {
        withAlpha(ctx, easeOut(cp)) {
            drawCheck(ctx, center: CGPoint(x: win.midX, y: win.midY), radius: 52, scale: CGFloat(0.5 + 0.5 * easeOutBack(cp)))
        }
    }
    drawPill(ctx, text: "BackQ 接管中", x: 540, cy: 300, size: 28, fg: col(0xD9FFE2), bg: col(0x30D158, 0.14),
             stroke: col(0x30D158, 0.30), padH: 26, height: 56, dot: col(0x30D158))
    drawCaption(ctx, "某 Buddy，也一样", t: lt, from: 1.9, to: 5.0, cx: 540, cy: 1075, size: 52)
}

func sceneScopeP(_ ctx: CGContext, _ t: Double) {
    let lt = t - 26.0
    let card = CGRect(x: 84, y: 380, width: 912, height: 800)
    fillRR(ctx, card, 36, fill: col(0x121417), stroke: col(0xFFFFFF, 0.08), lineWidth: 1.5)
    let pulse = CGFloat(0.75 + 0.25 * sin(lt * 2.4))
    circleFill(ctx, CGPoint(x: 150, y: 466), 13, col(0x30D158, 0.22 * pulse))
    circleFill(ctx, CGPoint(x: 150, y: 466), 7.5, col(0x30D158))
    drawText(ctx, "接管中", font: font(42, .bold), color: col(0xF5F5F7), x: 180, baseline: 480)
    drawText(ctx, "BackQ", font: font(26, .semibold), color: col(0x6E6E73), x: 944, baseline: 478, align: .right)
    fillRect(ctx, CGRect(x: 132, y: 526, width: 816, height: 1), col(0xFFFFFF, 0.07))

    drawText(ctx, "接管范围", font: font(34, .semibold), color: col(0xF5F5F7), x: 132, baseline: 600)
    let listP = easeInOut(prog(lt, 2.4, 0.4))
    drawSegmented(ctx, rect: CGRect(x: 132, y: 630, width: 816, height: 72), labels: ["全局", "仅名单"], progress: CGFloat(listP))
    let hintA = 1 - prog(lt, 2.4, 0.2), hintB = prog(lt, 2.6, 0.25)
    if hintA > 0.01 { drawText(ctx, "对所有前台应用生效（保护名单除外）", font: font(26, .medium), color: col(0xA1A1A6, CGFloat(hintA)), x: 132, baseline: 754) }
    if hintB > 0.01 { drawText(ctx, "仅对名单内的应用生效", font: font(26, .medium), color: col(0xA1A1A6, CGFloat(hintB)), x: 132, baseline: 754) }

    let tiles: [(String, String)] = [("globe", "浏览器"), ("bubble.left.and.bubble.right.fill", "某信"), ("checklist", "某 Buddy"), ("music.note", "音乐"), ("doc.text.fill", "文稿")]
    let ts: CGFloat = 144, tgap: CGFloat = 20
    let total = ts * 5 + tgap * 4
    let sx = 540 - total / 2
    for (i, tile) in tiles.enumerated() {
        let isListed = (i == 1 || i == 2)
        let active: Double = listP <= 0.001 ? 1 : (isListed ? 1 : 1 - listP)
        drawAppTile(ctx, rect: CGRect(x: sx + CGFloat(i) * (ts + tgap), y: 810, width: ts, height: ts), symbol: tile.0, name: tile.1, active: active)
    }
    let exP = easeOut(prog(lt, 3.4, 0.4))
    if exP > 0 {
        let y: CGFloat = 1030
        fillRR(ctx, CGRect(x: 132, y: y, width: 816, height: 76), 18, fill: col(0xFFFFFF, 0.04), stroke: col(0xFFFFFF, 0.07), lineWidth: 1)
        drawText(ctx, "排除应用", font: font(26, .semibold), color: col(0xF5F5F7, 0.9 * CGFloat(exP)), x: 156, baseline: y + 46)
        drawText(ctx, "随时可添加 / 移除", font: font(24, .medium), color: col(0xA1A1A6, CGFloat(exP)), x: 924, baseline: y + 46, align: .right)
    }
    drawCaption(ctx, "全局，接管所有前台应用", t: lt, from: 0.3, to: 2.4, cx: 540, cy: 1280, size: 46)
    drawCaption(ctx, "或仅名单，还能设置排除", t: lt, from: 2.6, to: 5.0, cx: 540, cy: 1280, size: 46)
}

func sceneStandardP(_ ctx: CGContext, _ t: Double) {
    let lt = t - 31.0
    let win = CGRect(x: 90, y: 360, width: 900, height: 607.5)
    let outA = 1 - prog(lt, 2.1, 0.45)
    if outA > 0.01 {
        withAlpha(ctx, outA) {
            drawDoc(ctx, rect: win, dim: 0.38)
            let dp = prog(lt, 0.3, 0.4)
            if dp > 0 {
                withAlpha(ctx, easeOut(dp)) {
                    drawSaveDialog(ctx, center: CGPoint(x: win.midX, y: win.midY), scale: CGFloat(0.92 + 0.08 * easeOutBack(dp)))
                }
            }
        }
    }
    let rows = ["全开源 · MIT", "完全离线 · 无网络上传"]
    for (i, s) in rows.enumerated() {
        let p = prog(lt, 2.25 + Double(i) * 0.2, 0.45)
        if p <= 0 { continue }
        withAlpha(ctx, easeOut(p)) {
            drawPill(ctx, text: s, x: 540, cy: 840 + CGFloat(i) * 130 + CGFloat((1 - easeOut(p)) * 14), size: 40,
                     fg: col(0xF5F5F7, 0.95), bg: col(0xFFFFFF, 0.07), stroke: col(0xFFFFFF, 0.14), padH: 40, height: 86,
                     scale: CGFloat(0.92 + 0.08 * easeOutBack(p)))
        }
    }
    drawCaption(ctx, "标准退出，不是强杀", t: lt, from: 0.35, to: 2.0, cx: 540, cy: 1085, size: 46)
    drawCaption(ctx, "保存确认照常保留", t: lt, from: 0.75, to: 2.1, cx: 540, cy: 1157, size: 34, color: col(0xA1A1A6, 0.95), weight: .medium)
}

func sceneEndP(_ ctx: CGContext, _ t: Double) {
    let lt = t - 35.0
    drawGlow(ctx, center: CGPoint(x: 540, y: 560), radius: 600, alpha: 1)
    let lp = easeOut(prog(lt, 0, 0.5))
    if lp > 0 {
        withAlpha(ctx, lp) { drawLogo(ctx, center: CGPoint(x: 540, y: 560), size: 240, scale: CGFloat(0.86 + 0.14 * easeOutBack(prog(lt, 0, 0.55)))) }
    }
    let tp = easeOut(prog(lt, 0.2, 0.5))
    if tp > 0 { drawTextMid(ctx, "还我快捷键 BackQ", font: font(64, .bold), color: col(0xF5F5F7, CGFloat(tp)), cx: 540, cy: 764 + CGFloat((1 - tp) * 14)) }
    let sp = easeOut(prog(lt, 0.35, 0.5))
    if sp > 0 { drawTextMid(ctx, "把 ⌘Q 还给用户", font: font(32, .medium), color: col(0xA1A1A6, CGFloat(sp)), cx: 540, cy: 846) }

    let facts = ["全开源 · MIT", "完全离线 · 无网络上传", "标准退出 · 绝不强杀", "本地运行 · 开源透明 · 安全可靠"]
    for (i, s) in facts.enumerated() {
        let p = prog(lt, 0.55 + Double(i) * 0.15, 0.4)
        if p <= 0 { continue }
        let fs: CGFloat = i == 3 ? 32 : 34
        withAlpha(ctx, easeOut(p)) {
            drawPill(ctx, text: s, x: 540, cy: 960 + CGFloat(i) * 92 + CGFloat((1 - easeOut(p)) * 12), size: fs,
                     fg: col(0xF5F5F7, 0.93), bg: col(0xFFFFFF, 0.06), stroke: col(0xFFFFFF, 0.12),
                     padH: 40, height: 74, scale: CGFloat(0.92 + 0.08 * easeOutBack(p)))
        }
    }
    let cp = prog(lt, 1.35, 0.45)
    if cp > 0 {
        withAlpha(ctx, easeOut(cp)) {
            let w: CGFloat = 640, h: CGFloat = 104
            let rect = CGRect(x: 540 - w / 2, y: 1390 - h / 2 + CGFloat((1 - easeOut(cp)) * 14), width: w, height: h)
            fillRR(ctx, rect, 52, fill: col(0xFFFFFF, 0.09), stroke: col(0xFFFFFF, 0.30), lineWidth: 1.5)
            drawTextMid(ctx, "项目地址见评论区", font: font(48, .bold), color: col(0xF5F5F7), cx: 540, cy: rect.midY - 2)
        }
    }
    let fp = easeOut(prog(lt, 1.9, 0.5))
    if fp > 0 {
        drawTextMid(ctx, "macOS 26+ · Apple Silicon", font: font(24, .medium), color: col(0x6E6E73, CGFloat(fp)), cx: 540, cy: 1492)
    }
    let fp2 = easeOut(prog(lt, 2.0, 0.5))
    if fp2 > 0 {
        drawTextMid(ctx, "需辅助功能权限，仅识别 ⌘Q", font: font(22, .medium), color: col(0x6E6E73, CGFloat(fp2)), cx: 540, cy: 1530)
    }
}

// MARK: - Frame compositor

func drawFrame(_ ctx: CGContext, t: Double, portrait: Bool) {
    let W: CGFloat = portrait ? 1080 : 1920
    let H: CGFloat = portrait ? 1920 : 1080
    drawBackground(ctx, W: W, H: H)

    if !portrait {
        let cuts: [Double] = [13.0, 18.0, 25.0, 31.0, 38.0, 43.0]
        var active = 0
        for (i, c) in cuts.enumerated() where t >= c { active = i + 1 }
        switch active {
        case 0: scenePainL(ctx, t)
        case 1: sceneRevealL(ctx, t)
        case 2: sceneCompareL(ctx, t)
        case 3: sceneBuddyL(ctx, t)
        case 4: sceneScopeL(ctx, t)
        case 5: sceneStandardL(ctx, t)
        default: sceneEndL(ctx, t)
        }
        for c in cuts {
            let d = clamp(1 - abs(t - c) / 0.2)
            if d > 0 { fillRect(ctx, CGRect(x: 0, y: 0, width: W, height: H), col(0x08090B, CGFloat(d))) }
        }
    } else {
        let cuts: [Double] = [10.0, 14.0, 21.0, 26.0, 31.0, 35.0]
        var active = 0
        for (i, c) in cuts.enumerated() where t >= c { active = i + 1 }
        switch active {
        case 0: scenePainP(ctx, t)
        case 1: sceneRevealP(ctx, t)
        case 2: sceneWeChatP(ctx, t)
        case 3: sceneBuddyP(ctx, t)
        case 4: sceneScopeP(ctx, t)
        case 5: sceneStandardP(ctx, t)
        default: sceneEndP(ctx, t)
        }
        for c in cuts {
            let d = clamp(1 - abs(t - c) / 0.2)
            if d > 0 { fillRect(ctx, CGRect(x: 0, y: 0, width: W, height: H), col(0x08090B, CGFloat(d))) }
        }
    }
}

// MARK: - Frame output

func makeContext(W: Int, H: Int, buffer: UnsafeMutableRawPointer) -> CGContext {
    let ctx = CGContext(data: buffer, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: SRGB,
                        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    ctx.translateBy(x: 0, y: CGFloat(H))
    ctx.scaleBy(x: 1, y: -1)
    return ctx
}

func renderStill(portrait: Bool, t: Double, out: String) {
    let W = portrait ? 1080 : 1920, H = portrait ? 1920 : 1080
    let buf = UnsafeMutableRawPointer.allocate(byteCount: W * H * 4, alignment: 64)
    defer { buf.deallocate() }
    memset(buf, 0, W * H * 4)
    let ctx = makeContext(W: W, H: H, buffer: buf)
    drawFrame(ctx, t: t, portrait: portrait)
    let img = ctx.makeImage()!
    let url = URL(fileURLWithPath: out) as CFURL
    let dest = CGImageDestinationCreateWithURL(url, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, nil)
    CGImageDestinationFinalize(dest)
    print("wrote \(out)")
}

func renderRaw(portrait: Bool) {
    let W = portrait ? 1080 : 1920, H = portrait ? 1920 : 1080
    let fps = 30
    let frames = portrait ? 1200 : 1500
    let bytes = W * H * 4
    let buf = UnsafeMutableRawPointer.allocate(byteCount: bytes, alignment: 64)
    defer { buf.deallocate() }
    for i in 0..<frames {
        autoreleasepool {
            memset(buf, 0, bytes)
            let ctx = makeContext(W: W, H: H, buffer: buf)
            drawFrame(ctx, t: Double(i) / Double(fps), portrait: portrait)
        }
        var off = 0
        while off < bytes {
            let n = write(1, buf + off, bytes - off)
            if n <= 0 { exit(1) }
            off += n
        }
        if i % 150 == 0 { FileHandle.standardError.write("frame \(i)/\(frames)\n".data(using: .utf8)!) }
    }
}

func renderPoster(mode: String, outPrefix: String) {
    let portrait = mode == "portrait"
    let times: [Double] = portrait ? [1.5, 5.5, 8.5, 11.0, 15.0, 17.6, 23.0, 29.5, 32.0, 37.5] : [2.0, 5.6, 10.5, 12.0, 15.8, 20.6, 27.0, 30.0, 35.0, 41.0, 46.0]
    for (i, t) in times.enumerated() {
        autoreleasepool {
            renderStill(portrait: portrait, t: t, out: "\(outPrefix)-\(String(format: "%02d", i))-\(String(format: "%.1f", t)).png")
        }
    }
}

// MARK: - Entry

let args = CommandLine.arguments
if args.count >= 5 && args[1] == "still" {
    renderStill(portrait: args[2] == "portrait", t: Double(args[3])!, out: args[4])
} else if args.count >= 3 && args[1] == "raw" {
    renderRaw(portrait: args[2] == "portrait")
} else if args.count >= 4 && args[1] == "poster" {
    renderPoster(mode: args[2], outPrefix: args[3])
} else if args.count >= 4 && args[1] == "audio" {
    synthAudio(portrait: args[2] == "portrait", outPath: args[3])
} else {
    print("usage: render still <landscape|portrait> <t> <out.png> | raw <landscape|portrait> | poster <mode> <prefix> | audio <landscape|portrait> <out.wav>")
}