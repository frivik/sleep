// Draws the app icon: Blovik's sleepy cousin, a one-eyed blob dozing in a nightcap under the moon.
// Run: swift AppStore/Logo/make_icon.swift <output.png> [size]
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
let output = args.count > 1 ? args[1] : "AppIcon.png"
let size = args.count > 2 ? Int(args[2]) ?? 1024 : 1024
let s = CGFloat(size) / 1024

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
// Work in a 1024 canvas with y pointing down.
ctx.translateBy(x: 0, y: CGFloat(size))
ctx.scaleBy(x: s, y: -s)

func linear(_ colors: [CGColor], from: CGPoint, to: CGPoint) {
    let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)!
    ctx.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}
func radial(_ color: CGColor, _ clear: CGColor, at c: CGPoint, radius: CGFloat) {
    let g = CGGradient(colorsSpace: space, colors: [color, clear] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: radius, options: [])
}
func circle(_ c: CGPoint, _ r: CGFloat, _ color: CGColor) {
    ctx.setFillColor(color); ctx.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
}
func star(_ c: CGPoint, _ r: CGFloat, _ color: CGColor) {
    // Four-point sparkle.
    let p = CGMutablePath()
    p.move(to: CGPoint(x: c.x, y: c.y - r))
    p.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: c)
    p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: c)
    p.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: c)
    p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: c)
    ctx.addPath(p); ctx.setFillColor(color); ctx.fillPath()
}

let ink = rgb(0x1E1A4A)

// Background: night sky, indigo to deep navy.
linear([rgb(0x4B3FA8), rgb(0x1B1645)], from: CGPoint(x: 512, y: 0), to: CGPoint(x: 512, y: 1024))

// Moon glow and crescent, top right.
let moon = CGPoint(x: 770, y: 250)
radial(rgb(0xFFE9A8, 0.30), rgb(0xFFE9A8, 0), at: moon, radius: 230)
ctx.saveGState()
// Clip to everything except the bite, then fill the full moon: a crescent.
let bite = CGMutablePath()
bite.addRect(CGRect(x: 0, y: 0, width: 1024, height: 1024))
bite.addEllipse(in: CGRect(x: moon.x - 95 + 70, y: moon.y - 95 - 50, width: 190, height: 190))
ctx.addPath(bite); ctx.clip(using: .evenOdd)
circle(moon, 105, rgb(0xFFE7A0))
ctx.restoreGState()

// Stars.
let starColor = rgb(0xFFF6D8)
star(CGPoint(x: 210, y: 190), 30, starColor)
star(CGPoint(x: 560, y: 130), 20, starColor)
star(CGPoint(x: 900, y: 470), 22, starColor)
star(CGPoint(x: 130, y: 470), 16, starColor)
for (x, y, r) in [(330.0, 300.0, 6.0), (640.0, 330.0, 5.0), (900.0, 120.0, 6.0), (110.0, 330.0, 5.0), (470.0, 230.0, 4.0)] {
    circle(CGPoint(x: x, y: y), r, rgb(0xFFF6D8, 0.8))
}

// A bank of puffy clouds along the bottom, which the blob sleeps on.
ctx.saveGState()
let cloud = CGMutablePath()
for (x, y, r) in [(-20.0, 930.0, 130.0), (150.0, 880.0, 125.0), (330.0, 850.0, 135.0), (512.0, 840.0, 150.0),
                  (694.0, 850.0, 135.0), (874.0, 880.0, 125.0), (1044.0, 930.0, 130.0)] {
    cloud.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
}
cloud.addRect(CGRect(x: 0, y: 900, width: 1024, height: 124))
ctx.addPath(cloud); ctx.clip()
linear([rgb(0xF2EFFF), rgb(0xC9C2F7)], from: CGPoint(x: 512, y: 700), to: CGPoint(x: 512, y: 1024))
ctx.restoreGState()

// Body: a soft, squashed blob resting on the cloud.
let center = CGPoint(x: 512, y: 655)
let body = CGMutablePath()
let steps = 240
for i in 0...steps {
    let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
    let wobble = 1 + 0.03 * sin(3 * t + 0.4) + 0.015 * sin(5 * t)
    let x = center.x + 250 * wobble * cos(t)
    let y = center.y + 190 * wobble * sin(t) + (sin(t) > 0 ? 22 * sin(t) : 0) // flatter, heavier bottom
    if i == 0 { body.move(to: CGPoint(x: x, y: y)) } else { body.addLine(to: CGPoint(x: x, y: y)) }
}
body.closeSubpath()
// Soft shadow on the cloud.
ctx.setFillColor(rgb(0x8A80D8, 0.35))
ctx.fillEllipse(in: CGRect(x: 512 - 240, y: 840, width: 480, height: 60))
ctx.saveGState()
ctx.addPath(body); ctx.clip()
linear([rgb(0xC9B8FF), rgb(0x8E7BEF)], from: CGPoint(x: 512, y: 460), to: CGPoint(x: 512, y: 880))
ctx.setFillColor(rgb(0xFFFFFF, 0.22))
ctx.fillEllipse(in: CGRect(x: 340, y: 500, width: 170, height: 80))
ctx.restoreGState()


