import Foundation
import CoreGraphics
import ImageIO

// Draws long side-on ascents offline. The trail and every lighting pass sample the same skyline.
typealias RGB = SIMD3<Double>
struct RangeMap {
    let id, name, region: String
    let base, peak: Int
    let stops: [String]
    let heights: [Double]   // equally spaced along the ascent, starting in the valley
    let shadow: RGB
}
let ranges = [
    RangeMap(id: "northstar", name: "North Star", region: "Himalaya", base: 1080, peak: 5230,
             stops: ["Pine Valley", "Tree Line", "Ice Shelf"],
             heights: [0,0.03,0.09,0.15,0.21,0.27,0.32,0.45,0.47,0.56,0.65,0.77,0.74,0.85,0.98,1], shadow: RGB(43,66,93)),
    RangeMap(id: "juniper", name: "Juniper", region: "Cascades", base: 270, peak: 2835,
             stops: ["Mill Creek", "Juniper Pass", "High Meadow"],
             heights: [0,0.09,0.14,0.22,0.32,0.37,0.31,0.29,0.42,0.57,0.58,0.71,0.8,0.94,0.91,1], shadow: RGB(21,74,72)),
    RangeMap(id: "cinder", name: "Cinder Peak", region: "Andes", base: 1790, peak: 5870,
             stops: ["Salt Flats", "Red Mesa", "Ash Fields"],
             heights: [0,0.01,0.08,0.14,0.16,0.24,0.29,0.28,0.32,0.37,0.45,0.52,0.66,0.79,0.97,1], shadow: RGB(92,52,56)),
    RangeMap(id: "bluehorn", name: "Blue Horn", region: "Alps", base: 652, peak: 4215,
             stops: ["Ice Lake", "East Spur", "Glacier"],
             heights: [0,0.04,0.1,0.22,0.25,0.36,0.35,0.53,0.62,0.6,0.67,0.75,0.69,0.77,0.91,1], shadow: RGB(36,63,98)),
    RangeMap(id: "amber", name: "Amber Ridge", region: "Pyrenees", base: 448, peak: 3081,
             stops: ["Low Pines", "Twin Hills", "North Col"],
             heights: [0,0.08,0.19,0.17,0.24,0.3,0.46,0.44,0.48,0.6,0.71,0.83,0.78,0.87,0.95,1], shadow: RGB(77,62,94)),
    RangeMap(id: "boreal", name: "Boreal", region: "Alaska", base: 95, peak: 3540,
             stops: ["Fjord", "West Bluff", "Wind Gap"],
             heights: [0,0.03,0.07,0.12,0.26,0.39,0.46,0.5,0.51,0.46,0.57,0.72,0.81,0.78,0.9,1], shadow: RGB(34,74,87)),
]
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
let w = 1920, h = w * 9 / 16
func unit(_ t: Double) -> Double { min(1,max(0,t)) }
func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB { a + (b-a) * unit(t) }
func bell(_ t: Double) -> Double { exp(-t*t) }
func hash(_ i: Int) -> Double {
    var n = UInt32(truncatingIfNeeded: i) &* 747796405 &+ 2891336453
    n = (n ^ (n >> 16)) &* 2246822519
    return Double(n ^ (n >> 13)) / Double(UInt32.max)
}
func noise(_ t: Double) -> Double {
    let i = Int(floor(t)), f = t - floor(t)
    return hash(i) * (1-f) + hash(i+1)*f - 0.5
}
func detail(_ x: Double) -> Double {
    noise(x)*0.51 + noise(x*2.17)*0.26 + noise(x*4.3)*0.14 + noise(x*9.3)*0.09
}
func byte(_ t: Double) -> UInt8 { UInt8(clamping: Int(t + 0.5)) }

