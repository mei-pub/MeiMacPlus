#!/usr/bin/env swift
//
// make_icon.swift — renders the MeiMacPlus app icon (1024×1024 PNG).
//
// Design: modern macOS squircle on the standard 824pt grid — deep midnight
// indigo-to-sapphire layered surface, recessed dark-glass dial, properly
// stroked luminous cyan-to-violet hold-progress ring, and sculpted white "M+".
//
// Usage: swift make_icon.swift <output.png>

import AppKit
import CoreGraphics

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    FileHandle.standardError.write("usage: swift make_icon.swift <output.png>\n".data(using: .utf8)!)
    exit(64)
}
let outputURL = URL(fileURLWithPath: arguments[1])

let canvas: CGFloat = 1024.0

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(canvas), pixelsHigh: Int(canvas),
    bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0, bitsPerPixel: 0
) else {
    FileHandle.standardError.write("failed to create bitmap\n".data(using: .utf8)!)
    exit(1)
}
rep.size = NSSize(width: canvas, height: canvas)

NSGraphicsContext.saveGraphicsState()
guard let nsContext = NSGraphicsContext(bitmapImageRep: rep) else {
    FileHandle.standardError.write("failed to create graphics context\n".data(using: .utf8)!)
    exit(1)
}
NSGraphicsContext.current = nsContext
let ctx = nsContext.cgContext
ctx.setAllowsAntialiasing(true)
ctx.setShouldAntialias(true)
ctx.interpolationQuality = .high

let colorSpace = CGColorSpaceCreateDeviceRGB()

// MARK: Geometry (macOS icon grid: 824×824 artwork centered on 1024×1024)

let margin: CGFloat = 100.0
let plateRect = CGRect(x: margin, y: margin, width: canvas - margin * 2, height: canvas - margin * 2)
let plateRadius: CGFloat = 186.0
let platePath = NSBezierPath(roundedRect: plateRect, xRadius: plateRadius, yRadius: plateRadius)
let plateCGPath = CGPath(roundedRect: plateRect, cornerWidth: plateRadius, cornerHeight: plateRadius, transform: nil)

let center = CGPoint(x: canvas / 2, y: canvas / 2)
let dialRadius: CGFloat = 292.0
let ringRadius: CGFloat = 236.0
let ringWidth: CGFloat = 34.0

// MARK: 1. Plate drop shadow

ctx.saveGState()
ctx.setShadow(
    offset: CGSize(width: 0, height: -20),
    blur: 36,
    color: CGColor(colorSpace: colorSpace, components: [0.04, 0.07, 0.18, 0.42])!
)
ctx.addPath(plateCGPath)
ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.08, 0.11, 0.24, 1.0])!)
ctx.fillPath()
ctx.restoreGState()

// MARK: 2. Deep midnight-indigo to sapphire base gradient

ctx.saveGState()
ctx.addPath(plateCGPath)
ctx.clip()

let baseColors = [
    CGColor(colorSpace: colorSpace, components: [0.11, 0.18, 0.42, 1.0])!, // top-left luminous navy
    CGColor(colorSpace: colorSpace, components: [0.08, 0.12, 0.28, 1.0])!, // mid midnight indigo
    CGColor(colorSpace: colorSpace, components: [0.05, 0.07, 0.18, 1.0])!, // bottom-right deep obsidian blue
] as CFArray
let baseGradient = CGGradient(colorsSpace: colorSpace, colors: baseColors, locations: [0.0, 0.52, 1.0])!
ctx.drawLinearGradient(
    baseGradient,
    start: CGPoint(x: plateRect.minX + 80, y: plateRect.maxY),
    end: CGPoint(x: plateRect.maxX - 80, y: plateRect.minY),
    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
)

// Subtle ambient cyan/violet aurora glow behind the dial
let topGlowColors = [
    CGColor(colorSpace: colorSpace, components: [0.22, 0.56, 1.0, 0.34])!,
    CGColor(colorSpace: colorSpace, components: [0.36, 0.32, 0.96, 0.14])!,
    CGColor(colorSpace: colorSpace, components: [0.10, 0.16, 0.40, 0.0])!,
] as CFArray
let topGlow = CGGradient(colorsSpace: colorSpace, colors: topGlowColors, locations: [0.0, 0.48, 1.0])!
ctx.drawRadialGradient(
    topGlow,
    startCenter: CGPoint(x: center.x - 90, y: center.y + 150),
    startRadius: 0,
    endCenter: CGPoint(x: center.x - 40, y: center.y + 100),
    endRadius: 460,
    options: []
)

