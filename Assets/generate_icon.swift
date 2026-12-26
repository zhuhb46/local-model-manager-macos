import AppKit
import CoreGraphics
import Foundation

func drawModelManagerIcon(size: CGFloat) -> CGImage {
    let width = Int(size)
    let height = Int(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: colorSpace,
        bitmapInfo: bitmapInfo
    ) else {
        fatalError("Failed to create CGContext")
    }

    let s = size / 1024.0
    ctx.scaleBy(x: s, y: s)
    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    func cgColor(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
        CGColor(colorSpace: colorSpace, components: [r / 255.0, g / 255.0, b / 255.0, a])!
    }

    // 1. Apple macOS HIG Squircle Body
    let iconRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let squirclePath = CGPath(roundedRect: iconRect, cornerWidth: 186, cornerHeight: 186, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 34, color: cgColor(4, 18, 22, 0.45))
    ctx.addPath(squirclePath)
    ctx.setFillColor(cgColor(12, 34, 42))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(squirclePath)
    ctx.clip()

    // Deep obsidian-teal to vibrant emerald-cyan gradient
    let bgGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            cgColor(9, 24, 34),      // Deep midnight slate-teal
            cgColor(15, 76, 92),     // Rich ocean teal
            cgColor(24, 152, 138)    // Luminous emerald-jade
        ] as CFArray,
        locations: [0.0, 0.54, 1.0]
    )!
    ctx.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: 110, y: 100),
        end: CGPoint(x: 910, y: 924),
        options: []
    )

    // Center radial emerald aura
    let auraGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            cgColor(94, 242, 206, 0.34),
            cgColor(28, 178, 162, 0.12),
            cgColor(10, 30, 40, 0.0)
        ] as CFArray,
        locations: [0.0, 0.48, 1.0]
    )!
    ctx.drawRadialGradient(
        auraGrad,
        startCenter: CGPoint(x: 512, y: 520),
        startRadius: 20,
        endCenter: CGPoint(x: 512, y: 512),
        endRadius: 420,
        options: []
    )

    // Subtle top glass sheen
    let sheenGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [cgColor(255, 255, 255, 0.20), cgColor(255, 255, 255, 0.0)] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawLinearGradient(
        sheenGrad,
        start: CGPoint(x: 512, y: 924),
        end: CGPoint(x: 512, y: 660),
        options: []
    )

    // 2. Precision Silicon Chip Pins on all 4 sides
    let pinColor = cgColor(210, 245, 238, 0.88)
    let pinCount = 4
    let pinSpacing: CGFloat = 78
    let startOffset = -CGFloat(pinCount - 1) * pinSpacing / 2.0
    let pinThickness: CGFloat = 24
    let pinLength: CGFloat = 68

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 12, color: cgColor(4, 16, 20, 0.35))
    ctx.setFillColor(pinColor)
    for i in 0..<pinCount {
        let offset = startOffset + CGFloat(i) * pinSpacing
        // Top & Bottom pins
        let topPin = CGRect(x: 512 + offset - pinThickness / 2, y: 512 + 210, width: pinThickness, height: pinLength)
        let botPin = CGRect(x: 512 + offset - pinThickness / 2, y: 512 - 210 - pinLength, width: pinThickness, height: pinLength)
        // Left & Right pins
        let leftPin = CGRect(x: 512 - 210 - pinLength, y: 512 + offset - pinThickness / 2, width: pinLength, height: pinThickness)
        let rightPin = CGRect(x: 512 + 210, y: 512 + offset - pinThickness / 2, width: pinLength, height: pinThickness)
        for r in [topPin, botPin, leftPin, rightPin] {
            ctx.addPath(CGPath(roundedRect: r, cornerWidth: 10, cornerHeight: 10, transform: nil))
        }
    }
    ctx.fillPath()
    ctx.restoreGState()

    // 3. Outer Brushed Titanium-Glass Chip Housing
    let chipRect = CGRect(x: 512 - 224, y: 512 - 224, width: 448, height: 448)
    let chipPath = CGPath(roundedRect: chipRect, cornerWidth: 82, cornerHeight: 82, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -20), blur: 40, color: cgColor(4, 14, 20, 0.55))
    ctx.addPath(chipPath)
    ctx.setFillColor(cgColor(24, 34, 44))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(chipPath)
    ctx.clip()
    let housingGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            cgColor(16, 24, 34),
            cgColor(34, 48, 60),
            cgColor(56, 76, 90)
        ] as CFArray,
        locations: [0.0, 0.55, 1.0]
    )!
    ctx.drawLinearGradient(
        housingGrad,
        start: CGPoint(x: chipRect.minX, y: chipRect.minY),
        end: CGPoint(x: chipRect.maxX, y: chipRect.maxY),
        options: []
    )
    ctx.restoreGState()

    // Crisp specular edge stroke on chip housing
    ctx.addPath(chipPath)
    ctx.setStrokeColor(cgColor(220, 255, 248, 0.42))
    ctx.setLineWidth(5)
    ctx.strokePath()

    // 4. Inner Recessed Neural Core Die
    let dieRect = chipRect.insetBy(dx: 46, dy: 46)
    let diePath = CGPath(roundedRect: dieRect, cornerWidth: 50, cornerHeight: 50, transform: nil)

    ctx.saveGState()
    ctx.addPath(diePath)
    ctx.clip()
    let dieGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            cgColor(8, 22, 30),
            cgColor(14, 48, 56),
            cgColor(20, 86, 88)
        ] as CFArray,
        locations: [0.0, 0.55, 1.0]
    )!
    ctx.drawLinearGradient(
        dieGrad,
        start: CGPoint(x: dieRect.minX, y: dieRect.minY),
        end: CGPoint(x: dieRect.maxX, y: dieRect.maxY),
        options: []
    )

    // Luminous neural mesh (hexagonal node constellation + center core)
    let center = CGPoint(x: 512, y: 512)
    let ringR: CGFloat = 104
    var ringNodes: [CGPoint] = []
    for i in 0..<6 {
        let angle = CGFloat(i) * (.pi / 3.0) + (.pi / 6.0)
        ringNodes.append(CGPoint(x: center.x + cos(angle) * ringR, y: center.y + sin(angle) * ringR))
    }

    // Glowing connecting edges
    ctx.saveGState()
    ctx.setStrokeColor(cgColor(110, 250, 220, 0.65))
    ctx.setLineWidth(8)
    ctx.setLineCap(.round)
    for i in 0..<6 {
        let a = ringNodes[i]
        let b = ringNodes[(i + 1) % 6]
        ctx.move(to: a)
        ctx.addLine(to: b)
        ctx.move(to: center)
        ctx.addLine(to: a)
    }
    ctx.strokePath()
    ctx.restoreGState()

    // Outer constellation nodes
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 16, color: cgColor(72, 245, 200, 0.75))
    for pt in ringNodes {
        ctx.setFillColor(cgColor(225, 255, 248, 0.96))
        ctx.fillEllipse(in: CGRect(x: pt.x - 18, y: pt.y - 18, width: 36, height: 36))
    }
    ctx.restoreGState()

    // Center radiant AI core orb
    let coreGlow = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            cgColor(180, 255, 235, 0.95),
            cgColor(46, 224, 180, 0.55),
            cgColor(20, 160, 140, 0.0)
        ] as CFArray,
        locations: [0.0, 0.45, 1.0]
    )!
    ctx.drawRadialGradient(coreGlow, startCenter: center, startRadius: 6, endCenter: center, endRadius: 88, options: [])

    ctx.setFillColor(cgColor(255, 255, 255, 0.98))
    ctx.fillEllipse(in: CGRect(x: center.x - 30, y: center.y - 30, width: 60, height: 60))
    ctx.restoreGState()

    // Subtle recessed rim around neural die
    ctx.addPath(diePath)
    ctx.setStrokeColor(cgColor(120, 250, 225, 0.35))
    ctx.setLineWidth(3.5)
    ctx.strokePath()

    // 5. Crisp Live-Status Green Beacon Dot at Top-Right of Chip
    let dotCenter = CGPoint(x: 754, y: 754)
    let dotR: CGFloat = 46
    let dotRect = CGRect(x: dotCenter.x - dotR, y: dotCenter.y - dotR, width: dotR * 2, height: dotR * 2)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 20, color: cgColor(16, 200, 120, 0.65))
    ctx.setFillColor(cgColor(48, 228, 138))
    ctx.fillEllipse(in: dotRect)
    ctx.restoreGState()
    ctx.addEllipse(in: dotRect.insetBy(dx: 2.5, dy: 2.5))
    ctx.setStrokeColor(cgColor(255, 255, 255, 0.85))
    ctx.setLineWidth(6)
    ctx.strokePath()

    // Outer squircle hairline rim
    ctx.addPath(squirclePath)
    ctx.setStrokeColor(cgColor(255, 255, 255, 0.24))
    ctx.setLineWidth(4)
    ctx.strokePath()

    ctx.restoreGState()
    return ctx.makeImage()!
}

func savePNG(_ image: CGImage, to url: URL) throws {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
        throw NSError(domain: "IconGen", code: 1)
    }
    CGImageDestinationAddImage(dest, image, nil)
    if !CGImageDestinationFinalize(dest) {
        throw NSError(domain: "IconGen", code: 2)
    }
}

let scriptURL = URL(fileURLWithPath: #filePath)
let root = scriptURL.deletingLastPathComponent().deletingLastPathComponent()
let appIconSet = root.appendingPathComponent("LocalModelManager/Assets.xcassets/AppIcon.appiconset", isDirectory: true)
try FileManager.default.createDirectory(at: appIconSet, withIntermediateDirectories: true)

let specs: [(String, CGFloat)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, px) in specs {
    try savePNG(drawModelManagerIcon(size: px), to: appIconSet.appendingPathComponent(name))
}

let previewURL = root.appendingPathComponent("Assets/AppIcon_preview.png")
try savePNG(drawModelManagerIcon(size: 1024), to: previewURL)
print("Generated iconset and preview at \(previewURL.path)")
