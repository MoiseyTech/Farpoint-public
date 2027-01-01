import Foundation

// Search in metres from the summit downhill. Each column is a sight line from
// the camera, so the running horizon reveals slopes hidden by a nearer ridge.
func terrainClimb(_ m: Mountain, ground: Grid, base: Grid, top: V3, eye: V3, project: (V3) -> V3) -> [[Double]] {
    let gradeTarget: Float = m.gentleApproach ? 0.16 : 0.235
    let gradePenalty: Float = m.gentleApproach ? 435 : 235
    let turnPenalty: Float = m.gentleApproach ? 6 : 3.5
    let steps = 800, half = 550, rows = 960, cols = 2 * half + 1
    let step = m.distance / Float(steps)
    let from = steps * cols + half
    let n = cols * rows
    var spot = [V3](repeating: V3(), count: n)
    var cost = [Float](repeating: .infinity, count: n)
    var hidden = [Float](repeating: 0, count: n)
    let dir = (top - eye) / m.distance
    for i in 0..<cols {
        let angle = Float(i - half) / Float(steps)
        let dx = cos(angle)*dir.x + sin(angle)*dir.y
        let dy = cos(angle)*dir.y - sin(angle)*dir.x
        var horizon = -Float.infinity
        for j in 1..<rows {
            let k = j * cols + i, r = Float(j) * step
            let x = eye.x + dx * r, y = eye.y + dy * r
            guard ground.contains(x,y) else { continue }
            let p = k == from ? top : V3(x, y, ground.at(x, y))
            // Vertical clearance to the highest intervening terrain on this ray.
            let mask = max(0, horizon * r + eye.z - p.z)
            horizon = max(horizon, (p.z - eye.z) / r)
            guard j > steps / 5, p.z <= top.z + 0.1 else { continue }
            if (m.hasSea && p.z < 6) || (m.wild != nil && mask > step*0.3) { continue }
            let s = project(p + V3(0,0,mask))
            guard s.x > 0.045, s.x < 0.955, s.y > 0.12, s.y < 0.94 else { continue }
            let e: Float = 22
            let gx = (base.at(x+e,y) - base.at(x-e,y)) / (2*e)
            let gy = (base.at(x,y+e) - base.at(x,y-e)) / (2*e)
            let slope = gx*gx + gy*gy
            let wall = max(0, slope - 0.36)
            cost[k] = 1 + 3*slope + 3*wall*wall + min(65,mask*mask*0.4)
            spot[k] = p
            hidden[k] = mask
        }
    }

    var best = [Float](repeating: .infinity, count: n), previous = [Int](repeating: -1, count: n)
    var trailhead = from, nearest = Float.infinity
    let bearing = m.start.x * .pi / 180
    let target = top + V3(sin(bearing), cos(bearing), 0) * m.start.y
    for k in cost.indices where cost[k].isFinite && hidden[k] == 0 {
        let d: Float
        if m.wild != nil {
            // Fictional valley entrances are selected on the visible, dry slope.
            let s = project(spot[k])
            let dx = s.x - m.start.x, dy = s.y - m.start.y
            d = dx*dx + dy*dy
        } else {
            let delta = spot[k] - target
            d = delta.x*delta.x + delta.y*delta.y
        }
        if d < nearest { nearest = d; trailhead = k }
    }
    guard nearest < 4 * step * step * (m.gentleApproach ? 2500 : 1) else { fatalError("Trailhead must be visible and on the map") }
    var queue = RouteQueue()
    queue.push((0, from))
    best[from] = 0

    // Multiple bearings let the trail traverse a steep slope to a saddle instead
    // of being restricted to compass directions or going up the fall line.
    var moves = [1, -1, cols, -cols, cols+1, cols-1, 1-cols, -1-cols,
                 cols+2, cols-2, 2-cols, -2-cols, 2*cols+1, 2*cols-1, 1-2*cols, -1-2*cols]
    for a in -3...3 {
        for b in -3...3 where max(abs(a), abs(b)) == 3 && (1...2).contains(min(abs(a), abs(b))) {
            moves.append(a * cols + b)
        }
    }
    var nearestReached = Float.infinity
    var alternate = from
    while let (distance, here) = queue.pop() {
        if distance > best[here] { continue }
        if here == trailhead { break }
        if m.wild != nil && hidden[here] == 0 {
            let s = project(spot[here])
            let d = hypot(s.x-m.start.x, s.y-m.start.y)
            if d < nearestReached { nearestReached = d; alternate = here }
        }
        let i = here % cols
        guard i >= 3, i < cols-3, here >= 3*cols, here < n-3*cols else { continue }
        for d in moves {
            let next = here + d
            guard cost[next].isFinite, distance < best[next] else { continue }
            let v = spot[here] - spot[next]
            let run = (v.x*v.x + v.y*v.y).squareRoot()
            let rise = v.z / m.stretch
            // Grade is in unexaggerated metres. A descent during the climb
            // is expensive but a pass between two ridges may require one.
            let grade = abs(rise) / run
            let hard = max(0,grade - gradeTarget)
            let gradeCost = 17*grade*grade + gradePenalty*hard*hard
            var price = (cost[here]+cost[next])*0.5 + gradeCost
            if previous[here] >= 0 {
                let back = spot[previous[here]] - spot[here]
                let turn = 1 - (v.x*back.x + v.y*back.y) / (run * hypot(back.x,back.y))
                price += turnPenalty * turn * step/run
            }
            let total = distance + run * price + 108 * max(0, -rise)
            if total < best[next] {
                previous[next] = here
                best[next] = total
                queue.push((total,next))
            }
        }
    }
    // An inlet or a hidden ridge may separate the preferred entrance from
    // the summit. Keep the start on the same visible stretch of land.
    if m.wild != nil && previous[trailhead] < 0 { trailhead = alternate }
    guard previous[trailhead] >= 0 else { fatalError("No connected trail to summit") }
    // Where a ridge hides the route, trace its visible edge. The elevation
    // readout always comes from the path on the ground, never from this offset.
    var k = trailhead
    var line = [V3]()
    var walk: Float = 0, descent: Float = 0, obscured: Float = 0
    while k >= 0 {
        let p = spot[k], s = project(p + V3(0, 0, hidden[k]))
        line.append(V3(s.x, s.y * 9/16, p.z / m.stretch))
        if previous[k] >= 0 {
            let v = spot[previous[k]] - p
            let length = hypot(v.x, v.y)
            if hidden[k] > step { obscured += length }
            walk += length
            descent += max(0, -v.z / m.stretch)
        }
        k = previous[k]
    }
    print(String(format: "%@  %.0f m on ground, %.0f m gain, %.0f m descent, %.0f m behind ridges",
                 m.id, walk, line.last!.z - line.first!.z, descent, obscured))
    // Seen from the camera, two zigzags can cross although the path on the ground does not.
    func side(_ a: V3, _ b: V3, _ p: V3) -> Float { (b.x-a.x)*(p.y-a.y) - (b.y-a.y)*(p.x-a.x) }
    var j = 3
    while j < line.count {
        if let i = (1..<(j-1)).first(where: { i in
            let a = line[i-1], b = line[i], c = line[j-1], d = line[j]
            return side(a,b,c)*side(a,b,d) < 0 && side(c,d,a)*side(c,d,b) < 0
        }) {
            line.removeSubrange(i..<j)
            j = max(3, i)
        } else { j += 1 }
    }
    // Resample by projected arc length to keep the marker moving steadily.
    // Carry the measured heights through the same interpolation as the positions.
    var lengths: [Float] = [0]
    for (a, b) in zip(line, line.dropFirst()) {
        lengths.append(lengths.last! + hypot(b.x - a.x, b.y - a.y))
    }
    var samples = [V3](), index = 0
    for i in 0...240 {
        let d = lengths.last! * Float(i) / 240
        while index < line.count - 2 && lengths[index + 1] < d { index += 1 }
        let t = clamp((d - lengths[index]) / max(1e-8, lengths[index+1] - lengths[index]))
        samples.append(mix(line[index], line[index+1], t))
    }
    samples[240] = line.last!
    // A loop that was cut out leaves a step in the height. Spread it over the path around it.
    for _ in 0..<16 {
        let old = samples
        for i in 1..<240 { samples[i].z = (old[i-1].z + 2*old[i].z + old[i+1].z) / 4 }
    }
    // Round grid corners very locally. Keep both ends fixed.
    for _ in 0..<3 {
        let old = samples
        for i in 1..<240 { samples[i] = (old[i-1] + 2*old[i] + old[i+1]) / 4 }
    }
    return samples.map { [Double($0.x), Double($0.y * 16/9), Double($0.z)] }
}
