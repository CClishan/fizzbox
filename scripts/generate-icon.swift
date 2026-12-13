#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate-icon.swift <output-icns-path>\n", stderr)
    exit(1)
}

let outputICNS = URL(fileURLWithPath: CommandLine.arguments[1])
let source = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("assets/icon.svg")
guard let icon = NSImage(contentsOf: source) else {
    fatalError("Unable to load icon at \(source.path)")
}
icon.cacheMode = .never

let fileManager = FileManager.default
let tempDir = fileManager.temporaryDirectory.appendingPathComponent("fizzbox-icon-\(UUID().uuidString)", isDirectory: true)
let iconsetDir = tempDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)
try fileManager.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
defer { try? fileManager.removeItem(at: tempDir) }

func renderIconImage(pixelSize: Int) -> CGImage {
    guard let context = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("Unable to create CGContext for size \(pixelSize)")
    }

    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    icon.draw(in: CGRect(x: 0, y: 0, width: pixelSize, height: pixelSize))
    guard let image = context.makeImage() else {
        fatalError("Unable to render icon at size \(pixelSize)")
    }
    return image
}

for size in [16, 32, 128, 256, 512] {
    for resolution in [1, 2] {
        let suffix = resolution == 2 ? "@2x" : ""
        let name = "icon_\(size)x\(size)\(suffix).png"
        let image = renderIconImage(pixelSize: size * resolution)
        let representation = NSBitmapImageRep(cgImage: image)
        guard let data = representation.representation(using: .png, properties: [:]) else {
            fatalError("Failed to encode \(name)")
        }
        try data.write(to: iconsetDir.appendingPathComponent(name), options: .atomic)
    }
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
