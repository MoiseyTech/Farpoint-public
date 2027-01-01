import Foundation

/// Cities with much open ground between the houses, so the walk stands out.
let airyCities: Set<String> = [
    "azurasteps", "bellwater", "neonarc", "sakuraward", "saffrongate", "eiffel", "tiantan", "himeji",
    "pudong", "chambord", "shiba", "oia", "yamuna", "valdorcia", "goreme", "tileholm", "suncottages",
    "canalbell", "cranehill", "reservoir", "flavian", "midtown", "gaudigold",
]
extension City { var air: Float { airyCities.contains(id) ? 0.8 : 0 } }

typealias XY = SIMD2<Float>
enum Surface: UInt8 { case land, rampart, gate, water, alley, street, bridge, masonry, glass, tree, lamp, boat, arcade }

/// A half-metre relief model. The plan stores both ground and roof heights.
/// The same geometry casts shadows and is projected for every lighting stage.
final class CityMap {
    let city: City
    let air: Float
    private let columns = 3600, rows = 3240
    var z, ground, shade: [Float]
    var paint: [V3]
    var kind: [Surface]
    var route = [V3]()
    private var keepClear = [Int]()
    let stone = V3(0.48, 0.395, 0.29)
    let brass = V3(0.96, 0.52, 0.085)
    let deep = V3(0.038, 0.078, 0.13)

    init(_ city: City) {
        air = city.air
        self.city = city
        let n = rows * columns
        ground = Array(repeating: 0, count: n)
        z = ground
        shade = ground
        kind = Array(repeating: .land, count: n)
        paint = Array(repeating: V3(), count: n)
    }

    func index(_ p: XY) -> Int {
        (Int((p.y * 2).rounded()) + 500) * columns + Int((p.x * 2).rounded()) + columns/2
    }

    func project(_ p: XY, _ height: Float) -> XY {
        let scale = 1 + p.y * 0.00055
        return XY(500 + p.x/scale, 525 - (p.y*city.tilt + height*0.87)/scale)
    }

    private func plan() {
        let c = city
        let step: Float = c.style == .glass ? 43 : 26
        let angle: Float = [-0.38, 0.28, -0.56, 0.48, 0.18][c.seed % 5]
        let cs = cos(angle), sn = sin(angle)
        for j in 0..<rows {
            let y = Float(j) * 0.5 - 250
            for i in 0..<columns {
                let x = Float(i-columns/2) * 0.5, k = j*columns+i
                let n = fbm(x/110, y/110, octaves: 4, seed: c.seed)
                let patch = noise(x/19, y/19, c.seed)
                let bank: Float
                var h: Float
                if let scene = c.scene {
                    (bank,h) = scene.relief(x,y,n,c.road.last!)
                } else if let world = c.world {
                    (bank,h) = world.relief(x,y,n,c.road.last!)
                } else {
                    switch c.style {
                    case .aegean:
                        bank = x + 316 - y*0.34 + 44*sin(y/97) + (n-0.5)*69
                        h = 4 + smooth(0, 420, bank) * (20 + 19*n) + smooth(0,130,bank)*max(0,y)*0.16
                    case .river:
                        bank = abs(x + 181 - 102*sin((y-160)/167)) - 61
                        h = 4 + smooth(0,370,bank) * (11 + 27*n + 0.070*y)
                        h += 22*smooth(490,710,y)*smooth(0,212,x)
                        h = mix(h, 113, smooth(119,22,hypot(x-238,y-700)))
                    case .glass:
                        bank = 490 + (x+206)*0.58 - y + sin(x/87)*46
                        let quay = 11 + 0.052*y + 4*n
                        h = 4 + smooth(0,82,bank) * quay
                        h = mix(h,61,smooth(141,28,hypot(x-223,y-590)))
                    case .garden:
                        let stream = y - 248 - 40*sin((x+240)/103)
                        let lake = hypot((x+435)*0.65, (y-762)*0.84) - 251
                        bank = min(abs(stream)-25, lake + (n-0.5)*116 + 40*sin(x/78))
                        h = 4 + smooth(0,185,bank) * (6+16*n+0.04*y)
                        h += smooth(0,250,stream)*smooth(-120,244,x)*26
                        h = mix(h,83,smooth(122,32,hypot(x-222,y-548)))
                    case .oasis:
                        bank = hypot((x+246)*0.84, (y-338)*1.15) - 172 + 49*(n-0.5)
                        h = 4 + smooth(0,215,bank) * (7 + 26*n + 0.094*max(0,y))
                        h = mix(h,126,smooth(270,70,hypot(x-218,y-737)))
                    }
                    h += smooth(755, 1160, y) * (n*182 + 40*sin(x/155))
                    if c.style == .garden { h *= 0.1 + 0.9*smooth(0,164,bank) }
                    if c.style == .river { h *= 1 - 0.75*smooth(600,1040,y)*smooth(-180,-460,x) }
                    h *= 1 - smooth(1020,1340,y)
                    if c.style == .aegean { h *= smooth(0,58,bank)*0.89+0.11 }
                }
                if bank < 0 {
                    kind[k] = .water
                    paint[k] = mix(c.water * 1.8, c.water * V3(0.36,0.50,0.76), smooth(0, 95, -bank))
                    if c.scene == .abbey {
                        let sand = sin(y/57 + sin(x/136) + n*1.5)
                        paint[k] = mix(paint[k],V3(0.62,0.64,0.63),smooth(0.59,1,sand)*0.62)
                    }
                    continue
                }
                ground[k] = max(2, h)
                z[k] = ground[k]
                if let scene = c.scene {
                    paint[k] = scene.soil(x,y,h,n,patch,c)
                    continue
                }
                let sand = V3(0.62,0.32,0.16) * (0.82+n*0.29)
                let open = air > 0 ? smooth(0.03,-0.03,fbm(x/118,y/96,octaves: 2,seed: c.seed+907)-(0.32+0.3*air)) : 0
                let garden = c.style == .oasis ? mix(c.leaves,sand,smooth(0,65,bank)*(c.world == .agra ? 1-0.75*min(1,air)*smooth(0.25,0.6,n) : 1)) : mix(c.leaves * 0.69, stone, smooth(0.4,0.78,n)*(1-0.8*open)) * (1+0.5*open)
                paint[k] = garden * (0.67+0.55*patch)
                if let world = c.world, world.rural {
                    paint[k] = world.soil(x,y,h,n,patch,c.leaves)
                    continue
                }
                let dx = x - sin(y/114)*22
                let dy = y - 580 - cos(x/125)*21
                let a = (cs*dx+sn*dy)/step - 0.5
                let b = (-sn*dx+cs*dy)/step - 0.5
                let across = abs(a-a.rounded()), along = abs(b-b.rounded())
                let dunes = c.style == .oasis && y > 475+n*162 && x < -80-n*120
                if !dunes && open < 0.5 && air < 0.6 && min(across,along) < 0.115 {
                    paint[k] = stone * (0.69+0.41*patch)
                    kind[k] = .alley
                }
            }
        }
    }

