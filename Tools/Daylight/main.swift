import Foundation
import CoreGraphics
import ImageIO

// Offline lighting pass for an illustrated place. One fixed view keeps the geometry exactly
// aligned while PlaceView crossfades. Coordinates are measured on a 640 x 360 proof.
typealias RGB = SIMD3<Float>
func ramp(_ low: Float, _ high: Float, _ x: Float) -> Float {
    let t = max(0, min(1, (x - low) / (high - low)))
    return t * t * (3 - 2 * t)
}
func square(_ x: Float) -> Float { x * x }
func byte(_ x: Float) -> UInt8 { UInt8(clamping: Int(x * 255 + 0.5)) }

let args = Array(CommandLine.arguments.dropFirst())
guard args.count >= 5, let east = Float(args[2]), let horizon = Float(args[3]), let sky = Float(args[4]) else {
    print("daylight <morning.png> <output directory> <light x> <horizon y> <star cutoff y> [lampX,lampY,radius ...]")
    exit(1)
}
let folder = URL(fileURLWithPath: args[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: args[0]) as CFURL, nil)!
let art = CGImageSourceCreateImageAtIndex(source, 0, nil)!
let width = art.width, height = art.height
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
func canvas() -> CGContext {
    CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 4 * width,
              space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
}
let texture = canvas()
texture.draw(art, in: CGRect(x: 0, y: 0, width: width, height: height))
let rgb = texture.data!.assumingMemoryBound(to: UInt8.self)
let lamps = args.dropFirst(5).map { item -> RGB in
    let v = item.split(separator: ",").compactMap { Float($0) }
    precondition(v.count == 3 && v[2] > 0)
    return RGB(v[0], v[1], v[2])
}

struct Light {
    let ambient, tint, haze: RGB
    let bloom, lights, stars: Float
}
let phases = [
    Light(ambient: RGB(0.008,0.019,0.068), tint: RGB(0.175,0.32,0.54), haze: RGB(0.014,0.085,0.16), bloom: 0.06, lights: 1, stars: 1),
    Light(ambient: RGB(0.036,0.042,0.12), tint: RGB(0.34,0.40,0.62), haze: RGB(0.34,0.15,0.14), bloom: 0.18, lights: 0.85, stars: 0.45),
    Light(ambient: RGB(0.065,0.058,0.133), tint: RGB(0.67,0.55,0.71), haze: RGB(0.38,0.18,0.075), bloom: 0.32, lights: 0.42, stars: 0.1),
    Light(ambient: RGB(0.055,0.045,0.08), tint: RGB(1.05,0.815,0.665), haze: RGB(0.22,0.155,0.072), bloom: 0.33, lights: 0.09, stars: 0),
]

for (index, light) in phases.enumerated() {
    let output = canvas()
    let pixels = output.data!.assumingMemoryBound(to: UInt8.self)
    for row in 0..<height {
        let y = 360 * Float(row) / Float(height)
        let altitude = ramp(0, max(1,horizon), y)
        let highSky = sky > 0 ? (1 - altitude) * (1 - ramp(0, 3.5, Float(index))) : 0
        let band = exp(-square((y - horizon) / 73))
        for col in 0..<width {
            let x = 640 * Float(col) / Float(width)
            let p = (row * width + col) * 4
            let color = RGB(Float(rgb[p]), Float(rgb[p+1]), Float(rgb[p+2])) / 255
            let value = 0.25 * color.x + 0.62 * color.y + 0.13 * color.z
            let luminous = ramp(0.18, 1, value)
            let atmosphere = min(1, band * (0.25 + 0.85 * luminous))
            let sun = exp(-square((x - east) / 147) - square((y - horizon + 8) / 102))
            // Blue skylight in the shade, grazing warm sunlight on brighter surfaces.
            let desaturation: Float = [0.56, 0.43, 0.26, 0.08][index]
            let surface = color + (RGB(repeating: value) - color) * desaturation
            var c = light.ambient + light.tint * surface * (1 - 0.53 * highSky)
            let distant: Float = sky > 0 ? 1 : 0.42
            c += light.haze * atmosphere * (0.55 + 0.45 * sun) * distant
            c += RGB(1,0.64,0.32) * (sun * light.bloom * (0.32 + luminous) * distant)
            c += RGB(-0.08,0.002,0.125) * ((1 - luminous) * value * Float(index) / 3)
            pixels[p] = byte(c.x); pixels[p+1] = byte(c.y); pixels[p+2] = byte(c.z)
        }
    }

    // Sparse, reproducible stars and pools of light at windows and lanterns.
    output.scaleBy(x: CGFloat(width) / 640, y: CGFloat(height) / 360)
    output.setBlendMode(.screen)
    func glow(_ x: Float, _ y: Float, _ radius: Float, _ strength: Float, _ color: RGB) {
        let center = CGPoint(x: CGFloat(x), y: CGFloat(360-y))
        let colors = [Float(1),0.8,0.24,0.05,0].map { opacity in
            CGColor(red: CGFloat(color.x), green: CGFloat(color.y), blue: CGFloat(color.z), alpha: CGFloat(strength * opacity))
        }
        let gradient = CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: [0,0.07,0.19,0.55,1])!
        output.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center,
                                  endRadius: CGFloat(radius), options: [])
    }
    if sky > 0 && light.stars > 0 {
        var seed = UInt32(1 + east * 359 + horizon)
        func sample() -> Float {
            seed = seed &* 1664525 &+ 1013904223
            return Float(seed >> 8) / 16777216
        }
        for _ in 0..<Int(sky * 1.6) {
            let x = sample() * 640, y = sample() * sky
            let p = (Int(y * Float(height) / 360) * width + Int(x * Float(width) / 640)) * 4
            guard rgb[p+2] > 172, rgb[p+1] > 145 else { continue }
            glow(x, y, 1.3 + 4 * square(sample()), light.stars * (0.43 + 0.56 * sample()), RGB(0.89,0.955,1))
        }
    }
    for lamp in lamps {
        glow(lamp.x, lamp.y, lamp.z * 7, light.lights, RGB(1,0.52,0.13))
        glow(lamp.x, lamp.y, lamp.z * 2.4, light.lights, RGB(1,0.83,0.4))
    }
    let url = folder.appendingPathComponent("\(index).png")
    let file = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(file, output.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(file))
}
