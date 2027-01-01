import Foundation

/// The y positions are fractions of the frame. Depth is relative to the distance
/// to the goal, so a cloud bank can sit behind a ridge or between two ridges.
struct Atmosphere {
    let seed: Int
    let high, low, depth: Float
    let fullness: Float
    let flock: SIMD2<Float>?
    init(_ seed: Int, _ high: Float, _ low: Float, _ depth: Float, _ flock: SIMD2<Float>? = nil, fullness: Float = 0) {
        self.fullness = fullness
        self.seed = seed
        self.high = high
        self.low = low
        self.depth = depth
        self.flock = flock
    }

    /// Density and sunlit edges are shared by all five lights.
    func cloud(_ u: Float, _ v: Float, distance: Float) -> SIMD2<Float> {
        var result = SIMD2<Float>()
        for layer in 0...1 {
            let far = layer == 0
            let z: Float = far ? 2.1 : depth
            let y = (far ? high : low) - v
            guard y > -0.06, y < 0.19, distance > z else { continue }
            let seed = self.seed + layer * 19
            let x = u * (far ? 5 : 3.8)
            let scale: Float = far ? 1 : 0.68
            let height = y / scale + (noise(x, 0, seed) - 0.5) * 0.04
            let warp = fbm(x*6, v*38, octaves: 4, seed: seed+2) - 0.5
            let base = height + warp * 0.038
            let mass = fbm(x, v*6, octaves: 4, seed: seed+9)
            let top = (mass + fullness - 0.41) * 0.35 + warp * 0.071
            let body = smooth(-0.022, 0.014, base) * smooth(-0.015, 0.015, top - height)
            let edge = smooth(-0.058, 0, height - top)
            let light = clamp(0.08 + max(0, height) * 5 + edge * 0.7 + warp * 0.36)
            let overhead: Float = high <= 0.105 ? 0.48 : 1
            let weight = body * smooth(z, z+0.38, distance) * (far ? 0.78 : 0.54) * overhead
            result = SIMD2(mix(result.x, 1, weight), mix(result.y, light, weight))
        }
        return result
    }

    /// A handful of distant birds. Each pair of wings has its own bank and span.
    func birds(_ u: Float, _ v: Float) -> Float {
        guard let flock, abs(u-flock.x) < 0.1, abs(v-flock.y) < 0.065 else { return 0 }
        var mask: Float = 0
        for i in 0..<5 {
            let span = 0.005 + hash(i, seed, 1) * 0.006
            let x = (u - flock.x - Float(i-2) * 0.026) / span
            guard abs(x) < 1 else { continue }
            let y = (flock.y - v + (hash(i, seed, 2)-0.5)*0.054) * 0.5625 / span
            let bank = (hash(i, seed, 3)-0.5)*0.65
            let wing = abs(x) * (0.82 - 0.57*abs(x)) + bank*x
            mask = max(mask, smooth(0.22, 0.025, abs(y-wing)) * smooth(1, 0.55, abs(x)))
        }
        return mask
    }
}

let atmospheres: [String: Atmosphere] = [
    "devilstower": Atmosphere(36, 0.115, 0.201, 1.55, SIMD2(0.80, 0.15)),
    "huayna": Atmosphere(12, 0.12, 0.51, 1.03),
    "stobdearg": Atmosphere(28, 0.19, 0.44, 1.14, SIMD2(0.44, 0.15), fullness: 0.085),
    "batian": Atmosphere(17, 0.205, 0.42, 1.21, fullness: 0.07),
    "vesuvius": Atmosphere(22, 0.12, 0.30, 1.32, SIMD2(0.76, 0.18)),
    "cradle": Atmosphere(86, 0.14, 0.38, 1.12),
    "mutrah": Atmosphere(73, 0.105, 0.26, 1.48, SIMD2(0.81, 0.18)),
    "ladigue": Atmosphere(92, 0.048, 0.166, 1.54, SIMD2(0.39, 0.22)),
    "miyajima": Atmosphere(51, 0.10, 0.255, 1.28),
    "ushuaia": Atmosphere(63, 0.137, 0.29, 1.26, SIMD2(0.72, 0.19)),
]
