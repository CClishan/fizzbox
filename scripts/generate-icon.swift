#!/usr/bin/env swift
import AppKit
import CoreGraphics
import CoreText
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate-icon.swift <output-icns-path>\n", stderr)
    exit(1)
}

let outputICNS = URL(fileURLWithPath: CommandLine.arguments[1])
let fileManager = FileManager.default
let tempDir = fileManager.temporaryDirectory.appendingPathComponent("fizzbox-icon-\(UUID().uuidString)", isDirectory: true)
let iconsetDir = tempDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)

try fileManager.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
defer { try? fileManager.removeItem(at: tempDir) }

func rgba(_ hex: UInt32, alpha: CGFloat = 1.0) -> CGColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
    let b = CGFloat(hex & 0xFF) / 255.0
    return CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [r, g, b, alpha])!
}

func renderIconImage(pixelSize: Int) -> CGImage {
    let s = CGFloat(pixelSize) / 1024.0
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("Unable to create CGContext for size \(pixelSize)")
    }

    ctx.scaleBy(x: s, y: s)
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // macOS icon safe squircle chassis (824x824 centered in 1024x1024)
    let chassisRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let outerRadius: CGFloat = 186
    let chassisPath = CGPath(roundedRect: chassisRect, cornerWidth: outerRadius, cornerHeight: outerRadius, transform: nil)

    // Drop shadow beneath chassis
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -20), blur: 36, color: CGColor(gray: 0, alpha: 0.45))
    ctx.addPath(chassisPath)
    ctx.setFillColor(rgba(0x141518))
    ctx.fillPath()
    ctx.restoreGState()

    // Matte obsidian gradient fill
    ctx.saveGState()
    ctx.addPath(chassisPath)
    ctx.clip()
    let chassisGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [rgba(0x282930), rgba(0x141518)] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawLinearGradient(
        chassisGrad,
        start: CGPoint(x: chassisRect.minX, y: chassisRect.maxY),
        end: CGPoint(x: chassisRect.maxX, y: chassisRect.minY),
        options: []
    )
    ctx.restoreGState()

    // Subtle specular top bevel stroke
    ctx.saveGState()
    ctx.addPath(chassisPath)
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.16])!)
    ctx.setLineWidth(6)
    ctx.strokePath()
    ctx.restoreGState()

    // Recessed OLED screen
    let screenRect = CGRect(x: 158, y: 158, width: 708, height: 708)
    let screenRadius: CGFloat = 132
    let screenPath = CGPath(roundedRect: screenRect, cornerWidth: screenRadius, cornerHeight: screenRadius, transform: nil)

    ctx.saveGState()
    ctx.addPath(screenPath)
    ctx.clip()

    ctx.setFillColor(rgba(0x060608))
    ctx.fill(screenRect)

    // Lavender OLED phosphor bloom behind right asterisk
    let glowCenter = CGPoint(x: 684, y: 496)
    let bloomGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            rgba(0x8884FF, alpha: 0.34),
            rgba(0x9D9BFF, alpha: 0.14),
            rgba(0x9D9BFF, alpha: 0.0)
        ] as CFArray,
        locations: [0.0, 0.42, 1.0]
    )!
    ctx.drawRadialGradient(
        bloomGrad,
        startCenter: glowCenter,
        startRadius: 12,
        endCenter: glowCenter,
        endRadius: 340,
        options: []
    )

    // Signature 8-petal lavender asterisk on right side (larger/cleaner at small icon sizes too)
    let center = CGPoint(x: pixelSize <= 64 ? 512 : 684, y: pixelSize <= 64 ? 512 : 496)
    let petalRadius: CGFloat = pixelSize <= 64 ? 220 : 128
    let innerRadius: CGFloat = petalRadius * 0.22
    let petalStroke: CGFloat = petalRadius * 0.37

    let flowerPath = CGMutablePath()
    for idx in 0..<8 {
        let angle = CGFloat(idx) * (.pi / 4.0) + 0.38
        let p0 = CGPoint(x: center.x + cos(angle) * innerRadius, y: center.y + sin(angle) * innerRadius)
        let p1 = CGPoint(x: center.x + cos(angle) * petalRadius, y: center.y + sin(angle) * petalRadius)
        flowerPath.move(to: p0)
        flowerPath.addLine(to: p1)
    }

    // Glow under-stroke
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 28, color: rgba(0x8884FF, alpha: 0.85))
    ctx.addPath(flowerPath)
    ctx.setStrokeColor(rgba(0x9D9BFF))
    ctx.setLineWidth(petalStroke)
    ctx.setLineCap(.round)
    ctx.strokePath()
    ctx.restoreGState()

    // Solid hub dot
    let hubR = petalStroke * 0.56
    ctx.setFillColor(rgba(0x9D9BFF))
    ctx.fillEllipse(in: CGRect(x: center.x - hubR, y: center.y - hubR, width: hubR * 2, height: hubR * 2))

    // Large "on" / "it." typography for >= 128px icons (small dock/menu sizes stay focused on glowing flower)
    if pixelSize >= 128 {
        let font = CTFontCreateWithName("SFProRounded-Heavy" as CFString, 188, nil)

        func drawLine(_ text: String, color: CGColor, origin: CGPoint) {
            let attr = CFAttributedStringCreate(
                kCFAllocatorDefault,
                text as CFString,
                [
                    kCTFontAttributeName: font,
                    kCTForegroundColorAttributeName: color
                ] as CFDictionary
            )!
            let line = CTLineCreateWithAttributedString(attr)
            ctx.textPosition = origin
            CTLineDraw(line, ctx)
        }

        // Bottom-left CG coordinates: top line "on" sits above bottom line "it."
        drawLine("on", color: rgba(0xF3EEE2), origin: CGPoint(x: 214, y: 528))
        drawLine("it.", color: rgba(0x9D9BFF), origin: CGPoint(x: 214, y: 368))
    }

    ctx.restoreGState()

    // Recessed screen inner bezel rim
    ctx.saveGState()
    ctx.addPath(screenPath)
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [0, 0, 0, 0.9])!)
    ctx.setLineWidth(5)
    ctx.strokePath()
    ctx.restoreGState()

    return ctx.makeImage()!
}

let iconSpecs: [(name: String, pixels: Int)] = [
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

for spec in iconSpecs {
    let image = renderIconImage(pixelSize: spec.pixels)
    let rep = NSBitmapImageRep(cgImage: image)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG for \(spec.name)")
    }
    try data.write(to: iconsetDir.appendingPathComponent(spec.name), options: .atomic)
}

try fileManager.createDirectory(at: outputICNS.deletingLastPathComponent(), withIntermediateDirectories: true)
let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetDir.path, "-o", outputICNS.path]
try process.run()
process.waitUntilExit()

if process.terminationStatus != 0 {
    fputs("iconutil exited with status \(process.terminationStatus)\n", stderr)
    exit(process.terminationStatus)
}
print("Generated AppIcon: \(outputICNS.path)")