    // Stamp local geometry into the plan, rotating each block around its own centre.
    func plot(_ p: XY, _ w: Float, _ d: Float, _ angle: Float = 0,
                      _ body: (Int, Float, Float) -> Void) {
        let cs = cos(angle), sn = sin(angle)
        let midX = Int((p.x*2).rounded()) + columns/2, midY = Int((p.y*2).rounded()) + 500
        let a = Int(abs(cs)*w + abs(sn)*d)+1, b = Int(abs(cs)*d + abs(sn)*w)+1
        for j in -b...b where midY+j >= 0 && midY+j < rows {
            let row = (midY+j)*columns + midX
            for i in -a...a where midX+i >= 0 && midX+i < columns {
                let u = (Float(i)*cs + Float(j)*sn)/w
                let v = (Float(j)*cs - Float(i)*sn)/d
                if abs(u) <= 1 && abs(v) <= 1 { body(row+i,u,v) }
            }
        }
    }

    // Both the road builder and the timer follow this centreline. Subdivide the
    // bends before measuring distance. A crossing stays at deck level over water.
    private func streets() {
        for p in city.road {
            guard abs(p.x) < 720, p.y > -80, p.y < 1200 else { fatalError("Street outside the plan") }
        }
        var bends = city.road.map { V3($0.x,$0.y,0) }
        for _ in 0..<3 {
            var next = [bends[0]]
            for (a,b) in zip(bends,bends.dropFirst()) {
                next += [mix(a,b,0.2),mix(a,b,0.8)]
            }
            bends = next + [bends.last!]
        }
        let road = evenly(bends, count: 1201)
        for pt in road {
            let p = XY(pt.x,pt.y), k = index(p)
            var lift: Float = 0
            if city.scene == .canal || city.scene == .opal {
                let center = city.scene == .canal ? XY(36,352) : XY(78,578)
                let rise = smooth(99,0,hypot(p.x-center.x,p.y-center.y))
                lift = rise*(city.scene == .canal ? 9 : 20)
            }
            let deck = max(4,ground[k]) + 0.45 + lift
            route.append(V3(pt.x, pt.y, deck))
            plot(p, 14, 14) { i,u,v in
                let r = u*u+v*v
                guard r <= 1 else { return }
                let wet = kind[i] == .water || kind[i] == .bridge
                let surface = wet ? max(4,deck) : max(4,ground[i]) + 0.45 + lift
                z[i] = surface
                kind[i] = wet ? .bridge : .street
                if wet && city.scene == .canal {
                    paint[i] = V3(0.97,0.93,0.82)
                } else if let world = city.world, world.rural {
                    paint[i] = world.path * (r < 0.56 ? 1 : 0.72)
                } else if city.style == .glass {
                    paint[i] = r < 0.56 ? V3(0.12,0.14,0.20) : V3(0.19,0.23,0.26)
                } else if r < 0.55 || paint[i] != stone {
                    paint[i] = r < 0.55 ? stone : stone*0.69
                }
            }
        }
        if city.world == nil && city.scene == nil { legacyCrossings() }
    }