let bottomGlowColors = [
    CGColor(colorSpace: colorSpace, components: [0.46, 0.28, 0.98, 0.24])!,
    CGColor(colorSpace: colorSpace, components: [0.20, 0.14, 0.50, 0.0])!,
] as CFArray
let bottomGlow = CGGradient(colorsSpace: colorSpace, colors: bottomGlowColors, locations: [0.0, 1.0])!
ctx.drawRadialGradient(
    bottomGlow,
    startCenter: CGPoint(x: center.x + 150, y: center.y - 160),
    startRadius: 0,
    endCenter: CGPoint(x: center.x + 150, y: center.y - 160),
    endRadius: 340,
    options: []
)

// Soft top glass specular sheen
let sheenColors = [
    CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.18])!,
    CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.04])!,
    CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.0])!,
] as CFArray
let sheenGradient = CGGradient(colorsSpace: colorSpace, colors: sheenColors, locations: [0.0, 0.45, 1.0])!
ctx.drawLinearGradient(
    sheenGradient,
    start: CGPoint(x: center.x, y: plateRect.maxY),
    end: CGPoint(x: center.x, y: plateRect.midY - 20),
    options: []
)

ctx.restoreGState()

// MARK: 3. Crisp inner specular rim on squircle

ctx.saveGState()
ctx.addPath(plateCGPath)
ctx.clip()
let innerRimRect = plateRect.insetBy(dx: 2.0, dy: 2.0)
let innerRimPath = CGPath(roundedRect: innerRimRect, cornerWidth: plateRadius - 2, cornerHeight: plateRadius - 2, transform: nil)
let rimStroke = innerRimPath.copy(strokingWithWidth: 4.0, lineCap: .round, lineJoin: .round, miterLimit: 4)
ctx.addPath(rimStroke)
ctx.clip()
let rimColors = [
    CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.42])!,
    CGColor(colorSpace: colorSpace, components: [0.65, 0.80, 1.0, 0.14])!,
    CGColor(colorSpace: colorSpace, components: [0.40, 0.52, 0.90, 0.22])!,
] as CFArray
let rimGrad = CGGradient(colorsSpace: colorSpace, colors: rimColors, locations: [0.0, 0.55, 1.0])!
ctx.drawLinearGradient(
    rimGrad,
    start: CGPoint(x: center.x, y: plateRect.maxY),
    end: CGPoint(x: center.x, y: plateRect.minY),
    options: []
)
ctx.restoreGState()

// MARK: 4. Recessed glass dial behind the progress ring

let dialRect = CGRect(x: center.x - dialRadius, y: center.y - dialRadius, width: dialRadius * 2, height: dialRadius * 2)
let dialPath = CGPath(ellipseIn: dialRect, transform: nil)

ctx.saveGState()
ctx.addPath(dialPath)
ctx.clip()
let dialColors = [
    CGColor(colorSpace: colorSpace, components: [0.06, 0.09, 0.21, 0.72])!,
    CGColor(colorSpace: colorSpace, components: [0.10, 0.15, 0.32, 0.52])!,
] as CFArray
let dialGrad = CGGradient(colorsSpace: colorSpace, colors: dialColors, locations: [0.0, 1.0])!
ctx.drawLinearGradient(
    dialGrad,
    start: CGPoint(x: center.x, y: dialRect.maxY),
    end: CGPoint(x: center.x, y: dialRect.minY),
    options: []
)
ctx.restoreGState()

// Subtle hairline ring around the dial
ctx.saveGState()
ctx.addPath(dialPath)
ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.10])!)
ctx.setLineWidth(2.5)
ctx.strokePath()
ctx.restoreGState()

// MARK: 5. Progress ring track (full 360° recessed groove)

let trackRect = CGRect(x: center.x - ringRadius, y: center.y - ringRadius, width: ringRadius * 2, height: ringRadius * 2)
ctx.saveGState()
ctx.addEllipse(in: trackRect)
ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.11])!)
ctx.setLineWidth(ringWidth)
ctx.strokePath()
ctx.restoreGState()

// MARK: 6. Luminous 270° open progress arc (matches menu bar mark)

let arcPath = CGMutablePath()
// CoreGraphics angles in radians: 0 is 3 o'clock, pi/2 is 12 o'clock.
// Leave the top-right quadrant (approx 8°..92°) open for the glowing "+".
let startAngle: CGFloat = 8.0 * .pi / 180.0
let endAngle: CGFloat = 92.0 * .pi / 180.0
arcPath.addArc(center: center, radius: ringRadius, startAngle: startAngle, endAngle: endAngle, clockwise: true)

