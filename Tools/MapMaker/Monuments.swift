import Foundation

extension CityMap {
    func details(_ world: World) {
        let goal = city.road.last!
        if world == .inca || world == .fairy {
            // Dry-stone enclosures on the terraces, or soft volcanic chimneys.
            for i in 0..<1100 {
                let p = XY(hash(i,3)*1280-640,hash(i,4)*1040-50)
                guard hypot(p.x-goal.x,p.y-goal.y)>113 else { continue }
                let h = ground[index(p)]
                if world == .inca {
                    guard abs(p.x)<374, noise(p.x/120,p.y/163,1)>0.47, clear(p,21,18) else { continue }
                    for s: Float in [-1,1] {
                        block(p+XY(s*10,0),2,16,0,h+8,stone,0,.rampart)
                        block(p+XY(0,s*7),20,2,0,h+7,stone,0,.rampart)
                    }
                } else {
                    let r = 6+hash(i,55)*14
                    if air > 0 && (noise(p.x/105,p.y/92,941) < 0.25+0.35*air || hash(i,61) < 0.4*air) { continue }
                    guard clear(p,r+3,r*4), kind[index(p)] == .land else { continue }
                    round(p,r,h+4,3*r,city.wall,.rampart,cone:true)
                    round(p,r*0.39,h+3*r,0.48*r,city.roof,.rampart,cone:true)
                }
            }
        }
        if world == .ziggurat {
            for i in 0..<190 {
                let p = XY(hash(i,21)*1300-650,hash(i,27)*1000)
                guard clear(p,26,44), hypot(p.x-goal.x,p.y-goal.y)>150 else { continue }
                let height = 6+hash(i,9)*35
                plot(p,43,19+hash(i,14)*25,hash(i,18)*3) { k,u,v in
                    let grain = noise(4*u,4*v,i)
                    let radius = hypot(u,v)+0.27*(grain-0.5)
                    let slope = smooth(1,0.24,radius)
                    let top = ground[k] + height*slope*(0.82+0.24*grain)
                    guard radius<1, top>z[k], kind[k] != .street else { return }
                    z[k] = top
                    paint[k] = city.wall*(0.56+0.32*grain+0.09*sin(top*1.8))
                    kind[k] = .rampart
                }
            }
        }
        if world == .wall {
            for (i,v) in route.enumerated() {
                let pt = XY(v.x,v.y)
                let u = route[min(route.count-1,i+2)]-route[max(0,i-2)]
                let dir = atan2(u.y,u.x)
                for s: Float in [-1,1] {
                    let side = pt + XY(-sin(dir),cos(dir))*s
                    block(side + (side-pt)*6,3,3,dir,v.z+(i%6<3 ? 6 : 4),stone,0,.rampart)
                    if i%274 == 102 {
                        let q = pt+(side-pt)*21
                        block(q,24,22,dir,v.z+24,stone)
                        block(q,28,26,dir,v.z+26,city.roof,12)
                    }
                }
            }
        }
        if world == .dunes || world == .ziggurat || world == .agra || world == .tuscany {
            for i in stride(from: 940,through:1170,by:23) {
                let v = route[i], a = normalize(route[i+5]-route[i-5])
                for s: Float in [-1,1] {
                    let p = XY(v.x,v.y)+XY(-a.y,a.x)*s*18
                    if world == .agra || world == .tuscany { tree(p,5,i); continue }
                    let h = ground[index(p)]+15
                    round(p,3.6,h,2,city.wall,.rampart)
                    round(p,4.6,h+3,1,brass,.rampart)
                    round(p,1.7,h+5,1.5,brass,.lamp)
                }
            }
        }
    }