func render(_ map: RangeMap, seed: Int) throws {
    let shift = Double(seed) * 46
    let peakX = [0.79,0.84,0.745,0.8,0.78,0.82][seed]
    let peakY = [0.26,0.23,0.3,0.19,0.285,0.23][seed]
    let start = 0.075, foot = 0.915
    func ridge(_ x: Double) -> Double {
        let t = (x-start)/(peakX-start)
        let p = unit(t) * Double(map.heights.count-1)
        let i = min(map.heights.count-2,Int(p)), f = p - Double(i)
        let height = map.heights[i] * (1-f) + map.heights[i+1]*f
        let roughness = (0.007 + 0.055*height) * detail(shift + x*52) * unit(abs(x-peakX)*65)
        let descent = max(0, x-peakX) * (1.53 + 0.27*sin(x*21+shift))
        return max(peakY + min(abs(x-peakX),0.015)*0.35, foot - (foot-peakY)*height + roughness + descent)
    }
    let trail: [[Double]] = (0...360).map { i in
        let x = start + (peakX-start) * Double(i)/360
        let y = ridge(x)
        let altitude = Double(map.base) + Double(map.peak-map.base) * unit((foot-y)/(foot-peakY))
        return [(x*10000).rounded()/10000, ((y-0.003)*10000).rounded()/10000, altitude.rounded()]
    }
    let info: [String: Any] = ["id":map.id, "name":map.name, "place":map.region, "isVoyage":false,
                               "landmarks":map.stops, "profile":true, "trail":trail]
    let json = folder.appendingPathComponent(map.id+".json")
    guard !FileManager.default.fileExists(atPath: json.path) else { return }
    let morning = [RGB(55,129,184), RGB(61,149,161), RGB(131,115,151),
                   RGB(66,116,164), RGB(104,101,161), RGB(54,128,164)][seed]
    let skyTop = [RGB(5,11,29),RGB(14,25,51),RGB(33,49,85),RGB(48,81,128),morning]
    let skyLow = [RGB(46,66,103),RGB(95,87,133),RGB(232,148,147),RGB(255,200,137),RGB(218,231,222)]
    let moonX = seed % 2 == 0 ? 0.895 : 0.556
    for k in 0..<5 {
        let t = Double(k)/4
        let canvas = CGContext(data:nil, width:w, height:h, bitsPerComponent:8, bytesPerRow:w*4,
                               space:CGColorSpace(name:CGColorSpace.sRGB)!, bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
        let pixels = canvas.data!.assumingMemoryBound(to: UInt8.self)
        for i in 0..<w {
            let x = Double(i)/Double(w), top = ridge(x)
            let rear = 0.53 + 0.11 * sin(shift+x*9) + 0.21*detail(x*11+shift)
            let near = 0.72 + 0.09 * sin(shift+x*12) + 0.15*detail(x*16+shift)
            let tree = max(0,1-abs(Double(i%8)-4)/4) * (0.004+0.023*hash(i/8+seed))
            let snow = top + max(0, (0.49-top + 0.08*detail(x*43+shift))*0.19 + detail(x*99)*0.055)
            let contour = top*0.92 + ridge(x+0.011)*0.08
            for j in 0..<h {
                let y = Double(j)/Double(h)
                let sky = mix(skyTop[k],skyLow[k],pow(unit(y/0.65),1.15))
                var c = sky
                let dx = (x-moonX)*16/9, dy = y-0.144
                if k < 3 {
                    let moon = (dx*dx+dy*dy).squareRoot()
                    c += RGB(97,98,99) * ((1-t*1.85)*bell(moon/0.089))
                    if moon<0.026 && hypot(dx-0.012,dy+0.009)>0.024 {
                        c = mix(c, RGB(255,247,222),1-t*1.85)
                    }
                    let cell = i/9 + j/9*w + seed*234
                    if hash(cell)<0.052 {
                        let sx = Double(i%9)-2-hash(cell+501)*5, sy = Double(j%9)-2-hash(cell+1501)*5
                        c += RGB(216,226,255) * ((1-1.72*t) * bell(hypot(sx,sy)/(0.5+hash(cell+231)*1.2)))
                    }
                }
                if y > rear { c = mix(skyLow[k],RGB(5,14,34),0.34 + 0.11*(1-t)) }
                if y > near { c = mix(skyLow[k],RGB(5,14,34),0.52 + 0.16*(1-t)) }
                if x < 0.49 && seed != 2 && y > top-tree { c = mix(RGB(88,113,142),map.shadow,t) }
                if y >= top {
                    let depth = y-top
                    c = mix(RGB(14,26,49),map.shadow,0.18 + 0.82*t) * (0.66 + 0.63*bell(depth/0.45))
                    if y < snow && top < 0.49 { c = mix(RGB(173,192,222),RGB(255,240,225),t) }
                    let gap = (y - contour) / (0.033 + 0.048 * x)
                    let line = abs(gap-gap.rounded())
                    if gap > 0.5 && line<0.024 { c += RGB(18,22,26)*((1-line/0.024)*bell(depth/0.37)) }
                }
                let mist = bell((y-0.836-0.01*sin(x*22+shift))/0.024) * bell((x-0.24)/0.25)
                c += RGB(62,70,83)*mist
                c += RGB(repeating: 3*(hash(i+j*w)-0.5))
                let p = (j*w+i)*4
                pixels[p]=byte(c.x); pixels[p+1]=byte(c.y); pixels[p+2]=byte(c.z)
            }
        }
        let path = folder.appendingPathComponent("\(map.id)-\(k).heic")
        let target = CGImageDestinationCreateWithURL(path as CFURL, "public.heic" as CFString, 1, nil)!
        CGImageDestinationAddImage(target, canvas.makeImage()!, [kCGImageDestinationLossyCompressionQuality:0.68] as CFDictionary)
        precondition(CGImageDestinationFinalize(target))
    }
    try JSONSerialization.data(withJSONObject: info, options: .sortedKeys).write(to: json)
}
for (index, map) in ranges.enumerated() { try render(map, seed: index) }
