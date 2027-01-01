import Foundation

/// Imaginary destinations. Coordinates select the underlying relief, not a real settlement.
struct Realm {
    enum Monument { case keep, spires, beacon, portal, grove, shrine, citadel, observatory }
    enum SkyEvent { case aurora, crescent, eclipse, twins, stars, mist }
    let monument: Monument
    let event: SkyEvent
    let magic: V3
    let tint: V3
    let size: Float
    let weather: Atmosphere
    let sea: Seascape?

    init(_ monument: Monument, _ event: SkyEvent, _ magic: V3, _ tint: V3, _ size: Float,
         _ weather: Atmosphere, sea: Seascape? = nil) {
        self.monument = monument
        self.event = event
        self.magic = magic
        self.tint = tint
        self.size = size
        self.weather = weather
        self.sea = sea
    }

    func sky(_ original: Sky) -> Sky {
        var s = original
        s.top *= tint
        s.middle *= tint
        s.horizon *= mix(tint, V3(repeating: 1), 0.35)
        s.haze *= mix(tint, V3(repeating: 1), 0.28)
        s.ambient *= mix(tint, V3(repeating: 1), 0.42)
        return s
    }

    func heavens(_ u: Float, _ v: Float, light: Int) -> V3 {
        let strength: Float = [1, 0.76, 0.36, 0.18, 0.09][light]
        let seed = weather.seed
        let offset = hash(seed, 12)
        switch event {
        case .aurora, .stars:
            let band = v - 0.17 - sin(u * 7 + offset * 5) * 0.049
            let fold = noise(u * 17, v * 2, seed)
            let y = band - (fold - 0.5) * 0.09
            let curtain = smooth(-0.24, 0, y) * smooth(0.04, -0.02, y)
            let rays = fbm(u * 170 + v * 18, v * 6, octaves: 3, seed: seed)
            let glow = magic * (curtain * rays * (event == .stars ? 0.07 : 0.37))
            return glow * strength
        case .mist: return V3()
        case .twins, .crescent, .eclipse:
            let x: Float = offset > 0.45 ? 0.835 : 0.435
            func disc(_ x: Float, _ y: Float, _ r: Float, _ cut: Float) -> Float {
                let a = (u - x) / r, b = (v - y) * 0.5625 / r
                let d = (a*a + b*b).squareRoot()
                let shadow = (a-cut)*(a-cut) + (b+cut*0.5)*(b+cut*0.5)
                return smooth(1.02, 0.98, d) * smooth(0.87, 0.94, shadow) + 0.19 * exp(-abs(d-1)*2)
            }
            let moon = disc(x, 0.118, event == .eclipse ? 0.042 : 0.025, event == .eclipse ? 0 : 0.52)
            let twin: Float = event == .twins ? disc(x+0.051, 0.084, 0.012, 2) : 0
            return (magic + V3(repeating: 0.55)) * ((moon + twin) * (strength + 0.32))
        }
    }

