import Foundation

/// The coasts are signed distance fields in the same metre grid as the street.
/// Negative values are water. The surface and the walk share a single elevation.
enum ShoreScene {
    case lantern, tile, summer, frost, span, opal
    case crane, canal, arena, abbey, basilica, park

    var fjord: Bool { self == .lantern || self == .frost || self == .span || self == .opal }
    var fishing: Bool { fjord || self == .tile || self == .summer }

    func relief(_ x: Float, _ y: Float, _ n: Float, _ gate: XY) -> (Float,Float) {
        func isle(_ cx: Float, _ cy: Float, _ a: Float, _ b: Float, _ slant: Float = 0) -> Float {
            let u = x-cx-(y-cy)*slant
            return (1-hypot(u/a,(y-cy)/b))*min(a,b)
        }
        let grain = n-0.5
        let r = hypot(x-gate.x,y-gate.y-26)
        var bank: Float
        var top: Float = 44
        var hill: Float = 12
        switch self {
        case .lantern:
            bank = max(isle(288,52,176,105),isle(12,111,105,84),isle(-302,277,155,137),
                       isle(-26,467,186,62,0.7),isle(266,682,169,148),isle(576,312,150,114))
            bank = max(bank,isle(-490,-32,256,186),isle(-630,610,144,54))
        case .tile:
            bank = max(-x-190+27*sin(y/74),isle(131,350,192,388,-0.27),isle(314,309,54,107))
            bank = max(bank,isle(509,691,128,120),isle(-7,696,85,90))
            hill = 22
        case .summer:
            bank = max(isle(3,306,224,342,0.3),isle(-378,38,128,200),isle(197,602,146,113))
            bank = max(bank,isle(542,371,173,367,0.21),isle(-468,638,195,130),isle(324,75,39,56))
            bank = max(bank,isle(-79,1022,365,153),isle(591,1178,226,145))
            hill = 20
            top = 54
        case .frost:
            bank = max(isle(-160,42,249,131),isle(205,242,132,122,0.3),isle(-136,517,96,123))
            bank = max(bank,isle(135,762,169,134),isle(561,553,152,432),isle(-586,282,121,83))
        case .span:
            bank = max(isle(321,102,64,147,-0.35),isle(-178,345,112,154,-0.41),isle(202,656,122,169))
            bank = max(bank,isle(-20,240,44,38),isle(-349,169,52,64),isle(-476,497,77,37),isle(517,775,108,78))
            hill = 18
        case .opal:
            bank = max(isle(-376,80,168,155),isle(146,152,168,62),isle(-49,427,90,102,0.43))
            bank = max(bank,isle(311,693,216,104,0.5),isle(476,-49,219,163),isle(-580,643,144,74))
            bank = max(bank,isle(-211,365,53,31),isle(349,327,41,43))
        case .crane:
            bank = 240
            hill = 70*smooth(253,80,abs(x-39))*smooth(70,536,y)
            top = 87
        case .canal:
            bank = abs(x+54-105*sin((y-90)/124))-64
            bank = min(bank,abs(y-802+32*sin(x/94))-48)
            hill = 4
            top = 15
        case .arena:
            bank = 300
            hill = 22
            top = 37
        case .abbey:
            bank = max(isle(109,610,257,244,0.1),isle(-502,-93,331,232))
            hill = 84*smooth(252,82,r)
            top = 113
        case .basilica:
            bank = 300
            hill = 9
            top = 28
        case .park:
            bank = -isle(-18,499,156,126)+grain*37
            hill = 10
            top = 28
        }
        if fishing || self == .abbey { bank += grain * (fjord ? 102 : 65) }
        var h = 4+hill*smooth(0,110,bank)*(0.65+n*0.54)
        h = mix(h,top,smooth(self == .abbey ? 178 : 121,32,r))
        if fjord && y > 790 {
            let edge = y-991+93*sin(x/127)+grain*176
            let rock = fbm(x/194,y/164,octaves:6,seed:self == .span ? 17 : 31)
            let crags = 1-abs(2*rock-1)
            let ridge = 1-abs(y-1180+sin(x/80)*52)/281
            let peak = (79+136*crags+grain*150)*ridge
            let skyline: Float = 0.61+0.46*noise(x/255,3,57)
            let distant: Float
            switch self {
            case .frost: distant = smooth(-512,546,x)*1.21
            case .span: distant = skyline*1.17
            case .opal: distant = 0.47*smooth(73,771,abs(x))
            default: distant = 1.1*skyline
            }
            h = max(h,4+max(0,peak)*smooth(0,133,edge)*distant)
            let coast = (distant-0.11)*589+grain*102+31*sin(y/42)
            bank = max(bank,min(edge,coast))
        }
        return (bank,h)
    }