    func landmark(_ world: World, _ p: XY, _ base: Float) {
        let ivory = V3(0.99,0.91,0.74), tile = city.roof, red = V3(0.84,0.064,0.019)
        let sides: [Float] = [-1,1]
        func spire(_ q: XY, _ r: Float, _ h: Float, _ color: V3) {
            round(q,r,base+h,2,city.wall)
            round(q,r*1.16,base+h+3,r*2.4,color,cone:true)
            round(q,1.9,base+h+5+r*2.4,4,brass,.lamp)
        }
        func hall(_ q: XY, _ width: Float, _ levels: Int) {
            for j in 0..<levels {
                let w = width-Float(j)*10, h = base+20+Float(j)*19
                block(q,w*0.77,w*0.55,0,h,city.wall)
                plot(q,w,w*0.74) { k,a,b in
                    let r = max(abs(a),abs(b))
                    z[k] = h+14*(1-r)+6*pow(abs(a*b),3)
                    paint[k] = r>0.97 ? brass : tile*(1.1-0.44*r)
                    kind[k] = .masonry
                }
            }
        }
        switch world {
        case .paris, .tokyo:
            for s in sides {
                for t in sides { block(p+XY(s*46,t*31),21,20,0,base+4,stone) }
            }
        case .inca:
            for i in 0..<4 {
                let f = Float(i)
                block(p,137-f*14,88-f*10,0,base+f*5,stone,0,.rampart)
            }
            for i in -2...2 {
                let q = p+XY(Float(i)*21,5)
                block(q,4,52,0,base+33,stone,0,.rampart)
                block(q,21,3,0,base+28,stone,0,.rampart)
                block(q+XY(0,25),21,3,0,base+37,stone,0,.rampart)
                if i != 0 { block(q+XY(0,-21),15,3,0,base+31,stone,0,.rampart) }
            }
            round(p+XY(12,12),19,base+39,3,stone,.rampart)
        case .heaven:
            for i in 0..<3 {
                let t = Float(i)
                round(p,45-6*t,base+t*5,1,ivory)
                let r = 43-8*t, h = base+39+t*26
                round(p,r*0.74,h,2,red)
                round(p,r,h+2,22,tile,cone:true)
            }
            round(p,4,base+116,7,brass)
        case .himeji, .rice, .inari:
            block(p,128,79,0,base+4,stone,0,.rampart)
            hall(p,world == .himeji ? 86 : 71,world == .himeji ? 5 : 2)
            for s in sides { hall(p+XY(52*s,-19),43,world == .himeji ? 3 : 1) }
        case .dunes:
            for s in sides {
                for i in 0..<16 {
                    let t = Float(i)
                    block(p+XY(45*s,0),68-t,80-t*1.7,0,base+12+t*4,city.wall,0,.rampart)
                }
                for j in 0..<4 {
                    let q = p+XY((21+Float(j)*15)*s,-34)
                    round(q,5,base+48,7,brass,.rampart)
                    round(q,6,base+52,3,tile,.rampart)
                }
                let q = p+XY(s*87,-27)
                block(q,11,11,0,base+92,city.wall,0,.rampart)
                round(q,7,base+93,14,brass,.rampart,cone:true)
            }
            block(p,24,66,0,base+43,deep,0,.gate)
            block(p,33,74,0,base+52,brass,0,.rampart)
            block(p+XY(0,-40),18,8,0,base+38,deep,0,.gate)
        case .pearl:
            round(p,41,base+10,7,ivory,.glass)
        case .lavender, .tuscany:
            block(p,126,58,0,base+28,tile,18)
            block(p+XY(0,-12),53,65,0,base+36,tile,17)
            let q = p+XY(32,-13)
            block(q,26,27,0,base+76,stone)
            block(q,32,32,0,base+78,tile,world == .lavender ? 29 : 9)
            for s in sides { block(p+XY(s*53,-25),24,39,0,base+23,tile,10) }
        case .wall:
            block(p,101,79,0,base+43,stone,0,.rampart)
            block(p,69,52,0,base+70,city.wall)
            block(p,86,62,0,base+74,tile,29)
            for i in -5...5 { block(p+XY(Float(i)*9,-36),6,6,0,base+50,stone,0,.rampart) }
            block(p+XY(0,-41),19,8,0,base+25,deep,0,.gate)
        case .loire:
            block(p,134,56,0,base+42,tile,29)
            block(p,72,62,0,base+64,tile,31)
            for s in sides {
                spire(p+XY(58*s,-25),16,64,tile)
                spire(p+XY(26*s,20),12,93,tile)
            }
            spire(p,12,106,tile)
        case .caldera, .bulbs:
            for s: Float in [-1,0,1] {
                let q = p+XY(s*61,abs(s)*24)
                let h = base+56-abs(s)*14
                round(q,20,h,2,city.wall)
                round(q,22,h+1,19,tile,cone:true)
            }
        case .agra:
            block(p,132,82,0,base+48,ivory)
            for s in sides {
                let q = p+XY(s*82,-24)
                round(q,7,base+86,2,ivory)
                round(q,9,base+91,11,ivory)
                round(q,1.5,base+102,7,brass)
                round(p+XY(s*49,-17),15,base+65,18,ivory)
            }
            round(p,33,base+79,39,ivory)
            round(p,3,base+117,18,brass)
            block(p+XY(0,-28),42,32,0,base+65,ivory)
            block(p+XY(0,-44),25,4,0,base+47,deep,0,.gate)
        case .empire:
            for (w,h): (Float,Float) in [(104,36),(79,70),(55,169),(43,190),(31,204),(17,220),(6,251)] {
                block(p,w,w*0.74,0,base+h,ivory,0,.glass)
            }
            round(p,2,base+253,3,brass,.lamp)
        case .khmer, .fairy, .ziggurat:
            for i in 0..<7 {
                let t = Float(i)
                block(p,156-16*t,90-8*t,0,base+t*10,city.wall,0,.rampart)
            }
            if world == .ziggurat {
                block(p,55,33,0,base+88,tile,7)
                for i in 0..<28 {
                    let t = Float(i)
                    block(p+XY(0,t-43),23,3,0,base+t*2.27,brass,0,.rampart)
                }
            } else {
                for s: Float in [-2,-1,0,1,2] {
                    let q = p+XY(s*30,-10*abs(s))
                    let h = base+123-abs(s)*31
                    if world == .fairy { spire(q,16,h-base,tile); continue }
                    for i in 0...9 {
                        round(q,21-Float(i)*1.9,h+Float(i)*5,3,stone,.rampart)
                    }
                }
            }
        }
    }

