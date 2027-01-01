import CoreGraphics
import Foundation
import ImageIO

typealias V3 = SIMD3<Float>

func parallel(_ count: Int, _ body: (Int) -> Void) { DispatchQueue.concurrentPerform(iterations: count, execute: body) }
func clamp(_ x: Float, _ a: Float = 0, _ b: Float = 1) -> Float { min(max(x, a), b) }
func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t) }
func mix(_ a: V3, _ b: V3, _ t: Float) -> V3 { a + (b - a) * t }
func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
func dot(_ a: V3, _ b: V3) -> Float { (a * b).sum() }
func normalize(_ a: V3) -> V3 { a / dot(a, a).squareRoot() }
func cross(_ a: V3, _ b: V3) -> V3 { V3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) }

func hash(_ x: Int, _ y: Int, _ seed: Int = 0) -> Float {
    var h = UInt32(truncatingIfNeeded: x &* 374_761_393 &+ y &* 668_265_263 &+ seed &* 69_069)
    h = (h ^ (h >> 13)) &* 1_274_126_177
    h ^= h >> 16
    return Float(h & 0xFFFFFF) / Float(0xFFFFFF)
}

func noise(_ x: Float, _ y: Float, _ seed: Int = 0) -> Float {
    let fx = x.rounded(.down), fy = y.rounded(.down)
    let (ix, iy) = (Int(fx), Int(fy))
    var (u, v) = (x - fx, y - fy)
    u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v)
    return mix(mix(hash(ix, iy, seed), hash(ix + 1, iy, seed), u), mix(hash(ix, iy + 1, seed), hash(ix + 1, iy + 1, seed), u), v)
}

func fbm(_ x: Float, _ y: Float, octaves: Int, seed: Int = 0) -> Float {
    var (sum, size, x, y, total) = (Float(0), Float(0.5), x, y, Float(0))
    for i in 0..<octaves {
        sum += noise(x, y, seed + i) * size
        total += size
        size *= 0.5; x = x * 2.03 + 17; y = y * 2.03 + 9
    }
    return sum / total
}

/// A square grid of numbers over the ground, in metres east (x) and north (y) of the summit.
final class Grid {
    let n: Int, cell: Float, originX: Float, originY: Float
    let v: UnsafeMutablePointer<Float>
    init(n: Int, cell: Float, centerX: Float, centerY: Float) {
        self.n = n; self.cell = cell
        originX = centerX - Float(n) * cell / 2
        originY = centerY - Float(n) * cell / 2
        v = .allocate(capacity: n * n)
        v.initialize(repeating: 0, count: n * n)
    }
    deinit { v.deallocate() }

    func x(_ i: Int) -> Float { originX + Float(i) * cell }
    func y(_ j: Int) -> Float { originY + Float(j) * cell }
    func contains(_ x: Float, _ y: Float) -> Bool {
        let (a, b) = ((x - originX) / cell, (y - originY) / cell)
        return a >= 2 && b >= 2 && a < Float(n - 3) && b < Float(n - 3)
    }
    @inline(__always) func at(_ x: Float, _ y: Float) -> Float {
        let a = clamp((x - originX) / cell, 0, Float(n) - 1.01), b = clamp((y - originY) / cell, 0, Float(n) - 1.01)
        let (i, j) = (Int(a), Int(b)), (u, w) = (a - Float(i), b - Float(j))
        let p = v + j * n + i
        return mix(mix(p[0], p[1], u), mix(p[n], p[n + 1], u), w)
    }
    func fill(_ value: (Float, Float) -> Float) {
        parallel(n) { j in for i in 0..<n { v[j * n + i] = value(x(i), y(j)) } }
    }
}

/// Real elevation from the open Terrain Tiles data set, at one zoom level.
final class Elevation {
    let zoom: Int, lat: Double, lon: Double
    private var tiles: [Int: [Float]] = [:]
    private let x0: Int, y0: Int, side: Int
    private let metres: Double, px: Double, py: Double

    init(lat: Double, lon: Double, zoom: Int, centerX: Double, centerY: Double, half: Double, cache: URL) {
        self.zoom = zoom; self.lat = lat; self.lon = lon
        let world = 256 * pow(2, Double(zoom)), rad = lat * .pi / 180
        px = (lon + 180) / 360 * world
        py = (1 - asinh(tan(rad)) / .pi) / 2 * world
        metres = 40_075_016.686 * cos(rad) / world
        let cx = px + centerX / metres, cy = py - centerY / metres, r = half / metres + 4
        x0 = Int((cx - r) / 256); y0 = Int((cy - r) / 256)
        let x1 = Int((cx + r) / 256), y1 = Int((cy + r) / 256)
        side = x1 - x0 + 1
        let wanted = (y0...y1).flatMap { y in (x0...x1).map { ($0, y) } }
        let lock = NSLock()
        parallel(wanted.count) { k in
            let (tx, ty) = wanted[k]
            let file = cache.appendingPathComponent("\(zoom)-\(tx)-\(ty).png")
            if !FileManager.default.fileExists(atPath: file.path) {
                let url = URL(string: "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/\(zoom)/\(tx)/\(ty).png")!
                guard let data = try? Data(contentsOf: url) else { fatalError("no tile \(url)") }
                try! data.write(to: file)
            }
            let source = CGImageSourceCreateWithURL(file as CFURL, nil)!
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil)!
            let raw = image.dataProvider!.data! as Data, step = image.bitsPerPixel / 8
            var heights = [Float](repeating: 0, count: 65536)
            for j in 0..<256 {
                for i in 0..<256 {
                    let o = j * image.bytesPerRow + i * step
                    heights[j * 256 + i] = Float(raw[o]) * 256 + Float(raw[o + 1]) + Float(raw[o + 2]) / 256 - 32768
                }
            }
            lock.lock(); tiles[(ty - y0) * side + tx - x0] = heights; lock.unlock()
        }
    }

    private func pixel(_ i: Int, _ j: Int) -> Float {
        let (tx, ty) = (i >> 8, j >> 8)
        guard let tile = tiles[(ty - y0) * side + tx - x0] else { return 0 }
        return tile[(j & 255) * 256 + (i & 255)]
    }

    /// Smooth (cubic) height in metres.
    func height(_ x: Float, _ y: Float) -> Float {
        let a = px + Double(x) / metres - 0.5, b = py - Double(y) / metres - 0.5
        let i = Int(a.rounded(.down)), j = Int(b.rounded(.down))
        func weights(_ t: Float) -> (Float, Float, Float, Float) {
            // Between a B-spline, which hides the steps in the source data, and
            // Catmull-Rom, which keeps the ridges sharp.
            let s = 1 - t
            let soft = SIMD4(s * s * s / 6, (3 * t * t * t - 6 * t * t + 4) / 6, (3 * s * s * s - 6 * s * s + 4) / 6, t * t * t / 6)
            let sharp = SIMD4(-t * s * s, 2 - 5 * t * t + 3 * t * t * t, t + 4 * t * t - 3 * t * t * t, -t * t * s) / 2
            let w = soft * 0.5 + sharp * 0.5
            return (w.x, w.y, w.z, w.w)
        }
        let u = weights(Float(a - Double(i))), w = weights(Float(b - Double(j)))
        func row(_ j: Int) -> Float { pixel(i - 1, j) * u.0 + pixel(i, j) * u.1 + pixel(i + 1, j) * u.2 + pixel(i + 2, j) * u.3 }
        return row(j - 1) * w.0 + row(j) * w.1 + row(j + 1) * w.2 + row(j + 2) * w.3
    }
}