// Nightcap: a floppy cone flopping to the right, with stripes and a pompom.
let cap = CGMutablePath()
cap.move(to: CGPoint(x: 330, y: 520))
cap.addCurve(to: CGPoint(x: 560, y: 300), control1: CGPoint(x: 360, y: 400), control2: CGPoint(x: 450, y: 310))
cap.addCurve(to: CGPoint(x: 760, y: 420), control1: CGPoint(x: 660, y: 290), control2: CGPoint(x: 735, y: 340))
cap.addCurve(to: CGPoint(x: 690, y: 525), control1: CGPoint(x: 700, y: 400), control2: CGPoint(x: 650, y: 430))
cap.addCurve(to: CGPoint(x: 330, y: 520), control1: CGPoint(x: 580, y: 470), control2: CGPoint(x: 430, y: 470))
cap.closeSubpath()
ctx.saveGState()
ctx.addPath(cap); ctx.clip()
linear([rgb(0x6FD3FF), rgb(0x4AA6F0)], from: CGPoint(x: 400, y: 300), to: CGPoint(x: 700, y: 520))
ctx.setStrokeColor(rgb(0xFFFFFF, 0.55)); ctx.setLineWidth(26)
for k in 0..<4 {
    let x0 = CGFloat(430 + k * 95)
    ctx.move(to: CGPoint(x: x0, y: 280)); ctx.addLine(to: CGPoint(x: x0 - 90, y: 560))
}
ctx.strokePath()
ctx.restoreGState()
// Cap brim.
let brim = CGMutablePath()
brim.move(to: CGPoint(x: 310, y: 540))
brim.addCurve(to: CGPoint(x: 714, y: 540), control1: CGPoint(x: 420, y: 460), control2: CGPoint(x: 600, y: 460))
ctx.addPath(brim)
ctx.setLineCap(.round); ctx.setLineWidth(56); ctx.setStrokeColor(rgb(0xF4F1FF)); ctx.strokePath()
// Pompom.
circle(CGPoint(x: 770, y: 440), 46, rgb(0xFFFFFF))

// One big closed eye: a sleepy arc with lashes.
ctx.setStrokeColor(ink); ctx.setLineWidth(18); ctx.setLineCap(.round)
let eye = CGPoint(x: 512, y: 650)
ctx.addArc(center: CGPoint(x: eye.x, y: eye.y - 30), radius: 78, startAngle: .pi * 0.18, endAngle: .pi * 0.82, clockwise: false)
ctx.strokePath()
ctx.setLineWidth(12)
for a in [0.27, 0.73] {
    let ang = CGFloat.pi * CGFloat(a)
    let p0 = CGPoint(x: eye.x + 78 * cos(ang), y: eye.y - 30 + 78 * sin(ang))
    let p1 = CGPoint(x: eye.x + 104 * cos(ang), y: eye.y - 30 + 104 * sin(ang))
    ctx.move(to: p0); ctx.addLine(to: p1)
}
ctx.strokePath()

// Rosy cheeks.
circle(CGPoint(x: 380, y: 700), 34, rgb(0xFF8FB8, 0.55))
circle(CGPoint(x: 644, y: 700), 34, rgb(0xFF8FB8, 0.55))

// Tiny content smile.
ctx.setLineWidth(12)
ctx.addArc(center: CGPoint(x: 512, y: 730), radius: 22, startAngle: .pi * 0.15, endAngle: .pi * 0.85, clockwise: false)
ctx.strokePath()

// Zz floating up-left.
func zee(_ origin: CGPoint, _ w: CGFloat, _ lw: CGFloat) {
    ctx.setLineWidth(lw); ctx.setLineJoin(.round); ctx.setLineCap(.round)
    ctx.setStrokeColor(rgb(0xFFFFFF, 0.92))
    ctx.move(to: origin)
    ctx.addLine(to: CGPoint(x: origin.x + w, y: origin.y))
    ctx.addLine(to: CGPoint(x: origin.x, y: origin.y + w))
    ctx.addLine(to: CGPoint(x: origin.x + w, y: origin.y + w))
    ctx.strokePath()
}
zee(CGPoint(x: 205, y: 545), 62, 18)
zee(CGPoint(x: 150, y: 420), 42, 14)

let image = ctx.makeImage()!
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: output) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
print("wrote \(output) (\(size)×\(size))")
