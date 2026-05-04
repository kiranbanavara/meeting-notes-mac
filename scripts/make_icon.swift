import AppKit
import Foundation

let size = 1024
let image = NSImage(size: NSSize(width: size, height: size))

image.lockFocus()
guard let context = NSGraphicsContext.current?.cgContext else {
    fatalError("Could not create graphics context")
}

context.setAllowsAntialiasing(true)
context.setShouldAntialias(true)

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        calibratedRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

let rect = CGRect(x: 0, y: 0, width: size, height: size)
let bg = NSGradient(colors: [color(0x245C73), color(0x2C8F88), color(0xB7A24B)])!
let bgPath = NSBezierPath(roundedRect: rect, xRadius: 220, yRadius: 220)
bgPath.addClip()
bg.draw(in: bgPath, angle: -45)

color(0xF2D264, 0.18).setFill()
NSBezierPath(ovalIn: CGRect(x: 704, y: 740, width: 172, height: 172)).fill()
color(0xF9FBF8, 0.12).setFill()
NSBezierPath(ovalIn: CGRect(x: 76, y: 114, width: 240, height: 240)).fill()

let paper = CGRect(x: 302, y: 164, width: 436, height: 696)
context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -28), blur: 32, color: color(0x0B2630, 0.35).cgColor)
color(0xFFFDF5).setFill()
NSBezierPath(rect: paper).fill()
context.restoreGState()

let fold = NSBezierPath()
fold.move(to: CGPoint(x: 620, y: 860))
fold.line(to: CGPoint(x: 738, y: 736))
fold.line(to: CGPoint(x: 620, y: 736))
fold.close()
color(0xCCE2DB).setFill()
fold.fill()

func strokeLine(from start: CGPoint, to end: CGPoint, width: CGFloat, color strokeColor: NSColor) {
    let path = NSBezierPath()
    path.lineCapStyle = .round
    path.lineWidth = width
    path.move(to: start)
    path.line(to: end)
    strokeColor.setStroke()
    path.stroke()
}

strokeLine(from: CGPoint(x: 348, y: 732), to: CGPoint(x: 598, y: 732), width: 30, color: color(0x235267))
strokeLine(from: CGPoint(x: 348, y: 642), to: CGPoint(x: 676, y: 642), width: 30, color: color(0x235267, 0.82))
strokeLine(from: CGPoint(x: 348, y: 552), to: CGPoint(x: 568, y: 552), width: 30, color: color(0x235267, 0.72))

let mic = NSBezierPath(roundedRect: CGRect(x: 452, y: 520, width: 120, height: 230), xRadius: 60, yRadius: 60)
color(0xF2D264).setFill()
mic.fill()

let micArc = NSBezierPath()
micArc.lineCapStyle = .round
micArc.lineWidth = 34
micArc.appendArc(withCenter: CGPoint(x: 512, y: 598), radius: 118, startAngle: 180, endAngle: 360, clockwise: true)
color(0x123847).setStroke()
micArc.stroke()
strokeLine(from: CGPoint(x: 512, y: 466), to: CGPoint(x: 512, y: 394), width: 34, color: color(0x123847))
strokeLine(from: CGPoint(x: 448, y: 394), to: CGPoint(x: 576, y: 394), width: 34, color: color(0x123847))

func waveform(color strokeColor: NSColor, width: CGFloat) {
    let path = NSBezierPath()
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    path.lineWidth = width
    path.move(to: CGPoint(x: 268, y: 388))
    path.curve(to: CGPoint(x: 352, y: 514), controlPoint1: CGPoint(x: 310, y: 388), controlPoint2: CGPoint(x: 310, y: 514))
    path.curve(to: CGPoint(x: 436, y: 262), controlPoint1: CGPoint(x: 394, y: 514), controlPoint2: CGPoint(x: 394, y: 262))
    path.curve(to: CGPoint(x: 520, y: 514), controlPoint1: CGPoint(x: 478, y: 262), controlPoint2: CGPoint(x: 478, y: 514))
    path.curve(to: CGPoint(x: 604, y: 262), controlPoint1: CGPoint(x: 562, y: 514), controlPoint2: CGPoint(x: 562, y: 262))
    path.curve(to: CGPoint(x: 688, y: 388), controlPoint1: CGPoint(x: 646, y: 262), controlPoint2: CGPoint(x: 646, y: 388))
    strokeColor.setStroke()
    path.stroke()
}

waveform(color: color(0x123847), width: 54)
waveform(color: color(0xF9F4DF), width: 30)

image.unlockFocus()

let outputURL = URL(fileURLWithPath: CommandLine.arguments[1])
guard let tiff = image.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiff),
      let png = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("Could not encode PNG")
}

try png.write(to: outputURL)
