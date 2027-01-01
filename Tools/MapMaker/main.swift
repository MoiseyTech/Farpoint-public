import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Paints surveyed landscapes and imagined terrain in five lights.
// Usage: mapmaker <cache folder> <output folder> <width> [mountain ids...] [--trails-only] [--proof]

struct Sky {
    var top, middle, horizon: V3
    var light: V3, elevation: Float, turn: Float
    var ambient: V3
    var haze: V3
    var stars: Float
}

let skies: [Sky] = [
    // Night, under the moon
    Sky(top: V3(0.003, 0.008, 0.045), middle: V3(0.006, 0.022, 0.095), horizon: V3(0.022, 0.085, 0.185),
        light: V3(0.13, 0.23, 0.46), elevation: 34, turn: -14, ambient: V3(0.016, 0.042, 0.115), haze: V3(0.020, 0.060, 0.140), stars: 1),
    // The night fades
    Sky(top: V3(0.004, 0.030, 0.095), middle: V3(0.018, 0.105, 0.215), horizon: V3(0.24, 0.20, 0.30),
        light: V3(0.25, 0.30, 0.50), elevation: 24, turn: -8, ambient: V3(0.034, 0.085, 0.195), haze: V3(0.105, 0.130, 0.235), stars: 0.45),
    // Dawn
    Sky(top: V3(0.006, 0.100, 0.200), middle: V3(0.060, 0.260, 0.370), horizon: V3(0.92, 0.44, 0.34),
        light: V3(1.05, 0.42, 0.33), elevation: 14, turn: 0, ambient: V3(0.055, 0.140, 0.290), haze: V3(0.36, 0.235, 0.290), stars: 0.05),
    // Sunrise
    Sky(top: V3(0.018, 0.170, 0.360), middle: V3(0.140, 0.390, 0.540), horizon: V3(1.05, 0.62, 0.33),
        light: V3(1.75, 0.85, 0.42), elevation: 15, turn: 4, ambient: V3(0.085, 0.180, 0.345), haze: V3(0.52, 0.370, 0.340), stars: 0),
    // Morning at the summit
    Sky(top: V3(0.030, 0.190, 0.500), middle: V3(0.140, 0.420, 0.720), horizon: V3(0.44, 0.68, 0.86),
        light: V3(1.60, 1.34, 1.00), elevation: 27, turn: 8, ambient: V3(0.140, 0.250, 0.440), haze: V3(0.42, 0.56, 0.70), stars: 0),
]

struct Hit { var t: Float = -1, x: Float = 0, y: Float = 0, h: Float = 0, tree: Float = -1, top: Float = 0, thing = Thing.none }

/// Small things people built, seen from far away.
enum Thing { case none, wall, roof, sail, hull }