    func soil(_ x: Float, _ y: Float, _ h: Float, _ n: Float, _ patch: Float, _ city: City) -> V3 {
        if fjord {
            let snow = V3(0.88,0.93,1.0)
            let rock = mix(V3(0.048,0.051,0.072),V3(0.29,0.25,0.27),patch)
            let bed = mix(rock,city.leaves,n)
            let line: Float = y>845 ? (self == .opal ? 140 : 69) : (self == .frost || self == .lantern ? -7 : 81)
            let ice = smooth(line-10,line+32,h+(patch-0.55)*(y>845 ? 212 : 57)+(n-0.5)*110)
            return mix(bed,snow,ice)*(0.63+patch*0.65)
        }
        if self == .park && abs(x)<238 {
            let grass = V3(0.21,0.42,0.048)
            for centre in [XY(-125,121), XY(7,121), XY(109,248)] {
                let d = abs(x-centre.x)+abs(y-centre.y)
                if d<33 { return d>28 || d<4 ? V3(0.98,0.8,0.48) : V3(0.68,0.35,0.105) }
            }
            return grass*(0.72+0.45*n+0.26*patch)
        }
        if self == .crane && (abs(x+118)<12 || abs(x-215)<12) {
            if abs(abs(x+118)-4)<1.5 { return V3(0.78,0.74,0.69) }
            return V3(0.1,0.12,0.15)
        }
        if self == .basilica && abs(y-x+36)<22 { return V3(0.123,0.105,0.11) }
        let town = self == .tile || self == .canal || self == .basilica
        return mix(city.leaves, V3(0.54,0.45,0.34), smooth(town ? 0.12+0.3*city.air : 0.38,0.69+0.2*city.air,n))*(0.67+0.49*patch)
    }

    var boats: Int {
        switch self {
        case .tile, .summer: return 91
        case .canal: return 290
        case .lantern: return 11
        case .opal: return 6
        default: return 0
        }
    }
}