    private func legacyCrossings() {
        if city.style == .river {
            for sign: Float in [-1,1] {
                for i in -3...3 {
                    let p = XY(-105+Float(i)*19,300+sign*6)
                    block(p,3,2.5,0,6.8,stone)
                    round(p,1.35,7.2,1.8,brass,.lamp)
                }
            }
            for y: Float in [85, 660, 936] {
                let x = -181 + 102*sin((y-160)/167)
                plot(XY(x,y), 165, 11) { k,_,v in
                    z[k] = max(ground[k],4.5) + (abs(v)>0.84 ? 1.6 : 0)
                    kind[k] = .bridge
                    paint[k] = stone
                }
            }
        }
        if city.style == .glass {
            // The waterfront railway crosses the inlet on pairs of piers.
            for x in -830...210 {
                let y = 766 - Float(x+510)*0.14
                let p = XY(Float(x),y)
                if ground[index(p)] > 13 { continue }
                block(p,2,13,-0.14,13,deep,0,.gate)
                for side: Float in [-5,5] {
                    if x % 9 == 0 { round(p+XY(0,side),0.92,14.2,1,brass,.lamp) }
                }
                if x % 54 == 0 { block(p,4,5,0,17,stone,0,.boat) }
                for tower in [-398,-155] {
                    let delta = abs(Float(x-tower))
                    if delta < 4 { block(p,2,14,-0.14,78-delta*2,stone,0,.boat) }
                    if delta > 4 && delta < 110 && x % 12 == 0 {
                        let height = 14 + 56*pow(1-delta/110,2)
                        block(p,1,2,0,height,stone,0,.boat)
                        round(p,1,height,1,brass,.lamp)
                    }
                }
            }
        }
        if city.style == .garden {
            for x: Float in [-493, 117, 366, 557] {
                let y = 248+40*sin((x+240)/103)
                plot(XY(x,y),11,74,0) { k,u,v in
                    kind[k] = .bridge
                    paint[k] = V3(0.71,0.088,0.03)
                    z[k] = 4.4 + 3*(1-v*v) + (abs(u)>0.76 ? 1.8 : 0)
                }
            }
            for side: Float in [-6,6] {
                block(XY(-224+side,252),1.45,66,0,6.1,V3(0.91,0.073,0.024))
            }
        }
        if city.style == .oasis {
            // The ring wall has an open arch wherever the avenue enters the old town.
            for i in 0..<1680 {
                let angle = Float(i) * 2 * Float.pi / 1680
                let p = XY(208,558) + 305*XY(cos(angle),sin(angle))
                let k = index(p)
                guard kind[k] != .street && kind[k] != .water else { continue }
                let h = ground[k] + 24
                plot(p,9,9) { j,u,v in
                    guard kind[j] != .street && u*u+v*v <= 1 else { return }
                    z[j] = max(z[j],h + (i%7<3 ? 1.2 : 0))
                    kind[j] = .rampart
                    paint[j] = city.wall
                }
                if i%42 == 0 && route.allSatisfy({hypot(p.x-$0.x,p.y-$0.y)>20}) {
                    round(p,11,h+10,1,stone,.rampart)
                    round(p,8,h+12,6,city.roof)
                }
            }
        }
    }

    private func reserveView() {
        // Exclude vertical objects which would obscure the route in projection.
        // Keep the margins free of trunks and balconies too.
        keepClear = Array(repeating: 0, count: 1000 * 570)
        for v in route {
            let s = project(XY(v.x,v.y),v.z)
            guard s.x > 25, s.x < 975, s.y > 15, s.y < 550 else { fatalError("Street outside the view") }
            for j in Int(s.y)-2...Int(s.y)+2 {
                for i in Int(s.x)-2...Int(s.x)+2 { keepClear[j*1000+i] = 1 }
            }
        }
        for j in 1..<570 {
            for i in 1..<1000 {
                let k = j*1000+i
                keepClear[k] += keepClear[k-1] + keepClear[k-1000] - keepClear[k-1001]
            }
        }
    }

    func clear(_ p: XY, _ r: Float, _ height: Float) -> Bool {
        let base = ground[index(p)]
        let a = project(p-XY(r,r),base), b = project(p+XY(r,r),base+height)
        func sum(_ x: Float, _ y: Float) -> Int {
            keepClear[min(569,max(0,Int(y)))*1000+min(999,max(0,Int(x)))]
        }
        return sum(b.x,a.y)-sum(a.x,a.y)-sum(b.x,b.y)+sum(a.x,b.y) == 0
    }

    func block(_ p: XY, _ w: Float, _ d: Float, _ angle: Float,
                       _ top: Float, _ roof: V3, _ pitch: Float = 0, _ material: Surface = .masonry) {
        plot(p,w,d,angle) { k,u,v in
            let rise = max(0, min(1-abs(v), (1-abs(u))*w/d))
            let h = top + rise*pitch
            guard h > z[k] else { return }
            z[k] = h
            kind[k] = material
            let edge = max(abs(u),abs(v))
            let side: Float = pitch > 0 ? (v < 0 ? 0.72 : 1.08) : 1
            paint[k] = roof * (edge > 0.91 ? 1.32 : side)
        }
    }

    func round(_ p: XY, _ radius: Float, _ top: Float, _ rise: Float, _ color: V3,
                       _ material: Surface = .masonry, cone: Bool = false) {
        plot(p,2*radius,2*radius) { k,u,v in
            let r = u*u+v*v
            guard r < 1 else { return }
            let h = top + rise * (cone ? 1-r.squareRoot() : (1-r).squareRoot())
            guard h > z[k] else { return }
            z[k] = h
            kind[k] = material
            paint[k] = color * (0.88 - u * 0.25 - v * 0.07)
        }
    }