func paint(_ m: Mountain, cache: URL, output: URL, width: Int) {
    let trailsOnly = CommandLine.arguments.contains("--trails-only")
    let preview = m.wild != nil && width <= 960
    let useTerrain = (m.realm != nil || m.wild != nil || m.gentleApproach) && !m.isVoyage && m.bends.isEmpty
    let clock = Date()
    func log(_ s: String) { print(String(format: "%@ %5.1fs %@", m.id, Date().timeIntervalSince(clock), s)) }
    let heightPx = width * 9 / 16
    func direction(_ compass: Float) -> SIMD2<Float> { SIMD2(sin(compass * .pi / 180), cos(compass * .pi / 180)) }

    // MARK: Ground
    let toCamera = direction(m.from)
    let mid = toCamera * m.distance * 0.42
    let n = m.wild == nil ? 4096 : 3072
    let cell: Float = m.tower == nil ? max(5, m.distance * 2.3 / Float(n)) : 3.2
    let half = Double(Float(n) * cell / 2)
    let farHalf = 90_000.0
    let near: HeightSource, wide: HeightSource
    if let wild = m.wild {
        near = wild
        wide = wild
    } else {
        near = Elevation(lat: m.lat, lon: m.lon, zoom: 13, centerX: Double(mid.x), centerY: Double(mid.y), half: half, cache: cache)
        wide = Elevation(lat: m.lat, lon: m.lon, zoom: 10, centerX: 0, centerY: 0, half: farHalf, cache: cache)
    }
    log("elevation loaded")

    // The tiles can put the highest point a little away from the given coordinates.
    var peak = V3(0, 0, -1e9)
    var closest = Float.infinity
    for j in -60...60 { for i in -60...60 {
        let (x, y) = (Float(i) * 10, Float(j) * 10), h = near.height(x, y)
        if m.isVoyage {
            // The nearest open water to the harbour.
            if h < 2, x * x + y * y < closest { closest = x * x + y * y; peak = V3(x, y, 0) }
        } else if h > peak.z { peak = V3(x, y, h) }
    } }
    precondition(peak.z > -1e8, "no water near the harbour")

    // MARK: The sea and its islands
    let sea = m.isVoyage ? (m.wild?.sea ?? m.realm?.sea ?? seascapes[m.id]) : nil
    let zoom = 1 / tan(m.fov * .pi / 360)
    /// The point on the water under a point of the picture.
    var onWater: (SIMD2<Float>) -> SIMD2<Float> = { _ in SIMD2() }
    var isles = sea?.isles ?? []
    if let sea {
        let eye = V3(peak.x + toCamera.x * m.distance, peak.y + toCamera.y * m.distance, sea.above)
        let look = normalize(V3(peak.x, peak.y, 0) - eye)
        let yaw = atan2(look.x, look.y) - m.shift.x * .pi / 180, pitch = asin(look.z) - m.shift.y * .pi / 180
        let forward = V3(sin(yaw) * cos(pitch), cos(yaw) * cos(pitch), sin(pitch))
        let right = normalize(cross(forward, V3(0, 0, 1))), up = cross(right, forward)
        onWater = { p in
            let d = forward + right * ((p.x * 2 - 1) / zoom) + up * ((1 - p.y * 2) / zoom * 9 / 16)
            let q = eye + d * (eye.z / max(0.01, -d.z))
            return SIMD2(q.x, q.y)
        }
        for i in isles.indices {
            let q = onWater(SIMD2(isles[i].u, isles[i].v)), d = V3(q.x, q.y, 0) - eye
            (isles[i].x, isles[i].y, isles[i].radius) = (q.x, q.y, isles[i].width / zoom * dot(d, forward))
        }
    }


    let base = Grid(n: n, cell: cell, centerX: mid.x, centerY: mid.y)
    let depth = Grid(n: n, cell: cell, centerX: mid.x, centerY: mid.y)
    // Shorelines in the data are often a few metres too high.
    depth.fill { max(-1000, min(m.ceiling, near.height($0, $1)) - 2.5) }
    // Each island only contributes inside its bounding square.
    for isle in isles {
        let reach = isle.radius * (isle.kind == .sand ? 5 : 3.4)
        let left = max(0, Int((isle.x - reach - depth.originX) / cell) - 1)
        let right = min(n, Int((isle.x + reach - depth.originX) / cell) + 2)
        guard left < right else { continue }
        parallel(n) { j in
            let y = depth.y(j)
            guard abs(y - isle.y) < reach else { return }
            for i in left..<right {
                let index = j * n + i
                depth.v[index] = max(depth.v[index], isle.height(depth.x(i), y, away: toCamera))
            }
        }
    }
    // A low, rocky landing extends from the village towards the last point
    // of the voyage. Leave the water in front of the landing navigable.
    if let realm = m.realm, m.isVoyage {
        let across = SIMD2(toCamera.y, -toCamera.x)
        let shore = SIMD2(peak.x, peak.y)
        let radius = m.distance * realm.size * 0.85
        parallel(n) { j in
            let y = depth.y(j)
            guard abs(y - peak.y) < radius * 3 else { return }
            for i in 0..<n {
                let p = SIMD2(depth.x(i), y) - shore
                let along = -(p * toCamera).sum()
                guard along > 16, along < radius * 2.8 else { continue }
                let u = (p * across).sum() / radius, v = along / radius
                guard abs(u) < 1.4 else { continue }
                let grain = fbm(u * 5, v * 6, octaves: 4, seed: realm.weather.seed)
                let bank = 1 - abs(u) - 0.39 * (v - 1) * (v - 1) + (grain - 0.5) * 0.57
                let h = smooth(16, 55, along) * smooth(0, 0.26, bank) * (9 + grain * 26) - 4
                if h > -4 { depth.v[j*n+i] = max(depth.v[j*n+i], h) }
            }
        }
    }
    if m.hasSea {
        // Same grid as depth. Reuse its island samples and clamp the water to sea level.
        parallel(n) { j in
            for i in 0..<n { base.v[j*n+i] = max(0, depth.v[j*n+i]) }
        }
    } else {
        base.fill { near.height($0, $1) }
    }
    if m.rounding > 0 {
        // Some crater rims are torn in the data. Average them, so the edge is whole again.
        base.fill { x, y in
            var (sum, total) = (near.height(x, y) * 2, Float(2))
            for ring in 1...2 { for k in 0..<8 {
                let a = Float(k) * .pi / 4 + Float(ring), r = m.rounding * Float(ring) / 2
                sum += near.height(x + cos(a) * r, y + sin(a) * r); total += 1
            } }
            return sum / total
        }
    }
    if let tower = m.tower {
        // The data turns steep walls into a smooth cone.
        base.fill { x, y in
            let p = tower.moved(x, y)
            return tower.steeper(near.height(p.x, p.y), x, y)
        }
    }
    if m.clearing > 0 {
        // Lowers a hill between the camera and the climb.
        let ex = peak.x + toCamera.x * m.distance, ey = peak.y + toCamera.y * m.distance
        base.fill { x, y in
            let h = near.height(x, y), away = ((x - ex) * (x - ex) + (y - ey) * (y - ey)).squareRoot()
            return h - max(0, h - m.clearing) * smooth(m.distance * 0.7, m.distance * 0.4, away)
        }
    }
    let ground = Grid(n: n, cell: cell, centerX: mid.x, centerY: mid.y)
    // The source has a point every 20-30 m, so rock faces get finer ridges of their own.
    ground.fill { x, y in
        let e: Float = 25
        let gx = (base.at(x + e, y) - base.at(x - e, y)) / (2 * e), gy = (base.at(x, y + e) - base.at(x, y - e)) / (2 * e)
        let steep = smooth(0.35, 1.2, (gx * gx + gy * gy).squareRoot())
        let ridges = 1 - abs(fbm(x / 210, y / 210, octaves: 5, seed: 3) * 2 - 1)
        let around = (base.at(x + 60, y) + base.at(x - 60, y) + base.at(x, y + 60) + base.at(x, y - 60)) / 4
        let sharper = (base.at(x, y) - around) * 0.7 * steep
        return (base.at(x, y) + sharper * m.relief + (ridges - 0.6) * 32 * steep * m.relief) * m.stretch
    }
    let far = Grid(n: 2048, cell: Float(farHalf * 2 / 2048), centerX: 0, centerY: 0)
    far.fill { x, y in (m.hasSea ? max(0, min(m.ceiling, wide.height(x, y))) : wide.height(x, y)) * m.stretch - (x * x + y * y) / 12_742_000 }

    // Brush strokes: noise smeared down the slopes.
    let strokes = Grid(n: n, cell: cell, centerX: mid.x, centerY: mid.y)
    parallel(trailsOnly ? 0 : n) { j in
        for i in 0..<n {
            var (sum, count) = (Float(0), Float(0))
            for way in [Float(1), -1] {
                var (x, y) = (ground.x(i), ground.y(j))
                for _ in 0..<(m.wild == nil ? 22 : (preview ? 3 : 12)) {
                    sum += noise(x / 17, y / 17, 40) * 0.65 + noise(x / 41, y / 41, 41) * 0.35
                    count += 1
                    let e: Float = 14
                    let gx = base.at(x + e, y) - base.at(x - e, y), gy = base.at(x, y + e) - base.at(x, y - e)
                    let length = (gx * gx + gy * gy).squareRoot() + 0.01
                    x += gx / length * 11 * way; y += gy / length * 11 * way
                }
            }
            strokes.v[j * n + i] = clamp((sum / count - 0.5) * 3.8 + 0.5)
        }
    }
    log("ground ready")

    // MARK: Camera
    var top = V3(peak.x, peak.y, peak.z * m.stretch)
    if !m.landmarks.isEmpty && !m.isVoyage {
        // Sharpening can move a crest. Aim at the actual highest vertex around the measured summit.
        top.z = -Float.infinity
        for j in -60...60 { for i in -60...60 {
            let x = ((peak.x - ground.originX) / cell).rounded() + Float(i)
            let y = ((peak.y - ground.originY) / cell).rounded() + Float(j)
            let h = ground.v[Int(y) * n + Int(x)]
            if h > top.z { top = V3(ground.x(Int(x)), ground.y(Int(y)), h) }
        } }
        // On a flat top the goal is the middle, not a corner.
        if let tower = m.tower { top = V3(tower.x, tower.y, ground.at(tower.x, tower.y)) }
        peak = V3(top.x, top.y, top.z / m.stretch)
    }
    var eye = V3(peak.x + toCamera.x * m.distance, peak.y + toCamera.y * m.distance, top.z + (sea?.above ?? m.above))
    eye.z = max(eye.z, ground.at(eye.x, eye.y) + 150)
    let look = normalize(top - eye)
    let yaw = atan2(look.x, look.y) - m.shift.x * .pi / 180, pitch = asin(look.z) - m.shift.y * .pi / 180
    let forward = V3(sin(yaw) * cos(pitch), cos(yaw) * cos(pitch), sin(pitch))
    let right = normalize(cross(forward, V3(0, 0, 1))), up = cross(right, forward)
    func ray(_ px: Float, _ py: Float) -> V3 {
        let u = (px / Float(width) * 2 - 1) / zoom, v = (1 - py / Float(heightPx) * 2) / zoom * 9 / 16
        return normalize(forward + right * u + up * v)
    }
    func project(_ p: V3) -> SIMD3<Float> {
        let d = p - eye, z = dot(d, forward)
        return SIMD3((dot(d, right) / z * zoom + 1) / 2 * Float(width),
                     (1 - dot(d, up) / z * zoom * 16 / 9) / 2 * Float(heightPx), z)
    }
    let pixelAngle = 2 / zoom / Float(width)

    @inline(__always) func surface(_ x: Float, _ y: Float) -> Float { ground.contains(x, y) ? ground.at(x, y) : far.at(x, y) }

    // MARK: What each pixel sees
    let hits = UnsafeMutablePointer<Hit>.allocate(capacity: width * heightPx)
    hits.initialize(repeating: Hit(), count: width * heightPx)
    defer { hits.deallocate() }
    parallel(heightPx) { py in
        for px in 0..<width {
            let d = ray(Float(px) + 0.5, Float(py) + 0.5)
            var t: Float = 60, last: Float = 0
            while t < 110_000 {
                let p = eye + d * t
                if d.z > 0 && p.z > 9500 * m.stretch { break }
                let gap = p.z - surface(p.x, p.y)
                if gap < 0 {
                    var (a, b) = (last, t)
                    for _ in 0..<9 {
                        let c = (a + b) / 2, q = eye + d * c
                        if q.z < surface(q.x, q.y) { b = c } else { a = c }
                    }
                    let q = eye + d * b
                    hits[py * width + px] = Hit(t: b, x: q.x, y: q.y, h: q.z)
                    break
                }
                last = t
                t += max(3 + t * 0.0009, gap * m.stride)
            }
        }
    }
    log("rays done")

    func normal(_ x: Float, _ y: Float, _ e: Float) -> V3 {
        let g = ground.contains(x - e, y - e) && ground.contains(x + e, y + e) ? ground : far
        let e = g === far ? max(e, far.cell) : e
        return normalize(V3(g.at(x - e, y) - g.at(x + e, y), g.at(x, y - e) - g.at(x, y + e), 2 * e))
    }

    /// How much the measured height changes nearby. Lakes come out as nearly zero.
    func flatness(_ x: Float, _ y: Float) -> Float {
        let h = base.at(x, y)
        return max(abs(base.at(x + 45, y) - h), abs(base.at(x - 45, y) - h), abs(base.at(x, y + 45) - h), abs(base.at(x, y - 45) - h))
    }

    // MARK: Trees
    if m.treeline > 0 && m.treeScale > 0 {
        let jungle = m.cover == .jungle
        let gap: Float = jungle ? 19 : 34
        let count = Int(Float(n) * cell / gap)
        for j in 0..<count { for i in 0..<count {
            let x = ground.originX + (Float(i) + hash(i, j, 5)) * gap, y = ground.originY + (Float(j) + hash(i, j, 6)) * gap
            guard ground.contains(x, y) else { continue }
            let h = ground.at(x, y), altitude = h / m.stretch
            let forest = fbm(x / 520, y / 520, octaves: 3, seed: 8)
            guard altitude < m.treeline + (forest - 0.5) * 500, forest > (jungle ? (m.treeScale < 0.45 ? 0.52 : 0.22) : 0.43) + 0.25 * smooth(m.treeline - 500, m.treeline, altitude) else { continue }
            guard normal(x, y, 20).z > (jungle ? 0.50 : 0.62), altitude > 3, flatness(x, y) > 0.3 else { continue }
            let foot = project(V3(x, y, h))
            guard foot.z > 500, foot.x > -20, foot.x < Float(width) + 20, foot.y > -20, foot.y < Float(heightPx) + 60 else { continue }
            let size = (jungle ? 15 + 17 * hash(i, j, 7) * hash(i, j, 11) * 2 : 26 + 26 * hash(i, j, 7)) / foot.z / pixelAngle * m.treeScale
            guard size > 2 else { continue }
            for row in 0..<Int(size) {
                let py = Int(foot.y) - row, part = Float(row) / size
                let jag = 0.75 + 0.5 * abs((part * 4).truncatingRemainder(dividingBy: 1) - 0.5)
                let w = jungle ? size * 0.72 * max(0, 1 - pow(part * 2 - 0.9, 2) / 1.22).squareRoot()
                    : size * 0.25 * (1 - part) * (1.45 - jag * 0.5)
                guard py >= 0, py < heightPx else { continue }
                for px in Int(foot.x - w)...Int(foot.x + w) where px >= 0 && px < width {
                    let o = py * width + px
                    if hits[o].t < 0 || hits[o].t > foot.z - 40 {
                        let side = (Float(px) - foot.x) / max(1, w)
                        hits[o] = Hit(t: foot.z, x: x, y: y, h: h + 8, tree: clamp(0.5 + side * 0.5), top: part)
                    }
                }
            }
        } }
        log("trees planted")
    }

    // MARK: The trail
    func leg(from start: SIMD2<Float>, to end: V3) -> [V3] {
        findRoute(m, ground: ground, depth: depth, peak: end, eye: eye, start: start, normal: normal,
                          visible: { p in
                              let s = project(p)
                              guard s.x > Float(width) * 0.03, s.x < Float(width) * 0.97, s.y > Float(heightPx) * 0.04,
                                    s.y < Float(heightPx) * 0.95 else { return false }
                              let hit = hits[Int(s.y) * width + Int(s.x)]
                              return hit.t < 0 || hit.t > (p - eye).x.magnitude * 0 + (dot(p - eye, p - eye)).squareRoot() - 60
                          })
    }
    var route: [V3] = []
    if useTerrain || !m.bends.isEmpty {
        route = [top] // The entire visible approach is supplied below.
    } else if let sea, !sea.course.isEmpty {
        // From one bend to the next, then all corners rounded together.
        let bends = sea.course.map(onWater) + [SIMD2(top.x, top.y)]
        for (a, b) in zip(bends, bends.dropFirst()) { route += leg(from: a - b, to: V3(b.x, b.y, 0)).dropFirst(route.isEmpty ? 0 : 1) }
        route = evenly(route, count: 400)
        for _ in 0..<(m.landmarks.isEmpty ? 90 : 320) {
            let old = route
            for i in 1..<(route.count - 1) {
                let p = (old[i - 1] + old[i] * 2 + old[i + 1]) / 4
                if depth.at(p.x, p.y) < -2 { route[i] = p }
            }
        }
        // The harbour point can lie behind a beach. The ship stops where the water does.
        if let shore = route.indices.first(where: { $0 > 300 && depth.at(route[$0].x, route[$0].y) > -0.3 }) { route = Array(route[..<shore]) }
    } else {
        route = leg(from: direction(m.start.x) * m.start.y, to: top)
    }
    // A harbour can hide behind an island, so a voyage ends where the ship goes out of sight.
    if m.isVoyage {
        let seen = route.map { p -> Bool in
            let s = project(p)
            guard s.x > 0, s.y > 0, s.x < Float(width), s.y < Float(heightPx) else { return false }
            return hits[Int(s.y) * width + Int(s.x)].t > dot(p - eye, p - eye).squareRoot() - 120
        }
        if let end = (route.count / 2..<route.count - 6).first(where: { i in !seen[i..<(i + 6)].contains(true) }) { route = Array(route[..<end]) }
    }
    // Begin where the trail enters the picture.
    let entry = route.firstIndex { p in
        let s = project(p)
        return s.y < Float(heightPx) * 0.90 && s.x > Float(width) * 0.05 && s.x < Float(width) * 0.95
    } ?? 0
    func sample(_ p: V3) -> [Double] {
        let s = project(p)
        return [Double(s.x) / Double(width), Double(s.y) / Double(heightPx), Double(p.z / m.stretch)]
    }
    var trail = [[Double]]()
    if useTerrain {
        trail = terrainClimb(m, ground: ground, base: base, top: top, eye: eye) { p in
            let s = project(p)
            return V3(s.x / Float(width), s.y / Float(heightPx), s.z)
        }
    } else if !m.bends.isEmpty {
        // Trace the visible side of a ridge. Round the bends, then sample the surface
        // under the line so a foreground spur cannot obscure a leg of the climb.
        var path = m.bends.map { V3($0.x, $0.y, 0) }
        let goal = sample(top)
        if !m.endsBelow { path.append(V3(Float(goal[0]) * 400, Float(goal[1]) * 225, 0)) }
        path = evenly(path, count: 241)
        for _ in 0..<(m.endsBelow ? 60 : 14) {
            let prev = path
            for i in 1..<240 { path[i] = (prev[i-1] + prev[i]*2 + prev[i+1])/4 }
        }
        for i in 0..<(m.endsBelow ? 241 : 240) {
            let x = path[i].x / 400, y = path[i].y / 225
            let hit = hits[Int(y * Float(heightPx)) * width + Int(x * Float(width))]
            precondition(hit.t > 0, "climb leaves the terrain")
            trail.append([Double(x), Double(y), Double(ground.at(hit.x, hit.y) / m.stretch)])
        }
        if !m.endsBelow { trail.append(goal) }
        // The line can pass over a dip that the picture hides. The height should not jump there.
        for _ in 0..<30 {
            let old = trail
            for i in 1..<240 { trail[i][2] = (old[i-1][2] + 2*old[i][2] + old[i+1][2]) / 4 }
        }
    } else {
        trail = evenly(Array(route[entry...]), count: 241).map(sample)
    }
    if !m.landmarks.isEmpty {
        let length = zip(trail, trail.dropFirst()).reduce(0.0) { $0 + hypot($1.1[0]-$1.0[0], ($1.1[1]-$1.0[1])*9/16) }
        log("length \(length), end \(trail.last!)")
    }
    // The data can miss the sharpest tip, so heights are scaled to end at the official one.
    let first = trail[0][2], measured = trail.last![2]
    // A voyage counts the kilometres it has sailed instead.
    let way = route[entry...], sailed = zip(way, way.dropFirst()).reduce(Float(0)) { $0 + dot($1.1 - $1.0, $1.1 - $1.0).squareRoot() } / 1000
    var points = trail.enumerated().map { i, p in
        if m.endsBelow { return [(p[0] * 10000).rounded() / 10000, (p[1] * 10000).rounded() / 10000, p[2].rounded()] }
        if useTerrain {
            // Anchor the measured profile at the named summit without distorting the slopes.
            return [(p[0] * 10000).rounded() / 10000, (p[1] * 10000).rounded() / 10000,
                    (Double(m.height) + p[2] - measured).rounded()]
        }
        return m.isVoyage ? [(p[0] * 10000).rounded() / 10000, (p[1] * 10000).rounded() / 10000, (Double(sailed) * Double(i) / 2.4).rounded() / 100]
            : [(p[0] * 10000).rounded() / 10000, (p[1] * 10000).rounded() / 10000,
         min(Double(m.height), first + (p[2] - first) * (Double(m.height) - first) / (measured - first)).rounded()]
    }
    var landing: Double?
    if !m.ashore.isEmpty {
        // Keep counting kilometres on the ground, from the quay to the top.
        var line = points.map { V3(Float($0[0]) * 400, Float($0[1]) * 225, 0) }, far = points.map { Float($0[2]) }
        var walk = evenly([line.last!] + m.ashore.map { V3($0.x, $0.y, 0) }, count: 200)
        for _ in 0..<12 {
            let old = walk
            for i in 1..<199 { walk[i] = (old[i-1] + old[i]*2 + old[i+1]) / 4 }
        }
        let sea = line.count
        var last: Hit?
        for p in walk.dropFirst() {
            let hit = hits[Int(p.y / 225 * Float(heightPx)) * width + Int(p.x / 400 * Float(width))]
            precondition(hit.t > 0, "the walk leaves the ground")
            // Skip the jump over a hidden valley: no leg counts for more than 150 m.
            far.append(far.last! + (last.map { min(150, hypot(hit.x - $0.x, hit.y - $0.y)) } ?? 0) / 1000 + 0.001)
            line.append(p); last = hit
        }
        var lengths: [Float] = [0]
        for (a, b) in zip(line, line.dropFirst()) { lengths.append(lengths.last! + hypot(b.x - a.x, b.y - a.y)) }
        landing = Double(lengths[sea - 1] / lengths.last!)
        var k = 0
        points = (0...240).map { i in
            let d = lengths.last! * Float(i) / 240
            while k < line.count - 2 && lengths[k + 1] < d { k += 1 }
            let t = clamp((d - lengths[k]) / max(1e-6, lengths[k + 1] - lengths[k])), p = mix(line[k], line[k + 1], t)
            return [(Double(p.x) / 400 * 10000).rounded() / 10000, (Double(p.y) / 225 * 10000).rounded() / 10000, (Double(mix(far[k], far[k + 1], t)) * 100).rounded() / 100]
        }
    }
    if m.isVoyage && !m.landmarks.isEmpty {
        // Check the rounded polyline the app draws, including the space between samples.
        var blocked = 0
        for (a, b) in zip(points, points.dropFirst()) {
            let dx = b[0] - a[0], dy = b[1] - a[1]
            let count = max(1, Int(ceil(hypot(dx * Double(width), dy * Double(heightPx)) * 2)))
            for i in 0...count {
                let t = Double(i) / Double(count)
                let uv = SIMD2(Float(a[0] + t * dx), Float(a[1] + t * dy))
                let q = onWater(uv)
                let pixel = hits[Int(uv.y * Float(heightPx)) * width + Int(uv.x * Float(width))]
                if pixel.h >= 1 || pixel.tree >= 0 || depth.at(q.x, q.y) >= 0 {
                    if blocked == 0 { log("obstruction at \(uv)") }
                    blocked += 1
                }
            }
        }
        let delta = route.last! - top
        log("\(blocked) blocked samples, \(Int(dot(delta, delta).squareRoot())) m from harbour, offset \(delta)")
    }
    var info: [String: Any] = ["id": m.id, "name": m.name, "place": m.place, "isVoyage": m.isVoyage, "trail": points]
    if let landing { info["landing"] = (landing * 1000).rounded() / 1000 }
    if !m.landmarks.isEmpty { info["landmarks"] = m.landmarks }
    try! JSONSerialization.data(withJSONObject: info, options: [.sortedKeys]).write(to: output.appendingPathComponent("\(m.id).json"))
    log("trail has \(points.count) points, from \(points[0][2]) to \(points.last![2])")
    if trailsOnly { return }

    // MARK: Houses and boats
    /// Paints a small upright thing standing at a point, if nothing is in front of it.
    func stand(_ p: V3, width w: Float, height h: Float, _ shape: (Float, Float) -> (Thing, Float)?) {
        let foot = project(p)
        guard foot.z > 300 else { return }
        let across = max(1.2, w / foot.z / pixelAngle), tall = max(1.2, h / foot.z / pixelAngle)
        for row in 0..<max(1, Int(tall)) { for column in 0..<max(1, Int(across)) {
            let px = Int(foot.x - across / 2) + column, py = Int(foot.y) - row
            guard px >= 0, py >= 0, px < width, py < heightPx else { continue }
            let o = py * width + px
            guard hits[o].t < 0 || hits[o].t > foot.z - (hits[o].tree >= 0 ? 170 : 70),
                  let (thing, side) = shape((Float(column) + 0.5) / across, (Float(row) + 0.5) / tall) else { continue }
            hits[o] = Hit(t: foot.z, x: p.x, y: p.y, h: p.z + 6, tree: side, top: Float(row) / tall, thing: thing)
        } }
    }
    var fleet: [(at: SIMD2<Float>, heading: SIMD2<Float>, size: Float)] = []
    if let sea {
        var sites: [V3] = []
        for k in 0..<60_000 where sites.count < sea.houses {
            // Closer together near the harbour.
            let far = sea.spread * pow(hash(k, 1, 101), 1.3), turn = hash(k, 2, 101) * 2 * .pi
            let (x, y) = (peak.x + cos(turn) * far, peak.y + sin(turn) * far)
            guard ground.contains(x, y) else { continue }
            let h = ground.at(x, y), altitude = h / m.stretch
            guard altitude > sea.lowest, altitude < sea.highest, normal(x, y, 20).z > 0.80, flatness(x, y) > 0.3,
                  !sites.contains(where: { abs($0.x - x) < 42 && abs($0.y - y) < 42 }) else { continue }
            sites.append(V3(x, y, h))
        }
        for (k, p) in sites.sorted(by: { dot($0 - eye, $0 - eye) > dot($1 - eye, $1 - eye) }).enumerated() {
            let size = 38 + 20 * hash(k, 3, 101)
            stand(p, width: size, height: size * 0.95) { a, b in
                if b < 0.58 { return (.wall, a < 0.6 ? 0.2 : 0.9) }
                return abs(a - 0.5) < 0.5 - (b - 0.58) * 0.7 ? (.roof, a < 0.6 ? 0.2 : 0.9) : nil
            }
        }
        // Other boats, away from the ship's own course and from the text in the upper left corner.
        for k in 0..<4000 where fleet.count < sea.boats {
            let u = 0.04 + 0.92 * hash(k, 4, 102), v = 0.42 + 0.53 * hash(k, 5, 102), q = onWater(SIMD2(u, v))
            guard !(u < 0.38 && v < 0.46), ground.contains(q.x, q.y), depth.at(q.x, q.y) < -2,
                  [(90, 0), (-90, 0), (0, 90), (0, -90)].allSatisfy({ depth.at(q.x + Float($0.0), q.y + Float($0.1)) < -1 }) else { continue }
            let s = project(V3(q.x, q.y, 0)), seen = hits[min(heightPx - 1, max(0, Int(s.y))) * width + min(width - 1, max(0, Int(s.x)))]
            guard seen.tree < 0, seen.h < 1, abs(seen.t - s.z) < s.z * 0.1,
                  points.allSatisfy({ abs(Float($0[0]) - u) + abs(Float($0[1]) - v) * 0.6 > 0.045 }),
                  fleet.allSatisfy({ let o = project(V3($0.at.x, $0.at.y, 0)); return abs(o.x - s.x) + abs(o.y - s.y) > Float(width) * 0.09 }) else { continue }
            let turn = hash(k, 6, 102) * 2 * .pi
            fleet.append((q, SIMD2(cos(turn), sin(turn)), 34 + 22 * hash(k, 7, 102)))
        }
        for boat in fleet {
            stand(V3(boat.at.x, boat.at.y, 0), width: boat.size * 0.9, height: boat.size) { a, b in
                if b < 0.16 { return abs(a - 0.5) < 0.34 + b ? (.hull, 0.5) : nil }
                if a < 0.52 { return a > 0.10 + (b - 0.16) * 0.48 && b > 0.20 ? (.sail, 0.2) : nil }
                return a > 0.56 && a < 0.92 - (b - 0.16) * 0.52 && b < 0.86 ? (.sail, 0.8) : nil
            }
        }
        log("\(sites.count) houses, \(fleet.count) boats")
    }
    /// The trail of foam behind a boat.
    func wake(_ x: Float, _ y: Float) -> Float {
        var most: Float = 0
        for boat in fleet {
            let d = SIMD2(x, y) - boat.at
            guard abs(d.x) < 420, abs(d.y) < 420 else { continue }
            let behind = -(d * boat.heading).sum(), side = abs(d.x * boat.heading.y - d.y * boat.heading.x)
            guard behind > 0, behind < 230 else { continue }
            most = max(most, smooth(8, 2, abs(side - behind * 0.16)) * (1 - behind / 230) * 0.6, smooth(9, 2, side) * (1 - behind / 230))
        }
        return most
    }

    // Some tiles encode all sea as zero. Approximate distance to land with
    // two passes over the grid so shoals follow the actual shoreline.
    let shoals = sea?.shallows == nil ? nil : Grid(n: n, cell: cell, centerX: mid.x, centerY: mid.y)
    if let grid = shoals {
        for i in 0..<(n*n) { grid.v[i] = depth.v[i] > 0 ? 0 : 500 }
        for d in [1, -1] {
            for j in stride(from: d == 1 ? 1 : n-2, through: d == 1 ? n-2 : 1, by: d) {
                for x in 1..<(n-1) {
                    let i = j*n + (d == 1 ? x : n-1-x)
                    let prev = i - d*n
                    grid.v[i] = min(grid.v[i], min(grid.v[i-d], grid.v[prev]) + cell,
                                    min(grid.v[prev-1], grid.v[prev+1]) + 1.414 * cell)
                }
            }
        }
    }

    // Lay out weather once, behind the nearer terrain. No animation work at runtime.
    let weather = m.wild?.weather ?? m.realm?.weather ?? atmospheres[m.id]
    var air = [V3]()
    if let weather {
        air = Array(repeating: V3(), count: width * heightPx)
        air.withUnsafeMutableBufferPointer { buffer in
            let pixels = buffer.baseAddress!
            parallel(heightPx) { y in
                for x in 0..<width {
                    let index = y * width + x
                    let u = Float(x) / Float(width), v = Float(y) / Float(heightPx)
                    let t = hits[index].t
                    let cloud = weather.cloud(u, v, distance: t < 0 ? 100 : t / m.distance)
                    pixels[index] = V3(cloud.x, cloud.y, weather.birds(u, v))
                }
            }
        }
    }

    // MARK: Light
    for (k, original) in skies.enumerated() {
        if preview && k != 0 && k != 4 && CommandLine.arguments.contains("--proof") { continue }
        let sky = m.wild?.light(original) ?? m.realm?.sky(original) ?? original
        let turn = yaw * 180 / .pi + m.sun + sky.turn, e = sky.elevation * .pi / 180
        let flat = direction(turn), sun = V3(flat.x * cos(e), flat.y * cos(e), sin(e))
        var picture = [V3](repeating: V3(), count: width * heightPx)

        func skyColor(_ d: V3) -> V3 {
            let up = max(0, d.z)
            var c = mix(sky.horizon, sky.middle, smooth(-0.01, 0.095, up))
            c = mix(c, sky.top, smooth(0.04, 0.26, up))
            let glow = max(0, dot(normalize(V3(d.x, d.y, 0)), V3(flat.x, flat.y, 0)))
            return c + sky.horizon * pow(glow, 5) * 0.30 * (1 - smooth(0, 0.16, up))
        }

        picture.withUnsafeMutableBufferPointer { out in
            let out = out.baseAddress!
            parallel(heightPx) { py in
                for px in 0..<width {
                    let d = ray(Float(px) + 0.5, Float(py) + 0.5), hit = hits[py * width + px]
                    guard hit.t > 0 else {
                        var c = skyColor(d)
                        if let realm = m.realm { c += realm.heavens(Float(px)/Float(width), Float(py)/Float(heightPx), light: k) }
                        if let wild = m.wild {
                            c = wild.heavens(c, Float(px)/Float(width), Float(py)/Float(heightPx), k)
                        }
                        let size = max(1, width / 1100), star = hash(px / size, py / size, 77)
                        if star > 0.9988 { c += V3(1.5, 1.7, 2.0) * sky.stars * pow((star - 0.9988) / 0.0012, 3) * smooth(0.0, 0.22, d.z) }
                        out[py * width + px] = c
                        continue
                    }
                    let altitude = hit.h / m.stretch
                    let fine = normal(hit.x, hit.y, max(6, hit.t * pixelAngle * 1.2)), broad = normal(hit.x, hit.y, 40)
                    let isNear = ground.contains(hit.x, hit.y)
                    var stroke = isNear ? strokes.at(hit.x, hit.y) : fbm(hit.x / 300, hit.y / 300, octaves: 3)
                    if m.grain > 0, isNear {
                        let crumbs = clamp((fbm(hit.x / 105, hit.y / 105, octaves: 5, seed: 41) - 0.5) * 2.6 + 0.5)
                        stroke = mix(stroke, crumbs, m.grain * smooth(4200, 1500, hit.t))
                    }
                    let patch = fbm(hit.x / 700, hit.y / 700, octaves: 4, seed: 20)

                    // What the ground is made of
                    let snowNoise = (patch - 0.5) * 700 + (stroke - 0.5) * 260
                    let cold = smooth(m.snowline - 60, m.snowline + 60, altitude + snowNoise + (fine.z - 0.75) * 700)
                    let clings = smooth(0.0, 0.07, mix(fine.z, broad.z, 0.82) - 0.61 + m.cling + (stroke - 0.5) * 0.26)
                    let snow = cold * clings
                    let rock = mix(V3(0.110, 0.108, 0.145), V3(0.33, 0.30, 0.32), smooth(0.25, 0.8, stroke)) * m.rock
                    let grassy = smooth(m.cover == .jungle ? 0.46 : 0.70, m.cover == .jungle ? 0.62 : 0.82, broad.z + (stroke - 0.5) * 0.15) * (1 - smooth(m.treeline, m.treeline + 650, altitude + (patch - 0.5) * 500))
                    let grass = mix(m.soil, m.dry, smooth(0.38, 0.62, patch + (stroke - 0.5) * 0.2))
                    var albedo = mix(mix(rock, grass, m.treeline > 0 ? grassy : 0), V3(0.86, 0.89, 0.95), snow)
                    if let weather, isNear, hit.tree < 0, altitude > 4 {
                        // Broken patches of grass and fine outcrops within the broad brush strokes.
                        let tuft = fbm(hit.x / 52, hit.y / 52, octaves: 3, seed: weather.seed)
                        let meadow = m.treeline > 0 ? grassy * (1 - snow) : 0
                        let fleck = smooth(0.58, 0.82, tuft) * meadow
                        albedo *= 1 + (tuft - 0.5) * (0.38 + 0.46 * meadow) * (1 - snow)
                        albedo += V3(0.095, 0.064, 0.018) * fleck
                    }
                    if let tower = m.tower, hit.tree < 0 { albedo *= tower.shadeOfColumn(hit.x, hit.y, steep: smooth(0.75, 0.5, broad.z)) }
                    var bend = normalize(mix(fine, broad, snow * 0.35))
                    // Flat ground is water: lakes and the sea
                    let dunes = m.wild?.shape == .dune
                    let water = !dunes && hit.tree < 0 && isNear && (altitude < 1 || flatness(hit.x, hit.y) < 0.05)
                        || !isNear && altitude < 1 && hit.t < 90_000 && far.at(hit.x, hit.y) <= 1
                    if hit.thing != .none, let sea {
                        switch hit.thing {
                        case .wall: albedo = V3(0.86, 0.82, 0.74)
                        case .roof: albedo = sea.roof
                        case .sail: albedo = sea.sail
                        default: albedo = V3(0.16, 0.09, 0.06)
                        }
                        bend = normalize(right * (hit.tree * 2 - 1) - forward * 0.8 + V3(0, 0, hit.thing == .roof ? 1 : 0.35))
                    } else if hit.tree < 0, sea != nil, m.cover == .jungle, altitude < 9 {
                        albedo = mix(V3(0.78, 0.68, 0.48), albedo, smooth(4, 9, altitude + (stroke - 0.5) * 3))
                    } else if hit.tree >= 0 {
                        albedo = mix(V3(0.040, 0.075, 0.055), V3(0.085, 0.130, 0.070), hash(Int(hit.x), Int(hit.y), 9))
                        bend = normalize(right * (hit.tree * 2 - 1) + V3(0, 0, 0.8) - forward * 0.4)
                        if m.autumn, hash(Int(hit.x), Int(hit.y), 13) < 0.62 {
                            let kind = hash(Int(hit.x), Int(hit.y), 14)
                            albedo = mix(V3(0.330, 0.085, 0.030), V3(0.480, 0.260, 0.040), kind)
                        }
                        if m.cover == .jungle {
                            // Round crowns in many greens, dark underneath.
                            let kind = hash(Int(hit.x), Int(hit.y), 12)
                            albedo = mix(V3(0.018, 0.075, 0.035), V3(0.120, 0.230, 0.045), kind * kind) * (0.45 + 0.75 * hit.top)
                            bend = normalize(right * (hit.tree * 2 - 1) + V3(0, 0, hit.top * 2 - 0.5) - forward * 0.5 + broad * 0.6)
                        }
                    }

                    if let wild = m.wild {
                        albedo = wild.surface(albedo, hit, altitude, patch, snow)
                    }

                    // Shadow
                    var shade: Float = 1
                    var s: Float = 25 + hit.t * pixelAngle * 3
                    let reach: Float = isNear ? 9000 : 0
                    while s < reach {
                        let q = V3(hit.x, hit.y, hit.h + 4) + sun * s
                        let gap = q.z - surface(q.x, q.y)
                        // Low ripples of sand get a soft edge instead of torn slivers of shadow.
                        if dunes { shade = min(shade, 0.62 + gap / s * 11) } else { shade = min(shade, gap / s * 26) }
                        if shade <= 0 || (gap < 0 && !dunes) { shade = 0; break }
                        s += max(m.stride < 0.38 ? 5 : 12, gap * (m.stride < 0.38 ? m.stride : 0.5))
                    }

                    let facing = dot(bend, sun)
                    // Mostly two tones with a crisp edge, like a brush.
                    // Sand turns away from the sun gradually.
                    let edge = dunes ? smooth(-0.12, 0.34, facing) : smooth(0.02, 0.20, facing + (stroke - 0.5) * 0.16)
                    let lit = edge * smooth(0.1, 0.9, shade)
                    let open = 0.55 + 0.45 * bend.z
                    var c = albedo * (sky.ambient * open * 1.5 + sky.light * lit * (0.45 + 0.6 * max(0, facing)))
                    // Light from the sky behind the ridges
                    c += albedo * sky.horizon * 0.10 * smooth(0.0, 0.8, 1 - bend.z)

                    // Lamps in the windows and on the masts
                    if hit.thing == .wall || hit.thing == .hull {
                        let lamp = hash(Int(hit.x), Int(hit.y), 103) < 0.62 || hit.thing == .hull
                        if lamp { c += V3(1.5, 0.80, 0.28) * [0.75, 0.55, 0.20, 0, 0][k] }
                    }

                    if water {
                        if m.hasSea {
                            // Small waves near, long ones far away, so they never turn into noise.
                            let size = max(14, hit.t * pixelAngle * 7 * Float(width) / 960), long = size * 5
                            func wave(_ x: Float, _ y: Float) -> Float { noise(x / size, y / size / 0.6, 60) + noise(x / long, y / long / 0.5, 61) * 1.6 }
                            let ripple = V3((wave(hit.x + size * 0.3, hit.y) - wave(hit.x - size * 0.3, hit.y)) * 0.2,
                                            (wave(hit.x, hit.y + size * 0.3) - wave(hit.x, hit.y - size * 0.3)) * 0.2, 1)
                            let face = normalize(ripple), back = d - face * (2 * dot(d, face))
                            let mirror = skyColor(normalize(V3(back.x, back.y, abs(back.z) + 0.02)))
                            let glance = 0.05 + 0.95 * pow(1 - clamp(-dot(d, face)), 4)
                            let deep = isNear ? smooth(-1, -22, depth.at(hit.x, hit.y) + (patch - 0.5) * 8) : 1
                            let daylight = sky.ambient * 1.5 + sky.light * 0.55 * max(0.35, shade)
                            var water = mix(m.cover == .jungle ? V3(0.06, 0.42, 0.40) : V3(0.05, 0.24, 0.27), V3(0.010, 0.085, 0.145), deep) * daylight
                            if let shallows = sea?.shallows, let shoals, isNear {
                                let range = 230 + (patch - 0.5) * 210
                                let shoal = smooth(range, 0, shoals.at(hit.x, hit.y))
                                water = mix(water * 0.74, shallows * daylight, shoal)
                                let streak = noise(Float(px) * 380 / Float(width), Float(py) * 960 / Float(width), 81)
                                let sparkle = smooth(0.77, 0.97, streak) * smooth(0.42, 0.70, patch)
                                water += sky.light * (sparkle * 0.23 * shade)
                            }
                            c = mix(water, mirror, clamp(glance * 0.8))
                            c += sky.light * pow(max(0, dot(normalize(back), sun)), 70) * 1.1 * shade
                            if sea != nil, isNear {
                                // Foam along the shore and behind the boats
                                let e: Float = 10, here = depth.at(hit.x, hit.y)
                                let gx = depth.at(hit.x + e, hit.y) - depth.at(hit.x - e, hit.y), gy = depth.at(hit.x, hit.y + e) - depth.at(hit.x, hit.y - e)
                                let slope = (gx * gx + gy * gy).squareRoot() / (2 * e), shore = max(0, -here) / max(0.02, slope)
                                // Not over flats, and not on steps far below the water.
                                let beach = smooth(0.03, 0.08, slope) * smooth(-9, -5, here)
                                let foam = max(smooth(16, 5, shore + (noise(hit.x / 23, hit.y / 23, 104) - 0.5) * 16) * 0.55 * beach, wake(hit.x, hit.y) * 0.6)
                                c = mix(c, V3(0.85, 0.92, 0.95) * daylight, foam)
                            }
                        } else {
                            let mirror = skyColor(normalize(V3(d.x, d.y, 0.10 + abs(d.z) * 0.6)))
                            c = mix(mirror * 0.62, V3(0.02, 0.10, 0.14) * (sky.ambient.y * 4), 0.35)
                        }
                    }

                    if let wild = m.wild {
                        c = wild.glow(c, hit, k, water, patch)
                    }
                    // Air between here and there, and clouds in the valleys
                    let hazeColor = mix(sky.haze, skyColor(V3(d.x, d.y, 0)), smooth(20_000, 80_000, hit.t))
                    c = mix(hazeColor, c, exp(-hit.t / 42_000))
                    let puff = fbm(hit.x / 2600, hit.y / 2600, octaves: 5, seed: 30)
                    let cloudTop = (m.clouds + (puff - 0.5) * 900) * m.stretch
                    let inCloud = smooth(cloudTop + 160, cloudTop - 260, hit.h) * smooth(m.distance * 0.55, m.distance * 1.5, hit.t)
                    let cloudColor = sky.haze * (0.85 + 0.5 * puff) + sky.light * 0.10 * smooth(0.45, 0.7, puff)
                    c = mix(c, cloudColor, inCloud * 0.94)
                    out[py * width + px] = c
                }
            }
        }
        if weather != nil {
            let shadow = sky.haze * 0.86 + sky.ambient * 0.25
            let bright = sky.horizon * 0.79 + sky.light * 0.55
            for i in air.indices where air[i].x > 0 {
                let cloud = shadow * air[i].x + (bright - shadow) * air[i].y
                picture[i] = picture[i] * (1 - air[i].x) + cloud
            }
        }
        m.realm?.landmark(&picture, width: width, height: heightPx, goal: points.last!, sky: sky, light: k, sun: m.sun)
        brush(&picture, width, heightPx)
        // Protect wing tips from the brush filter, even at draft resolution.
        if weather?.flock != nil {
            for i in air.indices where air[i].z > 0 { picture[i] *= 1 - 0.88 * air[i].z }
        }
        save(picture, width, heightPx, to: output.appendingPathComponent("\(m.id)-\(k).heic"))
        log("light \(k) done")
    }
}