extension CityMap {
    /// Split the plan into house lots. Leave public gardens, the shore,
    /// the walked street and the sight line to its entrance unobstructed.
    func shoreLots(_ scene: ShoreScene) {
        let c = city
        let towers = scene == .park || scene == .crane
        let step: Float = towers ? 33 : scene == .basilica ? 21 : scene.fishing ? 18 : 20
        let gate = c.road.last!
        let limit = Int(818/step)
        for j in -limit...limit { for i in -limit...limit {
            let t = hash(i,j,c.seed)
            let x = Float(i)*step, y = Float(j)*step+575
            guard y > -143 && y < 1220 else { continue }
            let n = noise(x/115,y/148,c.seed)
            let grid = scene == .basilica || towers
            let turn: Float = grid ? 0 : (n-0.5)*1.85
            let p = grid ? XY(x,y) : XY(x+12*sin(y/94),y+19*cos(x/112))+XY(t-0.5,hash(j,i)-0.5)*5
            let k = index(p)
            guard kind[k] == .land else { continue }
            let r = hypot(p.x-gate.x,p.y-gate.y-46)
            guard r > (scene.fishing ? 44 : scene == .arena ? 139 : 85) else { continue }
            if scene.fjord && (y>817 || t > (scene == .lantern ? 0.79 : 0.137)) { continue }
            if scene == .abbey && (r>226 || y<360) { continue }
            if scene == .park && abs(x)<252 && y<1030 { continue }
            if scene == .crane && abs(x-44)<192 && y<907 { continue }
            if scene == .arena && (n<0.46 || hypot((x-89)*0.77,y-594)<169) { continue }
            if scene == .basilica && (i%4 == 0 || j%4 == 0 || abs(y-x+36)<28) { continue }
            if scene == .summer && (n<0.13 || y>800) { continue }
            if t<0.04 { continue }
            if air > 0 && (noise(x/96,y/88,c.seed+907) < 0.24+0.38*air || hash(i,j,c.seed+911) < 0.42*air) { continue }
            let w = step*(0.69+t*0.25), d = step*(0.54+hash(j,i,1)*0.39)
            let a = hypot(w,d)*0.5
            let calm = project(p,ground[k]).y<210 && x < -145
            var h = 7+hash(j,i,c.seed)*12
            if scene.fishing { h *= 0.64 }
            if towers { h = (19+pow(t,3)*127)*(calm ? 0.35 : 1)*(0.58+0.65*n) }
            if scene == .basilica { h += 8 }
            guard clear(p,a,h+11), [XY(a,0),XY(-a,0),XY(0,a),XY(0,-a)].allSatisfy({
                kind[index(p+$0)] == .land
            }) else { continue }
            let pad = ground[k]+h
            let roof = c.roof*(0.6+0.92*hash(j,i,440))
            if towers {
                block(p,w,d,0,pad,roof*(0.56+0.61*n),0,t>0.6 ? .glass : .masonry)
                block(p,w*0.64,d*0.7,0,pad+4,deep,0,.glass)
            } else {
                let snow = (scene == .lantern && t>0.27) || (scene == .frost && t>0.11)
                let tile = scene == .summer && t>0.75 ? brass : roof
                block(p,w,d,turn,pad,snow ? V3(0.86,0.88,1) : tile,scene == .basilica ? 1.5 : d*0.37)
                if t>0.52 { block(p+XY(3,0),2,2,0,pad+d*0.41,deep) }
                if scene == .lantern {
                    round(p+XY(0,-d*0.5),2.6,pad,1,brass,.lamp)
                }
            }
        } }
        if scene == .tile || scene == .summer {
            // Short timber piers with skiffs moored beside them.
            for j in 0..<16 {
                let y = Float(j)*37+24
                for direction: Float in [-1,1] {
                    for i in 0..<430 {
                        let p = XY(114+Float(i)*direction,y)
                        if kind[index(p)] != .water { continue }
                        if i<10 || ground[index(p-XY(direction*3,0))] == 0 { break }
                        if kind[index(p+XY(direction*34,0))] != .water || !clear(p,39,6) { break }
                        block(p+XY(direction*13,0),32,5,0,4.2,stone,0,.boat)
                        for slip: Float in [11,24] {
                            block(p+XY(direction*slip,6),9,3.6,0,2.8,V3(0.98,0.87,0.68),0,.boat)
                        }
                        break
                    }
                }
            }
        }
        if scene.fjord { return }
        for i in 0..<(towers ? 33000 : 11400) {
            let p = XY(hash(i,1,c.seed)*1530-765,hash(i,2,c.seed)*1220-65)
            if scene == .canal && (i%7 != 0 || hypot(p.x-209,p.y-560)<125) { continue }
            if scene == .park && abs(p.x)<239 && p.y<941 {
                if p.y<283 && abs(p.x)<163 && (i%8 != 0 || p.y>70 && p.y<158) { continue }
                if noise(p.x/59,p.y/81,c.seed)<0.29 { continue }
            }
            if scene == .crane && (abs(p.x+118)<14 || abs(p.x-215)<15 || abs(p.x-44)<60 && p.y>319 && p.y<700) { continue }
            if scene == .arena && hypot((p.x-gate.x)*0.77,p.y-gate.y-103)<158 { continue }
            if scene == .basilica && abs(p.y-p.x+36)<20 { continue }
            if air > 0 && (hash(i,31,c.seed) < 0.6*air || noise(p.x/83,p.y/83,c.seed+919) < 0.5*air) { continue }
            if hypot(p.x-gate.x,p.y-gate.y-45) > (scene == .park ? 30 : 64) {
                tree(p,2.4+5.2*hash(i,3),i)
            }
        }
    }