    func tree(_ p: XY, _ r: Float, _ seed: Int) {
        let k = index(p)
        guard (kind[k] == .land || kind[k] == .alley), clear(p, r+1, r*3.2) else { return }
        let trunk = ground[k] + r
        let slim = city.style == .aegean && hash(seed,8) < 0.39
        var color = city.leaves * (0.5 + hash(seed,19))
        if city.world != .inca && city.style == .aegean && hash(seed,16) > 0.91 { color = V3(0.61,0.052,0.21) }
        if city.scene == nil && city.style == .river && hash(seed,22) > 0.64 {
            color = mix(V3(0.52,0.09,0.022),brass,hash(seed,31))
        }
        if city.style == .garden && (city.world == nil || city.world == .himeji) && hash(seed,13) < 0.31 {
            color = mix(V3(0.98,0.38,0.49),V3(0.93,0.68,0.61),hash(seed,11))
        }
        let w = slim ? r*0.43 : r
        plot(p,2*w,2*w) { i,u,v in
            let a = u*u+v*v, t = noise(u*3,v*3,seed)
            guard a < 0.8+0.38*t, kind[i] == .land || kind[i] == .tree || kind[i] == .alley else { return }
            let h = trunk + (slim ? 2.65 : 1.12)*r*sqrt(max(0,1-a)) + (t-0.5)*r*0.51
            if h > z[i] {
                z[i] = h
                paint[i] = color * (0.68+t*0.74-a*0.4)
                kind[i] = .tree
            }
        }
    }

    private func district() {
        let c = city
        let step: Float = c.style == .glass ? 43 : 26
        let angle: Float = [-0.38, 0.28, -0.56, 0.48, 0.18][c.seed % 5]
        let a = XY(cos(angle),sin(angle)), b = XY(-a.y,a.x)
        let goal = c.road.last!
        for j in -46...46 { for i in -46...46 {
            let t = hash(i,j,c.seed)
            let center = XY(0,580) + a*(Float(i)*step) + b*(Float(j)*step)
            let turn = angle + (noise(center.x/190,center.y/210,c.seed)-0.5)*0.72
            let p = center + XY(sin(center.y/114)*22,cos(center.x/125)*21) + XY(t-0.5,hash(j,i)-0.5)*6
            guard abs(p.x)<804, p.y > -205, p.y < 1280 else { continue }
            let k = index(p)
            guard kind[k] == .land || kind[k] == .alley else { continue }
            let location = project(p,ground[k])
            let density = fbm(p.x/152,p.y/146,octaves: 3,seed: c.seed+31)
            let calm = location.x < 380 && location.y < 210
            let radius = hypot(p.x-goal.x,p.y-goal.y-46)
            guard radius > 88 else { continue }
            // Open ground in whole patches, so the houses that stay still read as quarters.
            let patch = fbm(p.x/118,p.y/96,octaves: 2,seed: c.seed+907)
            if air > 0 && (patch < 0.32+0.3*air || hash(i,j,c.seed+911) < 0.34*air) {
                if hash(i,j,c.seed+917) < 0.16 { tree(p,4.5,i*333+j) }
                continue
            }
            if let world = c.world, world.rural {
                if !world.settled(p,t,density) { continue }
            }
            if c.world == .agra && abs(p.x-212)<113 && p.y>180 && p.y<850 {
                tree(p,5,i*333+j)
                continue
            }
            let riverside = c.style == .river && (abs(p.x + 181 - 102*sin((p.y-160)/167)) < 95 || density < 0.418)
            let central = c.style == .glass && hypot(p.x+47,p.y-219) < 122
            let gardens = c.style == .garden && (density < 0.476 || abs(p.y-248-40*sin((p.x+240)/103)) < 62)
            if c.style == .oasis && c.world == nil {
                if p.y > 487 + 288*t && p.x < -54 - 248*t { continue }
                if abs(hypot(p.x-208,p.y-558)-305) < 28 { continue }
            }
            let park = gardens || central || riverside || density < 0.376 || (calm && t < 0.7) || t < 0.095 || p.y > 1050 + t*195
            if park {
                if c.style == .oasis && t > 0.57 { continue }
                for n in 0...4 {
                    tree(p + XY(hash(i,j,n)-0.5,hash(j,i,n+10)-0.5)*step, 3+6*hash(i,n,j), i*45+j+n)
                }
                continue
            }
            let w = step * (0.49+0.35*hash(i,j,25))
            let d = step * (0.46+0.36*hash(j,i,1))
            var h = 8 + hash(i,j,44)*13
            if c.style == .glass {
                h = 17 + pow(hash(i,j,44),2)*110*smooth(0.24,0.68,density)
            }
            if c.style == .garden { h *= 0.74 }
            if calm { h *= 0.46 }
            let r = hypot(w,d)*0.51
            guard [XY(r,0), XY(-r,0), XY(0,r), XY(0,-r)].allSatisfy({
                let tile = kind[index(p+$0)]
                return tile == .land || tile == .alley || tile == .tree
            }),
                  clear(p,r,h+10) else {
                tree(p,5,i*109+j)
                continue
            }
            let pad = ground[k] + h
            if t > 0.94 && c.style == .aegean {
                block(p,w*0.84,d*0.72,turn,pad+11,c.wall)
                round(p,w*0.31,pad+12,w*0.44,c.roof)
                continue
            }
            var roof = c.roof * (0.70+0.68*hash(j,i,440))
            if c.style == .river {
                roof *= 0.58+0.52*hash(i,j,441)
                if t < 0.41 { roof = V3(0.087,0.16,0.23) }
                if t > 0.974 && (c.world != .loire || clear(p,r,h+17+w*1.25)) {
                    block(p,w*0.76,d*0.72,turn,pad+16,c.wall)
                    round(p,w*0.52,pad+16,w*1.25,V3(0.045,0.25,0.24),cone:true)
                    continue
                }
            }
            switch c.style {
            case .aegean, .oasis:
                let white = c.wall * (0.63 + hash(i,j,88)*0.53)
                block(p,w,d,turn,pad,white)
                if t < 0.26 {
                    round(p,w*0.31,pad+1,w*0.29,roof)
                } else if t < 0.74 {
                    block(p+a*(w*0.11),w*0.54,d*0.6,turn,pad+4,white*0.91)
                }
            case .glass:
                block(p,w,d,turn,pad,roof,0,.glass)
                block(p,w*0.77,d*0.68,turn,pad+4,deep,0,.glass)
                if t > 0.62 { block(p,1.4,1.4,0,pad+14,brass,0,.glass) }
                if h > 50 && t > 0.32 {
                    let q = p + XY(-sin(turn),cos(turn))*(0.5-d*0.5)
                    let strip = t > 0.67 ? V3(0.25,0.84,1) : V3(1,0.12,0.52)
                    block(q,w,1.5,turn,pad+0.48,strip,0,.lamp)
                }
            case .river, .garden:
                block(p,w,d,turn,pad,roof,0.34*d)
                if t > 0.65 { block(p+a*3,2.4,2.2,turn,pad+d*0.37,deep) }
            }
            if t < 0.48 { tree(p+a*(w*0.61)+b*(d*0.43),4.2,i*317+j) }
        } }
        // Small groves fill irregular lots between the shoreline and residential blocks.
        for i in 0..<(c.world?.trees ?? 7600) {
            let p = XY(hash(i,1,c.seed)*1550-775, hash(i,2,c.seed)*1220-64)
            if let world = c.world, world.rural && !world.grove(p,i,c.seed) { continue }
            if c.style == .oasis && (p.y>585 && p.x < -155 || i%3 != 0) { continue }
            if air > 0 && (hash(i,31,c.seed) < 0.45+0.4*air || noise(p.x/70,p.y/80,c.seed+5) < 0.3+0.25*air) { continue }
            if hypot(p.x-goal.x,p.y-goal.y-44)>85 { tree(p,2.2+4.1*hash(i,3),i) }
        }
    }