let strokedArc = arcPath.copy(strokingWithWidth: ringWidth, lineCap: .round, lineJoin: .round, miterLimit: 4)

// Outer soft neon glow
ctx.saveGState()
ctx.setShadow(
    offset: .zero,
    blur: 32,
    color: CGColor(colorSpace: colorSpace, components: [0.24, 0.72, 1.0, 0.72])!
)
ctx.addPath(strokedArc)
ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.28, 0.68, 1.0, 1.0])!)
ctx.fillPath()
ctx.restoreGState()

// Multi-stop electric cyan → azure → indigo-violet gradient clipped strictly to the stroked ring
ctx.saveGState()
ctx.addPath(strokedArc)
ctx.clip()
let ringColors = [
    CGColor(colorSpace: colorSpace, components: [0.40, 0.92, 1.00, 1.0])!, // bright cyan highlight
    CGColor(colorSpace: colorSpace, components: [0.24, 0.62, 1.00, 1.0])!, // Apple electric blue
    CGColor(colorSpace: colorSpace, components: [0.54, 0.42, 1.00, 1.0])!, // luminous violet tail
] as CFArray
let ringGrad = CGGradient(colorsSpace: colorSpace, colors: ringColors, locations: [0.0, 0.52, 1.0])!
ctx.drawLinearGradient(
    ringGrad,
    start: CGPoint(x: center.x - ringRadius, y: center.y + ringRadius),
    end: CGPoint(x: center.x + ringRadius, y: center.y - ringRadius),
    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
)
ctx.restoreGState()

// MARK: 7. Glowing "+" tucked into the top-right open notch

let plusCenter = CGPoint(x: center.x + 170.0, y: center.y + 170.0)
let plusArm: CGFloat = 66.0
let plusPath = CGMutablePath()
plusPath.move(to: CGPoint(x: plusCenter.x - plusArm, y: plusCenter.y))
plusPath.addLine(to: CGPoint(x: plusCenter.x + plusArm, y: plusCenter.y))
plusPath.move(to: CGPoint(x: plusCenter.x, y: plusCenter.y - plusArm))
plusPath.addLine(to: CGPoint(x: plusCenter.x, y: plusCenter.y + plusArm))
let strokedPlus = plusPath.copy(strokingWithWidth: 34.0, lineCap: .round, lineJoin: .round, miterLimit: 4)

ctx.saveGState()
ctx.setShadow(
    offset: .zero,
    blur: 26,
    color: CGColor(colorSpace: colorSpace, components: [0.35, 0.88, 1.0, 0.78])!
)
ctx.addPath(strokedPlus)
ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [0.48, 0.92, 1.0, 1.0])!)
ctx.fillPath()
ctx.restoreGState()

// MARK: 8. Sculpted white geometric "M" centered inside the ring

let mW: CGFloat = 196.0
let mH: CGFloat = 188.0
let mLeft = center.x - mW / 2.0 - 4.0
let mRight = center.x + mW / 2.0 - 4.0
let mBottom = center.y - mH / 2.0 - 6.0
let mTop = center.y + mH / 2.0 - 6.0
let mMidX = (mLeft + mRight) / 2.0
let mMidY = mBottom + mH * 0.36

let mPath = CGMutablePath()
mPath.move(to: CGPoint(x: mLeft, y: mBottom))
mPath.addLine(to: CGPoint(x: mLeft, y: mTop))
mPath.addLine(to: CGPoint(x: mMidX, y: mMidY))
mPath.addLine(to: CGPoint(x: mRight, y: mTop))
mPath.addLine(to: CGPoint(x: mRight, y: mBottom))
let strokedM = mPath.copy(strokingWithWidth: 38.0, lineCap: .round, lineJoin: .round, miterLimit: 4)

ctx.saveGState()
ctx.setShadow(
    offset: CGSize(width: 0, height: -10),
    blur: 22,
    color: CGColor(colorSpace: colorSpace, components: [0.02, 0.05, 0.16, 0.60])!
)
ctx.addPath(strokedM)
ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 1.0])!)
ctx.fillPath()
ctx.restoreGState()

// MARK: 8. Export

NSGraphicsContext.restoreGraphicsState()
NSGraphicsContext.current = nil

guard let png = rep.representation(using: .png, properties: [:]) else {
    FileHandle.standardError.write("failed to encode png\n".data(using: .utf8)!)
    exit(1)
}
do {
    try png.write(to: outputURL)
    print("wrote \(outputURL.path)")
} catch {
    FileHandle.standardError.write("failed to write \(outputURL.path): \(error)\n".data(using: .utf8)!)
    exit(1)
}