    // Project the overhanging roof tiles separately. One height per cell
    // would fill in the air below all five upturned corners.
    func eaves(_ image: inout [V3], _ width: Int, _ sky: Sky, _ night: Float) {
        let scale = Float(width)/1000
        let gate = city.road.last!
        for j in 0..<5 {
            let half = 57-Float(j)*7
            let edge = gate+XY(0,46-half*0.57)
            let base = route.last!.z+27+Float(j)*30
            let mid = project(edge,base)
            let span = half/(1+edge.y*0.00055)*1.34
            let radius = Int(scale*span)
            for i in -radius...radius {
                let u = Float(i)/Float(radius)
                let curve = 14*pow(abs(u),5)
                let ridge = (j == 4 ? 19 : 8)*(1-u*u)
                let y = mid.y-curve
                let lo = max(0,Int((y-ridge-3)*scale)), hi = min(width*9/16,Int((y+3)*scale))
                let x = Int(mid.x*scale)+i
                let lit = sky.ambient+sky.light*(0.68-0.27*u)+V3(repeating:0.32*night)
                let glaze = V3(0.85,0.27,0.036)*lit*(0.81+0.16*cos(u*109))
                guard x>=0 && x<width && lo<hi else { continue }
                for row in lo..<hi {
                    let t = y-Float(row)/scale
                    image[row*width+x] = t < -1 ? deep*lit : t<0.6 ? brass*lit : glaze
                }
            }
        }
    }