    private func waterfront() {
        for i in 0..<(city.scene?.boats ?? 125) {
            let p = XY(hash(i,2,city.seed)*1190-595, hash(i,3,city.seed)*965)
            guard kind[index(p)] == .water, clear(p,12,18),
                  kind[index(p+XY(0,14))] == .water, kind[index(p-XY(0,14))] == .water else { continue }
            let w = 3 + 5*hash(i,15)
            let turn = hash(i,5)*3
            block(p,2.1*w,w*0.62,turn,1.8,V3(0.91,0.81,0.59),0,.boat)
            if i%3 != 0 {
                block(p,0.9,0.9,0,w*2.2,stone,0,.boat)
                for j in 1...12 {
                    let t = Float(j)/12
                    block(p+XY(t*w*0.44,0),0.9,1.2,0,3+w*1.65*(1-t),V3(0.97,0.92,0.86),0,.boat)
                }
            }
        }
        if let world = city.world { details(world) }
        for i in stride(from: 8, to: route.count-8, by: city.world?.rural == true ? 42 : (city.style == .glass ? 10 : 20)) {
            let pt = route[i], v = normalize(route[i+4]-route[i-4])
            let p = XY(pt.x,pt.y), side = XY(-v.y,v.x)
            for sign: Float in [-1,1] {
                let q = p+side*sign*7
                let h = z[index(q)]
                block(q,1.1,1.1,0,h+3.5,deep)
                round(q,1.2,h+3.6,1,brass,.lamp)
            }
        }
    }

