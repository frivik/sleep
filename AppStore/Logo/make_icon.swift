// Draws the Frivik Sleep app icon: Frivik Lift's one-eyed blob, asleep under a crescent moon.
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

let ink = rgb(0x15123A)

// Background: deep night blue, like Frivik Lift's plum.
linear([rgb(0x2C2A6E), rgb(0x0F0E2A)], from: CGPoint(x: 0, y: 0), to: CGPoint(x: 1024, y: 1024))
// Soft glow behind the creature.
radial(rgb(0x8C7BFF, 0.30), rgb(0x8C7BFF, 0), at: CGPoint(x: 512, y: 620), radius: 440)

// Crescent moon above, where Frivik Lift has its barbell.
let moon = CGPoint(x: 512, y: 250)
radial(rgb(0xFFE3A3, 0.22), rgb(0xFFE3A3, 0), at: moon, radius: 200)
ctx.saveGState()
let bite = CGMutablePath()
bite.addRect(CGRect(x: 0, y: 0, width: 1024, height: 1024))
bite.addEllipse(in: CGRect(x: moon.x - 100 + 58, y: moon.y - 100 - 40, width: 200, height: 200))
ctx.addPath(bite); ctx.clip(using: .evenOdd)
ctx.setFillColor(rgb(0xFFE3A3))
ctx.fillEllipse(in: CGRect(x: moon.x - 110, y: moon.y - 110, width: 220, height: 220))
ctx.restoreGState()

// Feet.
ctx.setFillColor(rgb(0x6E5BD6))
for x in [CGFloat(420), 604] { ctx.fillEllipse(in: CGRect(x: x - 62, y: 806, width: 124, height: 70)) }

// Body: the same wobbly blob as Frivik Lift, in lavender.
let center = CGPoint(x: 512, y: 640)
let body = CGMutablePath()
let steps = 240
for i in 0...steps {
    let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
    let wobble = 1 + 0.035 * sin(3 * t + 0.6) + 0.02 * sin(5 * t)
    let x = center.x + 232 * wobble * cos(t)
    let y = center.y + 205 * wobble * sin(t) + (sin(t) > 0 ? 18 * sin(t) : 0) // a heavier bottom
    if i == 0 { body.move(to: CGPoint(x: x, y: y)) } else { body.addLine(to: CGPoint(x: x, y: y)) }
}
body.closeSubpath()
ctx.saveGState()
ctx.addPath(body); ctx.clip()
linear([rgb(0xB8A8FF), rgb(0x7A64E8)], from: CGPoint(x: 512, y: 420), to: CGPoint(x: 512, y: 880))
// Shine.
ctx.setFillColor(rgb(0xFFFFFF, 0.16))
ctx.fillEllipse(in: CGRect(x: 360, y: 470, width: 170, height: 90))
ctx.restoreGState()

// One big eye, closed: a calm downward arc.
ctx.setStrokeColor(ink); ctx.setLineCap(.round); ctx.setLineWidth(26)
ctx.addArc(center: CGPoint(x: 512, y: 560), radius: 92, startAngle: .pi * 0.2, endAngle: .pi * 0.8, clockwise: false)
ctx.strokePath()

// Small relaxed mouth.
ctx.setLineWidth(16)
ctx.addArc(center: CGPoint(x: 512, y: 722), radius: 24, startAngle: .pi * 0.2, endAngle: .pi * 0.8, clockwise: false)
ctx.strokePath()

let image = ctx.makeImage()!
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: output) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
print("wrote \(output) (\(size)×\(size))")