    /// A small architectural vignette in linear light. The doorway coincides with the trail end.
    /// Work in local coordinates relative to its base, positive y pointing up.
    func landmark(_ pixels: inout [V3], width: Int, height: Int, goal: [Double], sky: Sky, light: Int, sun: Float) {
        let scale = Float(width) * size
        let cx = Int(goal[0] * Double(width)), cy = Int(goal[1] * Double(height))
        let radius = Int(scale * 1.4)
        precondition(cx >= radius && cx + radius < width && cy >= radius && cy + radius/2 < height)
        let seed = weather.seed
        let side: Float = sun > 0 ? 1 : -1
        let stone = (sky.ambient * 1.8 + sky.haze * 0.24) * V3(0.32, 0.33, 0.41)
        let gold = V3(1.0, 0.44, 0.09) * (light < 2 ? 1.5 : 0.72)
        let flame = mix(magic, gold, 0.25) * (light < 2 ? 1.4 : 0.86)

        // Overlap round towers in depth order. Each has a shaded side, courses of
        // masonry, narrow windows, cornices and a choice of roof or battlements.
        func tower(_ x: Float, _ h: Float, _ r: Float, _ roof: Float, _ windows: Int) {
            let left = max(0, cx + Int((x-r*1.36)*scale))
            let right = min(width-1, cx + Int((x+r*1.36)*scale))
            for j in max(0,cy-Int((h+roof+0.08)*scale))...min(height-1,cy+Int(0.18*scale)) {
                for i in left...right {
                    let a = (Float(i-cx)/scale-x)/r, b = Float(cy-j)/scale
                    let u = abs(a)
                    let roofStart = h - 0.025*(1-u*u)
                    let grain = noise(Float(i)*0.48, Float(j)*0.62, seed)
                    let bank = smooth(-0.8, 0.8, a*side)
                    var color = stone + sky.light * (0.035 + 0.22*bank)
                    if b > roofStart {
                        if roof > 0 {
                            let t = (b-roofStart)/roof
                            guard u < 1.27 * (1-t) || (u < 0.047 && b < h+roof+0.055) else { continue }
                            color = stone * 0.45 + sky.light * (0.025+bank*0.13) * (tint + V3(repeating: 0.2))
                            if abs(t-0.09) < 0.023 || t > 0.94 { color = gold * 0.78 }
                        } else {
                            guard b < h+0.038, u < 1.14, cos(a*14) > -0.1 else { continue }
                        }
                    } else {
                        let row = b*Float(windows)/h
                        let cornice = roofStart-b < 0.04
                        guard u < (cornice ? 1.14 : 1-0.13*b/h) else { continue }
                        if cornice { color *= 1.55 }
                        else if row > 0.1 && abs(row.rounded()-row) < 0.065 { color *= 0.49 }
                        else if abs(row.rounded(.down)+0.48-row) < 0.21 && abs(cos(a*6)) > 0.91 && b > 0 {
                            color = hash(Int(row),Int((a+1)*4),seed) > 0.23 ? gold : stone * 0.18
                        }
                    }
                    let k = j*width+i
                    pixels[k] = mix(pixels[k], color*(0.76+grain*0.44), smooth(-0.17,-0.025,b))
                }
            }
        }

        func jewel(_ x: Float, _ y: Float, _ size: Float, _ ring: Bool) {
            for j in max(0,cy-radius)...min(height-1,cy+radius/2) {
                for i in max(0,cx-radius)...min(width-1,cx+radius) {
                    let a = Float(i-cx)/scale-x, b = Float(cy-j)/scale-y
                    let d = abs((a*a+b*b).squareRoot() - (ring ? size : 0))
                    let glow = exp(-d*10) * 0.31 + smooth(ring ? 0.022 : size, 0, d) * 2.5
                    pixels[j*width+i] += flame * glow
                }
            }
        }

        // The foundation steps into the mountainside or becomes a low harbour mole.
        let foot: Float
        switch monument {
        case .citadel: foot = 0.77
        case .keep, .spires: foot = 0.56
        case .grove: foot = 0.17
        case .shrine, .beacon: foot = 0.33
        default: foot = 0.46
        }
        let depth: Float = sea == nil ? 0.46 : 0.13
        for j in 0...Int(scale*depth) {
            let t = Float(j)/(scale*depth)
            for i in -Int(scale*foot)...Int(scale*foot) {
                let u = Float(i)/(scale*foot)
                let grain = fbm(Float(i)/9,Float(j)/19,octaves: 3,seed:seed)
                let edge = 1 - abs(u) - t*0.62 + grain*0.3
                let index = (cy+j)*width+cx+i
                let face = stone + sky.light * (0.12 + u*side*0.09)
                pixels[index] = mix(pixels[index], face*(0.38+grain), smooth(0,0.14,edge)*smooth(1,0.03,t))
            }
        }
        switch monument {
        case .keep, .citadel, .spires:
            let tall = monument == .spires
            let count = monument == .citadel ? 6 : 4
            for i in -count...count where i != 0 {
                let h = (0.29+0.43*hash(i,seed)) * (1-Float(abs(i))*0.07)
                tower(Float(i)*0.109,h,tall ? 0.059 : 0.092,monument == .keep ? 0 : h*0.47,3)
            }
            tower(-0.066,0.69,0.129,tall ? 0.41 : 0.24,5)
            tower(0.142,0.46,0.098,tall ? 0.31 : 0.14,3)
            tower(0,0.17,0.25,0,1)
            jewel(-0.066,tall ? 1.10 : 0.93,0.035,false)
        case .portal, .observatory:
            let arch = monument == .portal
            tower(0,0.13,0.4,0,1)
            for sign: Float in [-1,1] { tower(sign*0.32,arch ? 0.61 : 0.28,0.093,0.16,3) }
            jewel(0,0.46,0.31,true)
            if !arch { jewel(0,0.46,0.118,true); jewel(0,0.46,0.05,false) }
        case .beacon:
            tower(0,0.18,0.26,0.13,1)
            tower(0,0.64,0.102,0,4)
            tower(0,0.78,0.089,0.16,1)
            jewel(0,0.704,0.12,false)
        case .shrine:
            for i in 0...3 {
                let n = Float(i)
                tower(0,0.72-n*0.177,0.135+n*0.043,0.20,4-i)
            }
            jewel(0,0.94,0.043,false)
        case .grove:
            // An ancient, luminous tree. A widening trunk and overlapping crowns.
            for j in 0...Int(scale*0.96) {
                let y = Float(j)/scale
                let half = Int(scale*(0.039+0.115*exp(-y*19)))
                let center = cx + Int(scale*0.04*sin(y*11))
                for i in center-half...center+half { pixels[(cy-j)*width+i] = stone + gold * (0.11*hash(i,0)) }
            }
            for i in 0..<40 {
                let x = (hash(i,seed)-0.5)*1.08
                let y = 0.67 + (hash(i,seed,9)-0.5)*0.35 - x*x*0.84
                let r = 0.14 + hash(i,seed,5)*0.11
                let n = Int(r*scale)
                for j in -n...n { for k in -n...n {
                    let a = Float(k)/(r*scale), b = Float(j)/(r*scale)
                    let d = a*a+b*b, leaf = noise(Float(k)/4,Float(j)/4,i)
                    guard d < 0.78 + leaf*0.38 else { continue }
                    let t = (cy-Int(y*scale)-j)*width + cx+Int(x*scale)+k
                    pixels[t] = (stone + magic*(0.13+0.62*max(0, b+a*side*0.4+0.25))) * (0.46+leaf)
                } }
            }
            jewel(0,0.34,0.045,false)
        }
        jewel(0,0.048,0.052,false)
    }
}
