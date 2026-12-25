// Draw the Finder background at 1x and 2x. The actual icons are draggable Finder items.
import AppKit
import CoreText

guard CommandLine.arguments.count == 2 else { fatalError("pass an output folder") }
let out = URL(fileURLWithPath: CommandLine.arguments[1])
let width = 660, height = 396

func font(_ style: String, _ points: CGFloat) -> NSFont {
    let name = "MiSans-" + style
    if let installed = NSFont(name: name, size: points) { return installed }
    let home = FileManager.default.homeDirectoryForCurrentUser
    let dir = ProcessInfo.processInfo.environment["MISANS_DIR"]
        .map { URL(fileURLWithPath: $0) } ?? home.appendingPathComponent("Library/Fonts/misans")
    let url = dir.appendingPathComponent(name + ".ttf")
    guard let provider = CGDataProvider(url: url as CFURL), let face = CGFont(provider) else {
        fatalError("MiSans is required. Set MISANS_DIR to the folder containing " + name + ".ttf")
    }
    return CTFontCreateWithGraphicsFont(face, points, nil, nil) as NSFont
}

let title = font("Demibold", 30)
let subtitle = font("Medium", 16)
let caption = font("Regular", 13)
func color(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 255)/255, green: CGFloat((hex >> 8) & 255)/255,
            blue: CGFloat(hex & 255)/255, alpha: 1)
}
func text(_ s: String, top: CGFloat, font: NSFont, ink: Int, center: CGFloat = 330) {
    let str = NSAttributedString(string: s, attributes: [.font:font, .foregroundColor:color(ink)])
    str.draw(at: NSPoint(x: center - str.size().width/2, y: CGFloat(height) - top - str.size().height))
}
func paint(scale: Int, preview: Bool = false) throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width*scale, pixelsHigh: height*scale,
                                  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                  colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = NSSize(width: width, height: height)
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    let g = context.cgContext
    g.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
    let bounds = NSRect(x: 0, y: 0, width: width, height: height)
    NSGradient(starting: color(0xFFFFFF), ending: color(0xF1F3F6))!.draw(in: bounds, angle: -90)
    text("安装还我快捷键", top: 30, font: title, ink: 0x1F2227)
    text("将左侧的 BackQ 拖入右侧的“应用程序”文件夹", top: 81, font: subtitle, ink: 0x515862)

    for x: CGFloat in [156,504] {
        let rect = NSRect(x:x-90, y:CGFloat(height)-303, width:180, height:166)
        let well = NSBezierPath(roundedRect: rect, xRadius: 24, yRadius: 24)
        color(0xFFFFFF).setFill()
        well.fill()
        color(0xE1E5EA).setStroke()
        well.lineWidth = 1
        well.stroke()
    }
    let arrow = NSBezierPath()
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.lineWidth = 5
    arrow.move(to: NSPoint(x: 294, y: 191))
    arrow.line(to: NSPoint(x: 366, y: 191))
    arrow.move(to: NSPoint(x: 349, y: 208))
    arrow.line(to: NSPoint(x: 366, y: 191))
    arrow.line(to: NSPoint(x: 349, y: 174))
    color(0x333A42).setStroke()
    arrow.stroke()
    text("拖动安装", top: 229, font: caption, ink: 0x5A626C)
    text("安装后，从“应用程序”打开 BackQ，按提示授予辅助功能权限。", top: 340, font: caption, ink: 0x515862)

    if preview {
        for (x, name, icon) in [(156, "BackQ", NSImage(contentsOfFile:"BackQ/Assets.xcassets/AppIcon.appiconset/icon_128x128.png")!),
                                (504, "应用程序", NSImage(contentsOfFile:"/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/ApplicationsFolderIcon.icns") ?? NSWorkspace.shared.icon(forFile: "/Applications"))] {
            NSGraphicsContext.saveGraphicsState()
            let r = NSRect(x:x-48, y:height-205-48, width:96, height:96)
            if x == 156 { NSBezierPath(roundedRect:r.insetBy(dx:7,dy:7), xRadius:18, yRadius:18).addClip() }
            icon.draw(in:r)
            NSGraphicsContext.restoreGraphicsState()
            text(name, top: 257, font: caption, ink: 0x202124, center: CGFloat(x))
        }
    }
    NSGraphicsContext.restoreGraphicsState()
    let name = preview ? "preview.png" : "install\(scale)x.tiff"
    let data = preview ? bitmap.representation(using:.png, properties:[:])! : bitmap.tiffRepresentation!
    try data.write(to: out.appendingPathComponent(name))
}
try paint(scale:1)
try paint(scale:2)
if ProcessInfo.processInfo.environment["BACKQ_PREVIEW"] == "1" { try paint(scale:1, preview:true) }
