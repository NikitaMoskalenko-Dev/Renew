import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Usage: swift make_icon.swift <variant> <out.png>
// Variants: indigo, night, light, dark, tinted

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

let size = 1024
let s = CGFloat(size)
let variant = CommandLine.arguments[1]
let out = CommandLine.arguments[2]

let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

func linear(_ colors: [CGColor], from: CGPoint, to: CGPoint) {
    let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)!
    ctx.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}

// Infinity sign: lemniscate of Bernoulli, slightly flattened vertically.
func infinityPath() -> CGPath {
    let p = CGMutablePath()
    let a = s * 0.335
    let c = CGPoint(x: s / 2, y: s / 2)
    let n = 720
    for i in 0...n {
        let t = CGFloat(i) / CGFloat(n) * 2 * .pi
        let d = 1 + sin(t) * sin(t)
        let x = a * cos(t) / d
        let y = a * sin(t) * cos(t) / d * 1.12
        let pt = CGPoint(x: c.x + x, y: c.y + y)
        i == 0 ? p.move(to: pt) : p.addLine(to: pt)
    }
    p.closeSubpath()
    return p
}

let lineWidth = s * 0.105
let stroke = infinityPath().copy(strokingWithWidth: lineWidth, lineCap: .round, lineJoin: .round, miterLimit: 10)

// Background (full square: iOS applies the mask itself).
let top = CGPoint(x: 0, y: s), bottom = CGPoint(x: s, y: 0)
switch variant {
case "indigo": linear([rgb(0x7D7AFF), rgb(0x5856D6), rgb(0x3A37A8)], from: top, to: bottom)
case "night", "dark": linear([rgb(0x1E1D3F), rgb(0x0B0B1A)], from: top, to: bottom)
case "light": linear([rgb(0xFFFFFF), rgb(0xEEEDFC)], from: top, to: bottom)
case "tinted": break // transparent; the system tints the grayscale mark
default: fatalError("unknown variant")
}

// Soft glow / shadow under the mark.
ctx.saveGState()
switch variant {
case "indigo": ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.012), blur: s * 0.04, color: rgb(0x1A1866, 0.45))
case "night", "dark": ctx.setShadow(offset: .zero, blur: s * 0.06, color: rgb(0x7D7AFF, 0.55))
case "light": ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.01), blur: s * 0.03, color: rgb(0x5856D6, 0.25))
default: break
}
ctx.addPath(stroke)
ctx.setFillColor(rgb(0xFFFFFF))
ctx.fillPath()
ctx.restoreGState()

// Mark fill.
ctx.saveGState()
ctx.addPath(stroke)
ctx.clip()
let left = CGPoint(x: s * 0.12, y: s / 2), right = CGPoint(x: s * 0.88, y: s / 2)
switch variant {
case "indigo": linear([rgb(0xFFFFFF), rgb(0xE4E3FF)], from: left, to: right)
case "night", "dark": linear([rgb(0x7D7AFF), rgb(0xBF5AF2), rgb(0xFF2D55)], from: left, to: right)
case "light": linear([rgb(0x5856D6), rgb(0xAF52DE)], from: left, to: right)
case "tinted": linear([rgb(0xFFFFFF), rgb(0xBDBDBD)], from: left, to: right)
default: break
}
ctx.restoreGState()

let image = ctx.makeImage()!
let url = URL(fileURLWithPath: out) as CFURL
let dest = CGImageDestinationCreateWithURL(url, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
print("wrote \(out)")