    func shoreGoal(_ scene: ShoreScene, _ gate: XY, _ h: Float) {
        let p = gate+XY(0,46), white = V3(0.98,0.88,0.69)
        let slate = V3(0.072,0.116,0.15)
        let floor = h+2
        switch scene {
        case .tile:
            for i in -1...1 {
                let q = p+XY(32*Float(i),-8)
                block(q,30,56,0,floor+(i == 0 ? 24 : 15),city.roof,14)
                block(q-XY(0,29),11,3,0,floor+9,deep,1,.gate)
            }
            block(p,14,11,0,floor+37,white,6)
        case .summer, .lantern:
            block(p,48,62,0,floor+21,city.roof,15)
            let spire = p-XY(0,23)
            block(spire,19,21,0,floor+41,white)
            round(spire,13,floor+42,scene == .summer ? 45 : 22,slate,cone:true)
            block(gate+XY(0,9),9,6,0,floor+10,deep,0,.gate)
        case .span:
            block(p,59,36,0,floor+16,city.roof,12)
            block(p+XY(-24,-12),21,26,0,floor+32,slate,17)
            block(gate+XY(0,17),14,13,0,floor+12,white,7)
        case .frost, .opal:
            let beacon = gate+XY(0,14)
            round(beacon,14,h+3,1,stone)
            round(beacon,9,h+44,2,white,.boat)
            if scene == .frost { block(beacon+XY(0,-8),9,3,0,h+31,city.roof,0,.boat) }
            round(beacon,10,h+46,1,deep,.boat)
            round(beacon,6,h+52,2,brass,.lamp)
            round(beacon,8,h+55,7,city.roof,.boat,cone:true)
            block(p+XY(27,4),28,18,0,h+13,city.roof,8)
        case .crane:
            block(p,124,84,0,floor+2,stone,0,.street)
            for j in 0...6 {
                let q = XY(-118,427+Float(j)*32)
                if clear(q,17,7) { block(q,9,30,0,ground[index(q)]+6,white,3) }
            }
            // The ridge of each roof curves back up at all four corners.
            for j in 0..<5 {
                let width = 114-Float(j)*14
                let base = floor+25+Float(j)*30
                plot(p,width,width*0.57) { k,u,v in
                    let edge = max(abs(u),abs(v))
                    z[k] = base+(j == 4 ? 27 : 13)*(1-edge)+16*pow(abs(u*v),3)
                    kind[k] = .masonry
                    paint[k] = edge>0.94 ? V3(1,0.77,0.18) : city.roof*(1.21-0.37*edge)
                }
            }
            round(p,4,floor+170,20,brass,cone:true)
            for sign: Float in [-1,1] {
                let q = p+XY(76*sign,-23)
                block(q,24,24,0,floor+14,city.roof,13)
                round(q,2,floor+28,6,brass,cone:true)
            }
        case .canal:
            block(p,161,85,0,floor,white,0,.street)
            let tower = p+XY(4,-14)
            block(tower,32,32,0,floor+106,V3(0.56,0.135,0.06))
            block(tower,38,38,0,floor+112,white)
            block(tower,31,31,0,floor+132,white)
            block(tower,36,36,0,floor+136,white)
            round(tower,20,floor+136,48,V3(0.045,0.34,0.235),cone:true)
            round(tower,2,floor+186,5,brass,cone:true)
            for sign: Float in [-1,1] {
                block(p+XY(sign*66,6),27,74,0,floor+22,white,7)
                round(p+XY(sign*48,36),23,floor+38,27,V3(0.37,0.48,0.46))
            }
        case .arena:
            let center = gate+XY(0,103)
            plot(center,413,296,-0.16) { k,u,v in
                let r = hypot(u,v)
                if r<1 && kind[k] == .land {
                    paint[k] = r>0.85 && r<0.98 ? slate : stone
                }
            }
            for i in 0..<9 {
                let q = center+XY(Float(i)*22-384,29)
                if clear(q,9,29) { round(q,5,ground[index(q)]+25,1,white,.rampart) }
            }
            plot(center,316,201,-0.16) { k,u,v in
                let r = hypot(u,v)
                guard r<=1 else { return }
                let angle = atan2(v,u)
                let arc = smooth(-0.27,0.12,cos(angle-0.67))
                var rise: Float = 2
                if r>0.84 {
                    rise = 37+26*arc+(r>0.966 ? 1 : 0)
                } else if r>0.47 {
                    rise = 6+floorf((r-0.47)*26)*2.25
                } else if abs(sin(39*u))>0.87 || abs(sin(15*v))>0.93 { rise = 7 }
                z[k] = floor+rise
                paint[k] = r>0.47 ? white*(0.71+0.13*cos(angle*54)) : stone*0.74
                kind[k] = r>0.84 ? .arcade : .rampart
            }
        case .abbey:
            for j in 0...141 {
                let a = Float(j)*0.023+3.13
                let q = XY(109+222*cos(a),610+205*sin(a))
                guard ground[index(q)]>0, clear(q,10,23) else { continue }
                let tower = j%14 == 0
                round(q,tower ? 14 : 7,ground[index(q)]+(tower ? 26 : 18),1,white,.rampart)
            }
            block(p,146,76,0,floor+27,slate,17)
            block(p,46,79,0,floor+53,slate,31)
            for sign: Float in [-1,1] {
                for j in 0..<4 {
                    let q = p+XY(sign*(29+Float(j)*12),-23)
                    block(q,7,26,0,floor+44-Float(j)*4,white,8)
                    round(q,4,floor+50-Float(j)*4,13,slate,cone:true)
                }
            }
            block(p,34,31,0,floor+86,white)
            round(p,23,floor+86,31,slate,cone:true)
            round(p,7,floor+109,68,slate,cone:true)
            round(p,1.8,floor+176,7,brass,.lamp)
        case .basilica:
            block(p,123,77,0,floor+38,white,19)
            for i in -4...4 {
                let q = gate+XY(Float(i)*15,14)
                round(q,6,floor+44,14,stone,cone:true)
            }
            for j in -3...3 {
                let x = Float(j)
                let q = p+XY(17*x, j == 0 ? 9 : -18)
                let height = floor+204-abs(x)*21
                round(q,11,height-52,55,white,cone:true)
                round(q,3,height,7,brass,.lamp)
                for sign: Float in [-1,1] {
                    round(q+XY(6*sign,-7),3,height-69,43,brass,cone:true)
                }
            }
            block(gate+XY(0,10),27,11,0,floor+23,deep,7,.gate)
        case .park:
            round(p,28,h+1,1,stone,.street)
            round(p,19,h+14,13,slate,cone:true)
            round(p,2,h+27,2,brass,.lamp)
        }
    }
}