    private func monument() {
        let gate = city.road.last!, p = gate + XY(0,46)
        let h = route.last!.z
        let white = V3(0.98,0.91,0.77)
        if let scene = city.scene {
            shoreGoal(scene,gate,h)
            return
        }
        // The front step sits at the end of the pedestrian street.
        round(p,65,h+1,0.5,stone,.street)
        let floor = max(h,ground[index(p)]) + 6
        if let world = city.world {
            landmark(world,p,floor)
            return
        }
        switch city.style {
        case .aegean:
            block(p,98,77,0,floor+24,white)
            block(p,42,74,0,floor+37,white)
            round(p,28,floor+52,26,city.roof)
            round(p,3,floor+81,3,brass)
            for sign: Float in [-1,1] {
                let q = p+XY(sign*41,-23)
                block(q,19,20,0,floor+42,white)
                round(q,10,floor+44,11,city.roof)
                round(q,1.4,floor+56,2,brass)
            }
            for i in -3...3 { block(p+XY(Float(i)*8,-40),3,7,0,floor+26,white) }
            block(p+XY(0,-41),55,9,0,floor+28,city.roof,3)
            block(p+XY(0,-45),10,2,0,floor+12,deep,2,.gate)
        case .river:
            let copper = V3(0.032,0.235,0.209)
            block(p,69,90,0,floor+29,copper,27)
            block(p+XY(0,6),112,32,0,floor+32,copper,17)
            for sign: Float in [-1,1] {
                let q = p+XY(31*sign,-29)
                block(q,25,25,0,floor+68,stone)
                block(q,28,28,0,floor+70,copper)
                round(q,13,floor+79,57,copper,cone:true)
                round(q,1.9,floor+137,4,brass)
                for side: Float in [-1,1] {
                    let t = q+XY(10*side,-10)
                    round(t,3.4,floor+73,10,copper,cone:true)
                }
            }
            block(gate+XY(0,4),14,8,0,floor+15,deep,3,.gate)
        case .glass:
            let neon = V3(0.12,0.88,1)
            block(p,112,77,0.16,floor+17,deep,0,.glass)
            for i in 0...5 {
                let t = Float(i), w = 73-t*9
                let q = p + XY(2*t,0), height = floor + 50 + 31*t
                block(q,w,w,0.16+t*0.055,height,city.roof,0,.glass)
                block(q,w+0.2,2,0.16+t*0.055,height+1,neon,0,.lamp)
                round(q,w*0.4,height+1.5,1,neon,.lamp)
            }
            block(p+XY(10,0),3,3,0,floor+244,neon,0,.glass)
            round(p+XY(10,0),1.9,floor+244,2,brass,.lamp)
            block(gate+XY(0,5),31,10,0,h+11,neon,0,.gate)
        case .garden:
            let lacquer = V3(0.86,0.12,0.029)
            block(p,108,82,0,floor+6,stone)
            for level in 0..<7 {
                let r = Float(7-level)*4.6+14
                let h = floor+Float(level)*20+13
                block(p,1.15*r,r,0,h,lacquer)
                plot(p,r*2.18,r*1.92) { k,a,b in
                    let edge = max(abs(a),abs(b))
                    let curve = 7*pow(abs(a*b),3)
                    z[k] = h + 17*(1-edge) + curve
                    paint[k] = edge > 0.98 ? brass : city.roof*(0.65+0.2*edge)
                    kind[k] = .masonry
                }
            }
            round(p,2.3,floor+151,17,brass,cone:true)
            for sign: Float in [-1,1] {
                let q = gate+XY(sign*12,1)
                block(q,3.3,3.3,0,h+18,lacquer)
                round(q,2.5,h+17,2,brass,.lamp)
            }
        case .oasis:
            let ivory = V3(0.94,0.76,0.46)
            block(p,139,82,0,floor+28,ivory)
            block(p,79,81,0,floor+46,ivory)
            round(p,36,floor+61,36,brass)
            round(p,2.4,floor+100,10,city.roof,cone:true)
            for sign: Float in [-1,1] {
                let q = p+XY(66*sign,-30)
                round(q,11,floor+73,2,ivory)
                round(q,13,floor+78,1,city.roof)
                round(q,8,floor+90,13,brass)
                round(p+XY(44*sign,-9),17,floor+38,14,city.roof)
            }
            block(gate+XY(0,6),34,8,0,floor+34,city.roof)
            block(gate+XY(0,3),16,5,0,floor+22,deep,3,.gate)
        }
    }


    private func shadow(_ sky: Sky) {
        // Sweep along the sun direction, carrying the height of the light's horizon.
        let slope = tan(sky.elevation * .pi/180) * 0.55
        for j in 1..<rows {
            var h: Float = -1000
            for i in 1..<columns {
                let k = j*columns+i
                h = max(z[k], mix(h,shade[k-columns-1],0.42)-slope)
                shade[k] = h
            }
        }
    }

    private func skyline(_ x: Float, _ y: Float, _ sky: Sky, _ light: Int) -> V3 {
        let u = x/1000, v = y/562.5
        let haze = sky.haze * city.sky
        var color = mix(sky.middle * city.sky, sky.horizon, smooth(-0.06,0.29,v))
        let e = hash(Int(x),Int(y),city.seed)
        if e > 0.9982 { color += V3(0.72,0.92,1.1)*sky.stars }
        let puff = fbm(u*8,v*21,octaves:4,seed:city.seed)
        color = mix(color,sky.horizon + sky.light*0.34,smooth(0.54,0.81,puff)*0.63)
        if city.scene == .abbey { return mix(color,mix(haze,sky.horizon,0.21),smooth(0.08,0.282,v)) }
        for layer in 0...2 {
            let t = Float(layer)
            let edge = fbm(u*6+t*14,3,octaves:6,seed:city.seed+layer)
            if v > 0.25+t*0.056-0.23*edge {
                color = mix(haze, sky.ambient * city.sky,0.19+t*0.29) * (0.88+0.28*puff)
            }
        }
        return color
    }