/// Kuwahara filter: each pixel takes the calmest of the four squares around it, which leaves
/// flat dabs of colour with sharp edges, like paint.
func brush(_ picture: inout [V3], _ w: Int, _ h: Int) {
    let source = picture, r = max(2, w / 900)
    picture.withUnsafeMutableBufferPointer { out in
        let out = out.baseAddress!
        source.withUnsafeBufferPointer { src in
            let src = src.baseAddress!
            parallel(h) { y in
                for x in 0..<w {
                    var best = V3(), least = Float.infinity
                    for (sx, sy) in [(-1, -1), (1, -1), (-1, 1), (1, 1)] {
                        var (sum, squares, count) = (V3(), V3(), Float(0))
                        for j in 0...r { for i in 0...r {
                            let c = src[min(max(y + j * sy, 0), h - 1) * w + min(max(x + i * sx, 0), w - 1)]
                            sum += c; squares += c * c; count += 1
                        } }
                        let mean = sum / count, spread = (squares / count - mean * mean).sum()
                        if spread < least { least = spread; best = mean }
                    }
                    out[y * w + x] = mix(src[y * w + x], best, 0.8)
                }
            }
        }
    }
}

func save(_ picture: [V3], _ w: Int, _ h: Int, to url: URL) {
    var bytes = [UInt8](repeating: 255, count: w * h * 4)
    for i in 0..<(w * h) {
        for k in 0..<3 {
            // Richer colour, then a film-like curve: deep shadows, soft highlights.
            let grey = dot(picture[i], V3(0.25, 0.65, 0.10))
            let x = max(0, grey + (picture[i][k] - grey) * 1.18) * 0.74
            let mapped = clamp(x * (2.51 * x + 0.03) / (x * (2.43 * x + 0.59) + 0.14))
            let dither = (hash(i, k, 90) - 0.5) / 255
            bytes[i * 4 + k] = UInt8(clamp(pow(mapped, 1 / 2.2) + dither) * 255)
        }
    }
    let context = CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.heic.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(file, context.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.72] as CFDictionary)
    CGImageDestinationFinalize(file)
}

let arguments = CommandLine.arguments
let (cache, output) = (URL(fileURLWithPath: arguments[1]), URL(fileURLWithPath: arguments[2]))
for folder in [cache, output] { try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
setvbuf(stdout, nil, _IOLBF, 0)
let ids = arguments.dropFirst(4).filter { $0 != "--trails-only" && $0 != "--proof" }
for mountain in mountains + realms + wildPlaces + coastalPeaks where ids.isEmpty || ids.contains(mountain.id) {
    paint(mountain, cache: cache, output: output, width: Int(arguments[3])!)
}

for city in cities + worldCities + shoreCities where ids.isEmpty || ids.contains(city.id) {
    CityMap(city).render(width: Int(arguments[3])!, output: output, trailsOnly: arguments.contains("--trails-only"))
}
