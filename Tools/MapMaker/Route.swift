import Foundation

/// Finds a believable way up: gentle where it can be, along ridges, in sight of the camera,
/// and not losing height that was already won.
/// Returns points on the ground, from the start to the summit.
func findRoute(_ m: Mountain, ground: Grid, depth: Grid, peak: V3, eye: V3, start: SIMD2<Float>,
               normal: (Float, Float, Float) -> V3, visible: (V3) -> Bool) -> [V3] {
    let step: Float = 25, n = Int(m.start.y * 2.6 / step)
    let corner = SIMD2(peak.x, peak.y) + start / 2 - SIMD2(repeating: Float(n) * step / 2)
    func spot(_ i: Int, _ j: Int) -> V3 {
        let (x, y) = (corner.x + Float(i) * step, corner.y + Float(j) * step)
        return V3(x, y, ground.at(x, y))
    }
    var cost = [Float](repeating: 0, count: n * n), place = [V3](repeating: V3(), count: n * n)
    for j in 0..<n { for i in 0..<n {
        let p = spot(i, j)
        place[j * n + i] = p
        let around = (ground.at(p.x + 120, p.y) + ground.at(p.x - 120, p.y) + ground.at(p.x, p.y + 120) + ground.at(p.x, p.y - 120)) / 4
        let ridge = clamp((p.z - around) / 45, -1, 1)
        if m.isVoyage {
            // Ships keep to the water, and a little away from the shore.
            let shore = [(0, 0), (150, 0), (-150, 0), (0, 150), (0, -150)].filter { depth.at(p.x + Float($0.0), p.y + Float($0.1)) > -0.5 }.count
            // Uneven water makes the course curve gently.
            let current = 1 + 2.5 * fbm(p.x / 1700, p.y / 1700, octaves: 2, seed: 50)
            cost[j * n + i] = (depth.at(p.x, p.y) > -0.5 ? 400 : current + Float(shore) * 1.5) * (visible(V3(p.x, p.y, 12)) ? 1 : 14)
            continue
        }
        cost[j * n + i] = (1.5 - ridge) * (visible(V3(p.x, p.y, p.z + 12)) ? 1 : 9)
    } }
    func index(_ x: Float, _ y: Float) -> Int {
        let i = min(max(Int(((x - corner.x) / step).rounded()), 0), n - 1), j = min(max(Int(((y - corner.y) / step).rounded()), 0), n - 1)
        return j * n + i
    }
    // The nearest place to the wished start that is water for a ship, or land for a climb.
    let wish = SIMD2(peak.x + start.x, peak.y + start.y)
    func away(_ k: Int) -> Float { let d = SIMD2(place[k].x, place[k].y) - wish; return (d * d).sum() }
    let allowed = m.hasSea ? cost.indices.filter { (depth.at(place[$0].x, place[$0].y) > 0) != m.isVoyage } : []
    let from = allowed.min { away($0) < away($1) } ?? index(wish.x, wish.y), to = index(peak.x, peak.y)

    // Dijkstra with a binary heap
    var best = [Float](repeating: .infinity, count: n * n), previous = [Int](repeating: -1, count: n * n)
    var queue = RouteQueue()
    queue.push((0, from))
    best[from] = 0
    while let (distance, here) = queue.pop() {
        if here == to { break }
        if distance > best[here] { continue }
        let (i, j) = (here % n, here / n)
        for (a, b) in [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1), (2, 1), (1, 2), (-2, 1), (-1, 2), (2, -1), (1, -2), (-2, -1), (-1, -2)] {
            let (x, y) = (i + a, j + b)
            guard x >= 0, y >= 0, x < n, y < n else { continue }
            let next = y * n + x, length = Float(a * a + b * b).squareRoot() * step
            let steep = abs(place[next].z - place[here].z) / length
            let lost = max(0, place[here].z - place[next].z)
            let total = distance + length * (1 + 5 * steep * steep) * (cost[here] + cost[next]) / 2 + 25 * lost
            if total < best[next] { best[next] = total; previous[next] = here; queue.push((total, next)) }
        }
    }
    var way = [peak], k = previous[to]
    while k >= 0 { way.append(place[k]); k = previous[k] }
    way.reverse()

    // Round the corners, because the search moves on a grid.
    for _ in 0..<(m.isVoyage ? 60 : 7) {
        let old = way
        for i in 1..<(way.count - 1) {
            let p = (old[i - 1] + old[i] * 2 + old[i + 1]) / 4
            way[i] = V3(p.x, p.y, m.isVoyage ? 0 : ground.at(p.x, p.y) + 8)
        }
    }
    way[way.count - 1] = peak
    return way
}

func evenly(_ way: [V3], count: Int) -> [V3] {
    var lengths: [Float] = [0]
    for (a, b) in zip(way, way.dropFirst()) { lengths.append(lengths.last! + dot(b - a, b - a).squareRoot()) }
    var i = 0
    return (0..<count).map { q in
        let target = lengths.last! * Float(q) / Float(count - 1)
        while i < way.count - 2, lengths[i + 1] < target { i += 1 }
        return mix(way[i], way[i + 1], clamp((target - lengths[i]) / max(0.001, lengths[i + 1] - lengths[i])))
    }
}

/// Min-heap shared by the land and water searches.
struct RouteQueue {
    private var heap: [(Float, Int)] = []
    mutating func push(_ item: (Float, Int)) {
        heap.append(item)
        var k = heap.count - 1
        while k > 0, heap[(k - 1) / 2].0 > heap[k].0 { heap.swapAt(k, (k - 1) / 2); k = (k - 1) / 2 }
    }
    mutating func pop() -> (Float, Int)? {
        guard !heap.isEmpty else { return nil }
        let first = heap[0], last = heap.removeLast()
        if !heap.isEmpty {
            heap[0] = last
            var k = 0
            while true {
                var small = k
                for c in [2 * k + 1, 2 * k + 2] where c < heap.count && heap[c].0 < heap[small].0 { small = c }
                if small == k { break }
                heap.swapAt(k, small); k = small
            }
        }
        return first
    }
}