    private func picture(_ width: Int, light: Int) -> [V3] {
        let sky = skies[light], height = width*9/16
        shadow(sky)
        let ambient = sky.ambient * city.sky, sunlight = sky.light
        let night: Float = [1,0.78,0.29,0.12,0.02][light]
        let lamps = V3(1,0.46,0.105)
        var image = [V3](repeating: V3(), count: width*height)
        let scale = Float(width)/1000
        image.withUnsafeMutableBufferPointer { buffer in
            let out = buffer.baseAddress!
            parallel(width) { [self] px in
                let x = (Float(px)+0.5)/scale
                var limit = height
                for j in 4..<(rows-4) {
                    let y = Float(j)*0.5-250
                    let depth = 1+y*0.00055
                    let worldX = (x-500)*depth
                    let i = Int(worldX*2)+columns/2
                    guard i >= 4 && i < columns-4 else { continue }
                    let k = j*columns+i, h = z[k]
                    let top = 525 - (city.tilt*y+0.87*h)/depth
                    let row = max(0,Int(top*scale))
                    if row >= limit { continue }
                    let surface = kind[k], wet = surface == .water
                    let gx = clamp(z[k-2]-z[k+2],-2,2)
                    let gy = clamp(z[k-2*columns]-z[k+2*columns],-2,2)
                    let normal = normalize(V3(gx,gy,2))
                    let side = clamp(0.58-normal.x*0.77-normal.y*0.4,0.09,1)
                    let lit = smooth(2.7,0,shade[k]-h)
                    let mist = smooth(240,1480,y)
                    let air = city.scene?.fjord == true && city.scene != .opal ? 0.02+mist*0.34 : clamp(0.017 + mist*(city.world == .empire ? 0.28 : 0.58) + smooth(1000,1360,y)*0.44)
                    let haze = mix(sky.haze*city.sky,sky.horizon,0.21)
                    let grain = hash(i,j,city.seed)
                    var c = paint[k] * (ambient*0.88 + sunlight*(lit*side)) * (0.78+grain*0.36)
                    if wet {
                        let ripples = noise(worldX/13,y/1.8,city.seed)
                        c = paint[k] * (ambient*1.7+sunlight*(0.35+0.31*ripples)*lit)
                        c += sky.horizon * (0.14+ripples*0.15)
                        if city.scene == .canal { c *= V3(0.46,0.74,0.66) }
                        if let scene = city.scene, scene.fishing && scene != .opal {
                            c *= scene == .tile ? V3(0.22,0.64,0.51) : V3(0.41,0.54,0.67)
                        }
                        c += sunlight * (smooth(0.79,0.98,ripples)*0.54)
                    } else if surface == .lamp {
                        c += lamps * (night*(city.scene == .lantern ? 9 : 3.6))
                    } else if surface == .street || surface == .bridge {
                        c += lamps * (night*0.038)
                    }
                    if surface == .lamp && city.style == .glass {
                        c = paint[k] * (night*2.3+0.41)
                    }
                    if city.style == .glass && surface == .street {
                        c += V3(0.32,0.62,1.0) * (0.082*night)
                    }
                    let ledge = max(1,Int(scale*0.6))
                    for py in row..<limit {
                        let drop = Float(py-row)/scale * depth / 0.87
                        var pixel = c
                        if py-row >= ledge && !wet {
                            let curtain = surface == .glass || (surface == .lamp && city.style == .glass && h-ground[k] > 20)
                            let wall = surface == .masonry || curtain
                            let value = h-drop
                            let shine = smooth(4,0,shade[k]-value)
                            let wallLight = ambient*0.80 + sunlight*(0.045+side*0.26+0.29*shine)
                            if surface == .bridge && (city.scene == .opal || city.scene == .canal) {
                                let pier = (worldX+1000).truncatingRemainder(dividingBy:36)<4
                                pixel = pier || drop<3.6 ? paint[k]*wallLight : city.water*ambient
                            } else if surface == .arcade {
                                let bay = abs((worldX+1760).truncatingRemainder(dividingBy:11)-5.5)
                                let story = drop.truncatingRemainder(dividingBy:14)
                                let arch = bay<3.6 && story>2.5+0.22*bay*bay && story<12
                                pixel = arch ? deep*ambient+brass*(night*0.36) : city.wall*wallLight*(story<1 ? 0.59 : 1.1)
                            } else if wall {
                                let column = Int((worldX+y*0.53+1800)/3.7)
                                let level = Int(drop/4.3)
                                let glow = hash(column,level,city.seed)
                                let window = (worldX+y*0.53+1800).truncatingRemainder(dividingBy:3.7) < 1.7
                                let pane = drop.truncatingRemainder(dividingBy:4.3)
                                pixel = city.wall * wallLight * (0.58+0.69*side)
                                if pane < 0.44 { pixel *= 0.68 }
                                if window && pane > 1.1 && pane < 3.3 {
                                    pixel = deep * (ambient+sunlight*0.48)
                                    if glow > 0.53 { pixel += lamps*(night*(glow+0.44)*1.27) }
                                }
                                if city.scene == .crane && abs(worldX-44)<77 && abs(y-581)<50 {
                                    let eave = drop.truncatingRemainder(dividingBy:30)
                                    pixel = V3(0.52,0.05,0.018)*wallLight
                                    if eave < 4 || eave>27 { pixel = brass*wallLight }
                                    if eave>6 && eave<24 && abs(sin(worldX*0.42))>0.32 {
                                        pixel = deep*ambient+brass*(night*0.65)
                                    }
                                }
                                // Warm floodlights on the stone spires, away from the residential grid.
                                if city.scene == .basilica && abs(worldX-104)<64 && abs(y-607)<44 {
                                    let glow = smooth(37,107,value)*(0.17+night*0.71)
                                    pixel += V3(1,0.51,0.11)*(glow*(0.37+side))
                                }
                                if city.scene == .canal && abs(worldX-213)<21 && abs(y-548)<21 && value<120 {
                                    pixel = window && pane>1.1 ? pixel*0.35 : V3(0.68,0.15,0.06)*wallLight
                                }
                                if city.world == nil && city.style == .garden && y > 530 && y < 635 && abs(worldX-222)<56 {
                                    pixel *= V3(0.79,0.35,0.25)
                                    if pane > 2 && window { pixel += brass*(night+0.19) }
                                    if drop < 3.2 { pixel = city.roof * wallLight * 0.58 }
                                }
                                if curtain {
                                    let trim = noise(worldX/18,y/13,11)
                                    let cool = city.world == .empire || city.scene != nil ? V3(1,0.64,0.24) : mix(V3(0.06,0.48,1.0),V3(0.95,0.069,0.46),smooth(0.36,0.74,trim))
                                    let panel = pane > 0.55 && pane < 3.8
                                    pixel = (city.wall+V3(repeating:trim*0.16))*wallLight*(panel ? 1.24 : 0.51)
                                    if panel && window && glow > 0.56 {
                                        pixel += (glow > 0.935 ? lamps : cool)*(night*1.55+0.15)
                                    }
                                    if city.world == .empire && abs(worldX-178)<54 && abs(y-620)<46 {
                                        pixel *= V3(1.56,1.14,0.71)
                                        if value>183 { pixel += lamps*(night*0.56+0.16) }
                                    }
                                    if drop < 1.16 { pixel += cool*(night*2.1+0.11) }
                                }
                            } else if surface == .land && city.scene != nil {
                                pixel *= 0.73+grain*0.19
                            } else if surface == .tree {
                                pixel *= 0.47+0.25*grain
                            } else if surface == .rampart {
                                pixel = city.wall * wallLight * (0.54+grain*0.37)
                            } else if surface == .gate {
                                pixel = deep * ambient + brass * (night*0.8)
                            } else if surface == .boat {
                                pixel = paint[k]*(sky.ambient+sunlight*0.6)
                            } else {
                                pixel = stone * wallLight * 0.58
                            }
                        }
                        out[py*width+px] = mix(pixel,haze,air)
                    }
                    limit = row
                    if limit == 0 { break }
                }
                for py in 0..<limit {
                    out[py*width+px] = skyline(x,Float(py)/scale,sky,light)
                }
            }
        }
        if city.scene == .crane { eaves(&image,width,sky,night) }
        if let world = city.world { openwork(world,&image,width,sky,night) }
        let crisp = image
        brush(&image,width,height)
        for i in image.indices { image[i] = mix(image[i],crisp[i],0.24) }
        if light < 3 {
            // Bloom from lit windows and street lanterns. Two separable box filters.
            let radius = max(2, width/440)
            var glow = [V3](repeating:V3(),count:width*height)
            for y in 0..<height {
                var sum = V3()
                for x in -radius..<width {
                    let add = y*width+x+radius, sub = y*width+x-radius-1
                    if x+radius < width && crisp[add].x > 0.54 { sum += crisp[add] }
                    if x > radius && crisp[sub].x > 0.54 { sum -= crisp[sub] }
                    if x >= 0 { glow[y*width+x] = sum/Float(2*radius+1) }
                }
            }
            for x in 0..<width {
                var sum = V3()
                for y in -radius..<height {
                    if y+radius < height { sum += glow[(y+radius)*width+x] }
                    if y > radius { sum -= glow[(y-radius-1)*width+x] }
                    if y >= 0 { image[y*width+x] += sum * (night*0.36/Float(2*radius+1)) }
                }
            }
        }
        return image
    }

