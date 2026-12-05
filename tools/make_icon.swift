import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Erzeugt ein 1024×1024-App-Icon (ohne Alphakanal): Tacho-Skala über angedeuteter Karte.
let size = 1024
let s = CGFloat(size)
let outPath = CommandLine.arguments[1]

let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}
func rad(_ deg: CGFloat) -> CGFloat { deg * .pi / 180 }

// Hintergrund: dunkler Verlauf von oben nach unten.
let bg = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                    colors: [rgb(0x1F3B5C), rgb(0x0B1522)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: s), end: CGPoint(x: 0, y: 0), options: [])

// Angedeutete Straßen wie auf einer Karte.
ctx.setLineCap(.round)
ctx.setStrokeColor(rgb(0xFFFFFF, 0.07))
ctx.setLineWidth(34)
let roads: [[CGPoint]] = [
    [CGPoint(x: -50, y: 300), CGPoint(x: 300, y: 380), CGPoint(x: 650, y: 200), CGPoint(x: 1080, y: 260)],
    [CGPoint(x: 180, y: -50), CGPoint(x: 260, y: 400), CGPoint(x: 120, y: 800), CGPoint(x: 220, y: 1080)],
    [CGPoint(x: 1080, y: 760), CGPoint(x: 760, y: 700), CGPoint(x: 600, y: 940), CGPoint(x: 420, y: 1080)],
    [CGPoint(x: 820, y: -50), CGPoint(x: 900, y: 300), CGPoint(x: 780, y: 520), CGPoint(x: 1080, y: 600)],
]
for r in roads {
    ctx.move(to: r[0])
    ctx.addCurve(to: r[3], control1: r[1], control2: r[2])
    ctx.strokePath()
}

// Skala: 270°-Bogen, Start unten links (225°), Ende unten rechts (-45°).
let center = CGPoint(x: s / 2, y: s / 2 - 10)
let radius: CGFloat = 330
let startAngle: CGFloat = 225
let sweep: CGFloat = 270
let value: CGFloat = 0.68
let needleAngle = startAngle - sweep * value

// Hintergrundspur.
ctx.setLineWidth(70)
ctx.setStrokeColor(rgb(0xFFFFFF, 0.16))
ctx.addArc(center: center, radius: radius, startAngle: rad(startAngle), endAngle: rad(startAngle - sweep), clockwise: true)
ctx.strokePath()

// Gefüllter Teil bis zur Nadel.
ctx.setStrokeColor(rgb(0xFF8A1F))
ctx.addArc(center: center, radius: radius, startAngle: rad(startAngle), endAngle: rad(needleAngle), clockwise: true)
ctx.strokePath()

// Teilstriche innerhalb des Bogens.
ctx.setLineCap(.round)
for i in 0...10 {
    let a = rad(startAngle - sweep * CGFloat(i) / 10)
    let major = i % 5 == 0
    let inner = radius - (major ? 130 : 105)
    let outer = radius - 65
    ctx.setLineWidth(major ? 22 : 14)
    ctx.setStrokeColor(rgb(0xFFFFFF, major ? 0.95 : 0.6))
    ctx.move(to: CGPoint(x: center.x + cos(a) * inner, y: center.y + sin(a) * inner))
    ctx.addLine(to: CGPoint(x: center.x + cos(a) * outer, y: center.y + sin(a) * outer))
    ctx.strokePath()
}

// Nadel als schlankes Dreieck.
let na = rad(needleAngle)
let tip = CGPoint(x: center.x + cos(na) * (radius - 40), y: center.y + sin(na) * (radius - 40))
let perp = na + .pi / 2
let baseHalf: CGFloat = 26
ctx.setFillColor(rgb(0xFFFFFF))
ctx.move(to: tip)
ctx.addLine(to: CGPoint(x: center.x + cos(perp) * baseHalf, y: center.y + sin(perp) * baseHalf))
ctx.addLine(to: CGPoint(x: center.x - cos(perp) * baseHalf, y: center.y - sin(perp) * baseHalf))
ctx.closePath()
ctx.fillPath()

// Nabe.
ctx.setFillColor(rgb(0xFFFFFF))
ctx.fillEllipse(in: CGRect(x: center.x - 62, y: center.y - 62, width: 124, height: 124))
ctx.setFillColor(rgb(0xFF8A1F))
ctx.fillEllipse(in: CGRect(x: center.x - 30, y: center.y - 30, width: 60, height: 60))

let image = ctx.makeImage()!
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: outPath) as CFURL,
                                           UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, image, nil)
guard CGImageDestinationFinalize(dest) else { fatalError("PNG konnte nicht geschrieben werden") }
print("ok", outPath)
