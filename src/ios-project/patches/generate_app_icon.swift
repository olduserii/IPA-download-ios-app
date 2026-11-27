#!/usr/bin/env swift
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let width = CGFloat(size)
let height = CGFloat(size)

let fm = FileManager.default
let assetDir = URL(fileURLWithPath: "Assets.xcassets", isDirectory: true)
let iconSetDir = assetDir.appendingPathComponent("AppIcon.appiconset", isDirectory: true)

try fm.createDirectory(at: iconSetDir, withIntermediateDirectories: true)

let rootContents = """
{
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
"""
try rootContents.write(to: assetDir.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)

let iconContents = """
{
  "images" : [
    {
      "filename" : "AppIcon.png",
      "idiom" : "universal",
      "platform" : "ios",
      "size" : "1024x1024"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
"""
try iconContents.write(to: iconSetDir.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)

let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: size * 4,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fputs("[ERROR] Failed to create CGContext\n", stderr)
    exit(1)
}

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(colorSpace: colorSpace, components: [r, g, b, a])!
}

// 1. Deep sapphire / midnight background gradient
let bgGrad = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        color(0.05, 0.14, 0.36),
        color(0.09, 0.32, 0.72),
        color(0.18, 0.16, 0.56)
    ] as CFArray,
    locations: [0.0, 0.55, 1.0]
)!
ctx.drawLinearGradient(bgGrad, start: CGPoint(x: 0, y: height), end: CGPoint(x: width, y: 0), options: [])

// 2. Ambient luminous Liquid Glass orbs
let cyanGlow = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(0.20, 0.88, 1.0, 0.85), color(0.15, 0.65, 1.0, 0.0)] as CFArray,
    locations: [0.0, 1.0]
)!
ctx.drawRadialGradient(
    cyanGlow,
    startCenter: CGPoint(x: 240, y: 790),
    startRadius: 20,
    endCenter: CGPoint(x: 240, y: 790),
    endRadius: 480,
    options: []
)

let violetGlow = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(0.64, 0.35, 1.0, 0.75), color(0.45, 0.22, 0.95, 0.0)] as CFArray,
    locations: [0.0, 1.0]
)!
ctx.drawRadialGradient(
    violetGlow,
    startCenter: CGPoint(x: 820, y: 240),
    startRadius: 20,
    endCenter: CGPoint(x: 820, y: 240),
    endRadius: 500,
    options: []
)

// 3. Central Liquid Glass rounded plate
let plateRect = CGRect(x: 162, y: 162, width: 700, height: 700)
let platePath = CGPath(roundedRect: plateRect, cornerWidth: 168, cornerHeight: 168, transform: nil)

ctx.saveGState()
ctx.addPath(platePath)
ctx.clip()

let plateFill = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        color(1.0, 1.0, 1.0, 0.34),
        color(0.82, 0.94, 1.0, 0.16),
        color(0.65, 0.84, 1.0, 0.10)
    ] as CFArray,
    locations: [0.0, 0.48, 1.0]
)!
ctx.drawLinearGradient(
    plateFill,
    start: CGPoint(x: plateRect.minX, y: plateRect.maxY),
    end: CGPoint(x: plateRect.maxX, y: plateRect.minY),
    options: []
)

// Glossy top crescent sheen
let sheenRect = CGRect(x: 120, y: 540, width: 784, height: 390)
ctx.setFillColor(color(1.0, 1.0, 1.0, 0.16))
ctx.fillEllipse(in: sheenRect)
ctx.restoreGState()

// Specular rim border on glass plate
ctx.saveGState()
ctx.addPath(platePath)
ctx.setStrokeColor(color(1.0, 1.0, 1.0, 0.62))
ctx.setLineWidth(10)
ctx.strokePath()
ctx.restoreGState()

// 4. Crisp white Archive/IPA tray + download arrow glyph
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 24, color: color(0.02, 0.08, 0.25, 0.38))
ctx.setStrokeColor(color(1.0, 1.0, 1.0, 0.96))
ctx.setFillColor(color(1.0, 1.0, 1.0, 0.96))
ctx.setLineCap(.round)
ctx.setLineJoin(.round)

// Tray (bottom U-shape)
ctx.setLineWidth(48)
ctx.beginPath()
ctx.move(to: CGPoint(x: 318, y: 428))
ctx.addLine(to: CGPoint(x: 318, y: 332))
ctx.addArc(tangent1End: CGPoint(x: 318, y: 296), tangent2End: CGPoint(x: 360, y: 296), radius: 36)
ctx.addLine(to: CGPoint(x: 664, y: 296))
ctx.addArc(tangent1End: CGPoint(x: 706, y: 296), tangent2End: CGPoint(x: 706, y: 332), radius: 36)
ctx.addLine(to: CGPoint(x: 706, y: 428))
ctx.strokePath()

// Arrow shaft
ctx.setLineWidth(54)
ctx.beginPath()
ctx.move(to: CGPoint(x: 512, y: 734))
ctx.addLine(to: CGPoint(x: 512, y: 446))
ctx.strokePath()

// Arrow head
ctx.setLineWidth(54)
ctx.beginPath()
ctx.move(to: CGPoint(x: 378, y: 556))
ctx.addLine(to: CGPoint(x: 512, y: 422))
ctx.addLine(to: CGPoint(x: 646, y: 556))
ctx.strokePath()
ctx.restoreGState()

guard let image = ctx.makeImage() else {
    fputs("[ERROR] Failed to create CGImage\n", stderr)
    exit(1)
}

let outputURL = iconSetDir.appendingPathComponent("AppIcon.png")
guard let destination = CGImageDestinationCreateWithURL(
    outputURL as CFURL,
    UTType.png.identifier as CFString,
    1,
    nil
) else {
    fputs("[ERROR] Failed to create PNG destination\n", stderr)
    exit(1)
}

CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else {
    fputs("[ERROR] Failed to write AppIcon.png\n", stderr)
    exit(1)
}

print("[OK] Generated Liquid Glass 1024x1024 AppIcon at \(outputURL.path)")