    func render(width: Int, output: URL, trailsOnly: Bool) {
        plan()
        streets()
        reserveView()
        if let scene = city.scene { shoreLots(scene) } else { district() }
        waterfront()
        monument()
        // Check the street after placing all buildings and vegetation.
        let blocked = route.dropLast(2).filter {
            let tile = kind[index(XY($0.x,$0.y))]
            return tile != .street && tile != .bridge
        }
        let crossings = route.filter { kind[index(XY($0.x,$0.y))] == .bridge }
        print(city.id, "obstructions", blocked.count, "samples on bridges", crossings.count)
        let samples = evenly(route,count:241)
        guard blocked.isEmpty else { fatalError("Street obstructed at \(blocked.first!)") }
        let trail = samples.map { p -> [Double] in
            let s = project(XY(p.x,p.y),p.z)
            return [(Double(s.x)*10).rounded()/10000,(Double(s.y)/562.5*10000).rounded()/10000,Double(p.z.rounded())]
        }
        guard let goal = trail.last, trail.allSatisfy({ $0[2] <= goal[2] }) else {
            fatalError("The destination must be the high point of the walk")
        }
        let info: [String:Any] = ["id":city.id,"place":city.place,"name":city.name,
                                  "isVoyage":false,"landmarks":city.stops,"trail":trail]
        let length = zip(trail,trail.dropFirst()).reduce(0.0) { $0+hypot($1.1[0]-$1.0[0],($1.1[1]-$1.0[1])*9/16) }
        print(city.id, "length",length,"start",trail.first!,"end",trail.last!,"max",trail.map{$0[2]}.max()!)
        guard length > 0.7 else { fatalError("Short urban walk") }
        try! JSONSerialization.data(withJSONObject:info,options:.sortedKeys).write(to:output.appendingPathComponent(city.id+".json"))
        if trailsOnly { return }
        for light in skies.indices {
            let file = output.appendingPathComponent("\(city.id)-\(light).heic")
            save(picture(width,light:light),width,width*9/16,to:file)
        }
    }
}
