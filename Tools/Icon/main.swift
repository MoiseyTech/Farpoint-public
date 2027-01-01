import AppKit

// Draws the app icon, a trail that climbs to the light on the summit. Usage: icon <output.png>
let output = URL(fileURLWithPath: CommandLine.arguments[1])

func color(_ hex: Int, _ alpha: Double = 1) -> NSColor {
    NSColor(srgbRed: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, alpha: alpha)
}
func p(_ x: Double, _ y: Double) -> NSPoint { NSPoint(x: x, y: y) }
func fill(_ points: [NSPoint], _ color: NSColor) {
    let path = NSBezierPath()
    path.move(to: points[0])
    points.dropFirst().forEach { path.line(to: $0) }
    path.close()
    color.setFill()
    path.fill()
}
func dot(_ radius: Double, _ color: NSColor) {
    color.setFill()
    NSBezierPath(ovalIn: NSRect(x: 50 - radius, y: 24 - radius, width: 2 * radius, height: 2 * radius)).fill()
}

let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4,
                              hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
let graphics = NSGraphicsContext(bitmapImageRep: bitmap)!
NSGraphicsContext.current = graphics
// The drawing is 100 wide with 0 at the top, inside the margin that macOS icons have.
graphics.cgContext.translateBy(x: 100, y: 924)
graphics.cgContext.scaleBy(x: 8.24, y: -8.24)

let tile = NSRect(x: 0, y: 0, width: 100, height: 100)
NSBezierPath(roundedRect: tile, xRadius: 22.5, yRadius: 22.5).addClip()
NSGradient(colors: [color(0x0b1a48), color(0x2a5088), color(0xb98aa0), color(0xf7b077)], atLocations: [0, 0.5, 0.8, 1], colorSpace: .sRGB)!
    .draw(from: p(0, 0), to: p(0, 100), options: [])
fill([p(-6, 100), p(50, 24), p(106, 100)], color(0x142b57))
fill([p(50, 24), p(106, 100), p(58, 100), p(52, 70), p(58, 52)], color(0x21457d))

let trail = CGMutablePath()
trail.move(to: p(34, 100))
trail.addCurve(to: p(52, 72), control1: p(68, 90), control2: p(74, 80))
trail.addCurve(to: p(52, 51), control1: p(30, 64), control2: p(36, 58))
trail.addCurve(to: p(50, 25), control1: p(68, 44), control2: p(54, 36))
let line = trail.copy(strokingWithWidth: 5.5, lineCap: .round, lineJoin: .round, miterLimit: 10)
graphics.cgContext.saveGState()
graphics.cgContext.addPath(line)
graphics.cgContext.clip()
NSGradient(starting: color(0xf2a13c), ending: color(0xffe3a0))!.draw(from: p(0, 100), to: p(0, 25), options: [.drawsBeforeStartingLocation, .drawsAfterEndingLocation])
graphics.cgContext.restoreGState()
dot(10, color(0xffe3a0, 0.3))
dot(5.5, color(0xfff4d6))
try! bitmap.representation(using: .png, properties: [:])!.write(to: output)
