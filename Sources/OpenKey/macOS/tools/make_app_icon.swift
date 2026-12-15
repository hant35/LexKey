// Renders LexKey's app icon into ModernKey/Assets.xcassets/AppIcon.appiconset.
// Usage (from Sources/OpenKey/macOS): swift tools/make_app_icon.swift
//
// Design: macOS icon grid (824pt body on a 1024pt canvas), red gradient body,
// a white keycap carrying "Đ", the letter that is unique to Vietnamese.
// Sizes up to 32px use a simplified mark (bigger keycap, no depth) so it stays legible.

import AppKit

let outDir = "ModernKey/Assets.xcassets/AppIcon.appiconset"

func color(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

func render(pixels: Int) -> Data {
    let small = pixels <= 32
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: 1024, height: 1024)
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    ctx.imageInterpolation = .high

    // body
    let body = NSRect(x: 100, y: 100, width: 824, height: 824)
    let bodyPath = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    shadow.shadowBlurRadius = 24
    shadow.shadowColor = NSColor(white: 0, alpha: small ? 0 : 0.28)
    shadow.set()
    color(0xD7263D).setFill()
    bodyPath.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [color(0xF2545B), color(0xC81D32)])!.draw(in: bodyPath, angle: -90)
    // soft top sheen
    NSGradient(colors: [NSColor(white: 1, alpha: 0.16), NSColor(white: 1, alpha: 0)])!
        .draw(in: NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185), angle: -90)

    // keycap
    let capSize: CGFloat = small ? 600 : 520
    let depth: CGFloat = small ? 0 : 30
    let capRadius: CGFloat = capSize * 0.2
    let cap = NSRect(x: 512 - capSize / 2, y: 512 - capSize / 2 + depth / 2, width: capSize, height: capSize)
    if !small {
        NSGraphicsContext.saveGraphicsState()
        let s = NSShadow()
        s.shadowOffset = NSSize(width: 0, height: -22)
        s.shadowBlurRadius = 36
        s.shadowColor = NSColor(white: 0, alpha: 0.30)
        s.set()
        color(0xC7CBD3).setFill()
        NSBezierPath(roundedRect: cap.offsetBy(dx: 0, dy: -depth), xRadius: capRadius, yRadius: capRadius).fill()
        NSGraphicsContext.restoreGraphicsState()
    }
    let capPath = NSBezierPath(roundedRect: cap, xRadius: capRadius, yRadius: capRadius)
    NSGradient(colors: [color(0xFFFFFF), color(0xECEEF2)])!.draw(in: capPath, angle: -90)

    // letter
    let fontSize: CGFloat = small ? 430 : 340
    let font = NSFont.systemFont(ofSize: fontSize, weight: small ? .black : .heavy)
    let para = NSMutableParagraphStyle()
    para.alignment = .center
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color(0xD02234), .paragraphStyle: para]
    let letter = NSAttributedString(string: "Đ", attributes: attrs)
    let bounds = letter.boundingRect(with: NSSize(width: 2000, height: 2000), options: [.usesLineFragmentOrigin, .usesFontLeading])
    // center on the cap height, not the line box
    let capHeight = font.capHeight
    let baselineY = cap.midY - capHeight / 2
    let origin = NSPoint(x: cap.midX - bounds.width / 2, y: baselineY + font.descender)
    letter.draw(at: origin)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let entries: [(size: Int, scale: Int)] = [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)]
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
var images: [[String: String]] = []
for e in entries {
    let px = e.size * e.scale
    let name = "icon_\(e.size)x\(e.size)\(e.scale == 2 ? "@2x" : "").png"
    try! render(pixels: px).write(to: URL(fileURLWithPath: "\(outDir)/\(name)"))
    images.append(["idiom": "mac", "size": "\(e.size)x\(e.size)", "scale": "\(e.scale)x", "filename": name])
}
let contents: [String: Any] = ["images": images, "info": ["version": 1, "author": "xcode"]]
let json = try! JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
try! json.write(to: URL(fileURLWithPath: "\(outDir)/Contents.json"))
print("wrote \(entries.count) images to \(outDir)")
