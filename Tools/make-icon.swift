import AppKit
import CoreGraphics
import Foundation

func renderIcon(size: Int) -> Data {
    let s = CGFloat(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: size * 4,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.interpolationQuality = .high
    ctx.setShouldAntialias(true)
    ctx.setAllowsAntialiasing(true)

    let inset = s * 0.085
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let corner = rect.width * 0.225
    let squircle = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    // Soft outer drop shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.018), blur: s * 0.045, color: CGColor(red: 0, green: 0.05, blue: 0.16, alpha: 0.34))
    ctx.addPath(squircle)
    ctx.setFillColor(CGColor(red: 0.08, green: 0.14, blue: 0.32, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle and paint vibrant macOS-native deep sky -> indigo Liquid Glass gradient
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    let bgGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            CGColor(red: 0.07, green: 0.45, blue: 0.96, alpha: 1.0),
            CGColor(red: 0.21, green: 0.25, blue: 0.85, alpha: 1.0),
            CGColor(red: 0.12, green: 0.11, blue: 0.42, alpha: 1.0),
        ] as CFArray,
        locations: [0.0, 0.52, 1.0]
    )!
    ctx.drawLinearGradient(bgGrad, start: CGPoint(x: rect.minX, y: rect.maxY), end: CGPoint(x: rect.maxX, y: rect.minY), options: [])

    // Top-left luminous Liquid Glass specular aura
    let auraGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            CGColor(red: 0.58, green: 0.89, blue: 1.0, alpha: 0.48),
            CGColor(red: 0.58, green: 0.89, blue: 1.0, alpha: 0.0),
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawRadialGradient(
        auraGrad,
        startCenter: CGPoint(x: rect.minX + rect.width * 0.28, y: rect.maxY - rect.height * 0.22),
        startRadius: 0,
        endCenter: CGPoint(x: rect.minX + rect.width * 0.28, y: rect.maxY - rect.height * 0.22),
        endRadius: rect.width * 0.65,
        options: []
    )

    // Translucent glass globe ring
    let cx = s * 0.48
    let cy = s * 0.48
    let r = rect.width * 0.30
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.88))
    ctx.setLineWidth(max(1.2, s * 0.026))
    ctx.strokeEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))

    // Meridian ellipse + equator + latitude lines
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.62))
    ctx.setLineWidth(max(1.0, s * 0.018))
    ctx.strokeEllipse(in: CGRect(x: cx - r * 0.48, y: cy - r, width: r * 0.96, height: r * 2))

    ctx.move(to: CGPoint(x: cx - r, y: cy))
    ctx.addLine(to: CGPoint(x: cx + r, y: cy))
    ctx.strokePath()

    ctx.move(to: CGPoint(x: cx - r * 0.84, y: cy + r * 0.48))
    ctx.addQuadCurve(to: CGPoint(x: cx + r * 0.84, y: cy + r * 0.48), control: CGPoint(x: cx, y: cy + r * 0.28))
    ctx.strokePath()

    ctx.move(to: CGPoint(x: cx - r * 0.84, y: cy - r * 0.48))
    ctx.addQuadCurve(to: CGPoint(x: cx + r * 0.84, y: cy - r * 0.48), control: CGPoint(x: cx, y: cy - r * 0.28))
    ctx.strokePath()

    // Crisp 4-point Apple-AI sparkle star in upper-right
    func drawSparkle(center: CGPoint, radius: CGFloat, color: CGColor) {
        let p = CGMutablePath()
        let inner = radius * 0.26
        p.move(to: CGPoint(x: center.x, y: center.y + radius))
        p.addQuadCurve(to: CGPoint(x: center.x + radius, y: center.y), control: CGPoint(x: center.x + inner, y: center.y + inner))
        p.addQuadCurve(to: CGPoint(x: center.x, y: center.y - radius), control: CGPoint(x: center.x + inner, y: center.y - inner))
        p.addQuadCurve(to: CGPoint(x: center.x - radius, y: center.y), control: CGPoint(x: center.x - inner, y: center.y - inner))
        p.addQuadCurve(to: CGPoint(x: center.x, y: center.y + radius), control: CGPoint(x: center.x - inner, y: center.y + inner))
        p.closeSubpath()
        ctx.addPath(p)
        ctx.setFillColor(color)
        ctx.fillPath()
    }

    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: s * 0.04, color: CGColor(red: 0.72, green: 0.94, blue: 1.0, alpha: 0.85))
    drawSparkle(center: CGPoint(x: rect.maxX - rect.width * 0.24, y: rect.maxY - rect.height * 0.24), radius: rect.width * 0.16, color: CGColor(red: 1.0, green: 0.99, blue: 0.92, alpha: 1.0))
    drawSparkle(center: CGPoint(x: rect.maxX - rect.width * 0.14, y: rect.maxY - rect.height * 0.42), radius: rect.width * 0.065, color: CGColor(red: 0.78, green: 0.95, blue: 1.0, alpha: 0.92))
    ctx.restoreGState()

    // Subtle glass rim highlight
    ctx.addPath(squircle)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.26))
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.strokePath()
    ctx.restoreGState()

    let image = ctx.makeImage()!
    let rep = NSBitmapImageRep(cgImage: image)
    return rep.representation(using: .png, properties: [:])!
}

let outPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.icns"
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("MacOverseas-\(UUID().uuidString).iconset", isDirectory: true)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconset) }

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]
for (name, px) in specs {
    try renderIcon(size: px).write(to: iconset.appendingPathComponent(name))
}

let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconset.path, "-o", outPath]
try proc.run()
proc.waitUntilExit()
guard proc.terminationStatus == 0 else { exit(1) }
print("Generated icon:", outPath)