    // Open spans cannot be represented by a single height per cell. Project
    // their beams with the same camera before the brush and bloom passes.
    func openwork(_ world: World, _ image: inout [V3], _ width: Int, _ sky: Sky, _ night: Float) {
        let scale = Float(width)/1000, gate = city.road.last!
        let p = gate+XY(0,46), base = route.last!.z+9
        func beam(_ a: XY, _ b: XY, _ r: Float, _ color: V3) {
            let d = b-a, steps = max(1,Int(hypot(d.x,d.y)*scale*1.6))
            let radius = max(0.6,r*scale), n = Int(ceil(radius))
            for i in 0...steps {
                let v = (a+d*(Float(i)/Float(steps)))*scale
                for j in -n...n {
                    let y = Int(v.y)+j
                    guard y >= 0 && y < width*9/16 else { continue }
                    for k in -n...n {
                        let x = Int(v.x)+k
                        guard x >= 0 && x < width else { continue }
                        let dist = hypot(Float(x)-v.x,Float(y)-v.y)
                        if dist <= radius {
                            image[y*width+x] = color*(1-0.49*dist/radius)
                        }
                    }
                }
            }
        }
        switch world {
        case .fairy:
            // Stripe each balloon along its curved meridians.
            for (u,v,r): (Float,Float,Float) in [(411,93,22),(535,136,13),(222,173,9),(865,104,16),(398,185,8)] {
                let c = XY(u,v)
                for i in -60...60 {
                    let t = Float(i)/60
                    let half = r*sqrt(max(0,1-t*t))*(1-t*0.22)
                    for k in -8..<8 {
                        let a = Float(k)/8, b = Float(k+1)/8
                        let hue = k%3 == 0 ? V3(0.87,0.074,0.022) : (k%3 == 1 ? brass : V3(0.91,0.71,0.52))
                        let color = hue*(sky.ambient+sky.light*max(0.19,0.62-a*0.61-t*0.27)+V3(repeating:night*0.24))
                        beam(c+XY(half*a,t*r*1.28),c+XY(half*b,t*r*1.28),0.48,color)
                    }
                }
                beam(c+XY(0,r*1.36),c+XY(0,r*1.56),r*0.12,deep+brass*night)
            }
        case .pearl:
            let silver = V3(0.64,0.78,0.91)*(sky.ambient+sky.light*0.62)+night*V3(0.093,0.36,0.72)
            let pink = V3(0.55,0.048,0.13)*(sky.ambient+sky.light*0.67+V3(repeating:night*0.65))
            for s: Float in [-1,0,1] {
                beam(project(p+XY(s*45,0),base),project(p,base+86),3.5,silver)
                beam(project(p+XY(s*10,0),base+15),project(p+XY(s*10,0),base+192),2.4,silver)
            }
            beam(project(p,base+181),project(p,base+277),2,silver)
            for (radius,h): (Float,Float) in [(28,71),(21,183),(9,235)] {
                let c = project(p,base+h)
                let bound = Int(ceil(radius*scale))
                for j in -bound...bound {
                    for i in -bound...bound {
                        let u = Float(i)/(scale*radius), v = Float(j)/(scale*radius)
                        let r = u*u+v*v
                        guard r <= 1 else { continue }
                        let shine = sqrt(1-r)*0.81-u*0.45-v*0.25
                        let band = abs(v-0.16*(1-u*u))<0.078 || abs(abs(v)-0.52)<0.032
                        var color = band ? silver : pink
                        if i%5 == 0 || j%5 == 0 { color *= 0.69 }
                        let x = Int(c.x*scale)+i, y = Int(c.y*scale)+j
                        if (0..<width).contains(x) && (0..<(width*9/16)).contains(y) {
                            image[y*width+x] = color*max(0.11,shine+0.25)
                        }
                    }
                }
            }
        case .paris, .tokyo:
            let iron = world == .paris ? V3(0.145,0.108,0.092) : V3(0.95,0.051,0.01)
            let gold = (world == .tokyo ? V3(1,0.17,0.05) : brass)*(night*2+0.21)
            for foot: Float in [31,-31] {
                func joint(_ side: Float, _ t: Float, _ inner: Bool) -> XY {
                    let w = 3+46*pow(1-t,2.8)
                    return project(p+XY(side*w*(inner ? 0.63 : 1.09),foot*(1-t)),base+t*255)
                }
                for i in 0..<22 {
                    let a = Float(i)/22, b = Float(i+1)/22
                    let metal = world == .tokyo && i%6<2 ? V3(0.97,0.87,0.69) : iron
                    let c = metal*(sky.ambient+sky.light*0.53)+gold*(foot<0 ? 0.34 : 0.1)
                    for side: Float in [-1,1] {
                        for inner in [false,true] {
                            let u = joint(side,a,inner)
                            beam(u,joint(side,b,inner),world == .paris ? 1.3 : 1.6,c)
                            beam(u,joint(side,b,!inner),world == .paris ? 0.55 : 0.82,c)
                        }
                    }
                    if [4,9,20].contains(i) {
                        beam(joint(-1.25,a,false),joint(1.25,a,false),world == .paris ? 2.5 : 3.6,c)
                        beam(joint(-1.3,a,false),joint(1.3,a,false),1,gold)
                    }
                }
            }
            beam(project(p,base+244),project(p,base+280),1.8,iron+gold)
        case .inari:
            let red = V3(0.91,0.049,0.009)*(sky.ambient+sky.light*0.82)+brass*night*0.55
            for i in stride(from:1150,through:185,by:-44) {
                let v = route[i], q = XY(v.x,v.y)
                for side: Float in [-1,1] {
                    let f = q+XY(side*11,0)
                    beam(project(f,v.z),project(f,v.z+27),1.85,red)
                }
                let top = project(q,v.z+28)
                beam(top-XY(15,0),top+XY(15,0),2,deep)
                beam(top+XY(-14,4),top+XY(14,4),1.43,red)
            }
        case .caldera, .bulbs:
            for s: Float in [-1,0,1] {
                let center = project(p+XY(s*61,abs(s)*24-21),base+48-abs(s)*14)
                for i in 0...3 {
                    let t = Float(i)*Float.pi/2+s*0.34+0.55
                    let d = XY(cos(t),sin(t))
                    let canvas = V3(0.93,0.81,0.59)*(sky.light*0.76+sky.ambient)+brass*night*0.24
                    beam(center,center+d*28,1.25,deep)
                    beam(center+d*9,center+d*27,2.34,canvas)
                }
            }
        default: break
        }
    }
}
