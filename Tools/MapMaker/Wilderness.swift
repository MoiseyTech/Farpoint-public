import Foundation

protocol HeightSource {
    func height(_ x: Float, _ y: Float) -> Float
}
extension Elevation: HeightSource {}

/// A continuous height field in metres, sampled by the same camera, shadows and
/// grade-aware path search as the surveyed mountains. The camera faces north.
struct Wilderness: HeightSource {
    enum Shape { case wood, karst, glacier, mesa, crater, dune, spine, sound, estuary, islands, gorge, tarn, headland, skerries }
    enum SkyView { case clear, polar, rings, moons, eclipse, nebula }
    let shape: Shape
    let sky: SkyView
    let seed: Int
    let scale, summit: Float
    let tint, accent: V3
    let weather: Atmosphere
    let sea: Seascape?

    func height(_ east: Float, _ north: Float) -> Float {
        let x = east/scale, y = north/scale
        let radius = hypot(x,y)
        let warp = noise(x*6,y*6,seed)-0.5
        let large = fbm(2.7*x,2.7*y,octaves:5,seed:seed+7)
        let peaks = 1-abs(large*2-1)
        if shape == .islands {
            // A natural headland just beyond the last point on the water.
            let width = 4.8+hash(seed,61)*5
            let angle = 1.4*hash(seed,18)-0.7
            let point = 1-hypot((x+angle*y)*width,(y-0.163)*6.4)
            let beach = point+warp*0.59*smooth(0,0.09,radius)
            let ridge = smooth(0.12,0.48,y+0.14*warp) * (0.24+large*0.89)
            let ridges = fbm(18*x,18*y,octaves:5,seed:seed+18)
            let bank = smooth(0,0.59,beach)*(0.09+0.73*ridges)
            let cape = beach < 0 ? beach : bank
            let land = max(ridge-0.23,cape)
            return land < 0 ? max(-800,land*1000) : land*summit
        }
        let away = smooth(0,0.265,radius)
        let rough = fbm(x*11,y*11,octaves:5,seed:seed+26)-0.5
        let crags = 1-abs(rough*2)
        let bend = x + (0.12+0.12*hash(seed,3))*sin(y*7)*cos(Float(seed))
        let ridge = hypot(bend*1.5,y)
        var core: Float
        var foot: Float = 0.12
        var relief: Float = 0.28
        switch shape {
        case .gorge, .tarn:
            let alpine = shape == .gorge
            let shoulder = 1-1.81*hypot(x + 0.24*y, y)
            let range = 0.79 - 1.48*abs(y-0.23+0.19*sin(x*6))
            let wall = 0.73 - 2*abs(x+0.65+0.23*y)
            core = max(shoulder, range, alpine ? wall : wall*0.69)
            let base = max(core,0.103+0.15*large)
            let bank: Float
            if alpine {
                bank = abs(x+0.293+0.072*sin(y*12)+warp*0.045)-0.027
            } else {
                bank = hypot((x+0.329)*0.86,y+0.147)-0.14+warp*0.087
            }
            let rock = rough*0.43+(peaks-0.6)*0.19+warp*0.35
            let relief = min(1-radius*0.47,base + rock*away)
            let shelf = smooth(0.01,0.231,bank+rough*0.119+warp*0.064)
            let lakeFloor = mix(0.081+0.09*large,relief,max(shelf,smooth(0.154,0.04,radius)))
            let basin = mix(-0.086,alpine ? relief : lakeFloor,smooth(-0.021,alpine ? 0.136 : 0.078,bank))
            return summit * mix(basin,0.06+0.59*large,smooth(0.24,0.73,y))
        case .headland:
            let spine = x-0.47*y-0.081*sin(y*14)
            let neck = 0.129-abs(spine)+0.031*sin(23*y)
            let point = 0.225-hypot(x*0.93,y-0.061)
            let coast = max(neck,point)+0.10*warp+0.039*rough
            let top = min(1-0.6*radius,1-0.97*radius+away*(0.16*warp+0.17*rough))
            let rock = max(0.27,top-0.25*smooth(-0.12,-0.28,y))
            let edge = min(coast,0.28-y,0.76+y)
            let cliff = smooth(0,0.072,edge)*rock + 0.009*smooth(-0.042,0,edge)
            return summit*(cliff+min(0,edge)*0.95)
        case .skerries:
            let shore = y-0.009+warp*0.13*smooth(0,0.12,radius)
            let ridge = 1-abs(y-0.136+0.05*sin(23*x))*3.9-abs(x)*1.15
            let horn = ridge*(0.81+0.51*crags+0.53*warp)+rough*0.4
            return summit*(smooth(0,0.125,shore)*max(horn,0.24*large)+min(0,shore))
        case .wood:
            core = 1-1.27*pow(ridge,0.94)
            core += 0.13*sin(y*17)*sin(x*17)
            foot = 0.18
        case .karst:
            let stacks = smooth(0.51,0.77,noise(x*8+warp,y*7,seed+14))
            core = 1-1.79*radius+0.26*stacks*away
            foot = 0.04+0.47*stacks
            relief = 0.23
        case .glacier:
            core = 1-1.83*hypot(x*0.91,y)+0.11*(peaks-0.5)*away
            foot = 0.21
            relief = 0.48
        case .mesa:
            let rim = hypot(x*1.11,y+0.18*x)
            core = 1-0.54*rim-0.34*smooth(0.13,0.21,rim+warp*0.1)
            core -= 0.21*smooth(0.38,0.46,rim+warp*0.2)
            foot = 0.03
            relief = 0.15
        case .crater:
            let rim = abs(hypot(x+0.129,y-0.019)-0.13)
            core = 1-1.66*rim-0.65*radius-0.46*smooth(0.042,0.11,rim)*smooth(-0.035,0.05,y)
            relief = 0.23
        case .dune:
            let sand = sin(36*y+17*x+warp*2+sin(17*x)*1.63)
            core = 1-1.42*radius+0.059*sand*away
            foot = 0.16+0.061*sand
            relief = 0.067
        case .spine:
            core = 1-1.32*hypot(bend*1.95,y)
            foot = 0.07
            relief = 0.43
        case .estuary:
            let stream = abs(x+0.173-0.083*sin(y*12)+y*0.42+0.082*warp)
            let shore = smooth(0.023,0.208,stream)
            core = (1-1.4*radius)*shore - 0.19*(1-shore)
            foot = 0.29*shore - 0.17
            relief = 0.25
        case .sound:
            let inlet = abs(x+0.29-0.13*sin(9*y))
            core = 1-1.41*radius-0.89*smooth(0.19,0.025,inlet)
            foot = 0.15-0.52*smooth(0.19,0.03,inlet)
            relief = 0.23
        case .islands: preconditionFailure()
        }
        let detail = (crags-0.72)*0.46 + warp*0.71 + (large-0.51)*1.06
        let apron = max(core,foot+0.29*(large-0.51))
        let near = min(1-radius*0.43,apron+detail*relief*smooth(0,0.13,radius))
        let horizon = (0.08+0.81*large+0.35*(peaks-0.7)+0.14*rough)
        let terrain = mix(near,horizon,smooth(0.48,1.18,y+abs(x)*0.42))
        return terrain*summit
    }

    func light(_ source: Sky) -> Sky {
        var s = source
        s.middle *= tint
        s.horizon *= mix(tint,V3(repeating:1),0.29)
        s.ambient *= mix(tint,V3(repeating:1),0.41)
        s.haze *= tint
        if sky != .clear && sky != .polar {
            s.top *= tint*0.026
            s.middle *= 0.13
            s.horizon *= 0.61
            s.stars = max(s.stars,0.66)
        }
        return s
    }

    func heavens(_ base: V3, _ u: Float, _ v: Float, _ hour: Int) -> V3 {
        if sky == .clear { return base }
        let night = 1-Float(hour)*0.19
        let y = v-0.13-0.084*sin(4.7*u+Float(seed))
        if sky == .polar {
            let fold = y+0.057*noise(16*u,v*3,seed)
            let rays = fbm(u*228+v*16,v*4,octaves:3,seed:seed+3)
            let glow = smooth(-0.24,0,fold)*smooth(0.028,-0.012,fold)
            return base+accent*(rays*glow*night*0.54)
        }
        let dust = fbm(u*11,v*8,octaves:5,seed:seed+91)
        let haze = exp(-abs(y+0.19*(dust-0.5))*17)
        var c = base + accent*(haze*dust*dust*(night+0.24)*0.56)
        if sky == .nebula {
            let gas = fbm(u*39,v*23,octaves:4,seed:seed)
            c += V3(0.29,0.32,1.0)*(gas*gas*haze*night)
            return c
        }
        func orb(_ cx: Float, _ cy: Float, _ size: Float, _ ring: Bool, _ color: V3) {
            let a = (u-cx)/size, b = (v-cy)*0.5625/size
            let d = hypot(a,b)
            guard d < 2.4 else { return }
            let radial = hypot(a-b*0.27,(b+a*0.27)*4.35)
            if sky == .eclipse {
                let flare = exp(-abs(1-d)*6.6)+1.5*exp(-abs(1-d)*60)
                c = c*smooth(0.97,1.01,d)+color*flare
                return
            }
            if d <= 1 {
                let z = sqrt(1-d*d)
                let t = noise(a*3.5,b*7,seed)
                let bands = sin(31*b+9*a+t*2.2)*0.08+0.87
                let albedo = mix(color,V3(0.93,0.74,0.59),t*t)*bands
                let lit = max(0,0.34*z-0.79*a-0.53*b)
                c = albedo*(0.026+lit*0.92) + base*0.15 + color*(pow(d,12)*0.14)
            } else {
                c += color*(0.095*exp(10*(1-d)))
            }
            if ring && radial>1.23 && radial<2.18 && (d>1 || b+a*0.27>0) {
                let bands = 0.52+0.25*sin(radial*91)+0.15*cos(radial*46)
                let gap: Float = radial>1.72 && radial<1.83 ? 0.13 : 1
                c = mix(c,color*0.62+V3(0.34,0.26,0.14),bands*gap)
            }
        }
        let middle: Float = seed%2 == 0 ? 0.441 : 0.812
        orb(middle,0.146,sky == .rings ? 0.061 : 0.043,sky == .rings,accent)
        if sky == .moons { orb(middle+0.089,0.089,0.018,false,V3(0.34,0.7,1)) }
        return c
    }

    func surface(_ original: V3, _ hit: Hit, _ h: Float, _ patch: Float, _ snow: Float) -> V3 {
        if hit.tree >= 0 {
            let canopy = noise(hit.x/138,hit.y/138,seed)
            let autumn = smooth(0.22,0.67,patch+canopy*0.26)
            return mix(original,accent*(0.13+hit.top*0.22+canopy*0.16),autumn*0.78)
        }
        if shape == .headland {
            if h < 8 { return V3(0.91,0.84,0.66) }
            let grass = smooth(0.42,0.74,h/summit+0.35*patch)
            return mix(V3(0.42,0.31,0.21),V3(0.24,0.34,0.061),grass)*(0.64+0.79*patch)
        }
        if shape == .dune {
            let light = sin(hit.x*0.19+hit.y*0.33+patch*11)
            return V3(0.69,0.36,0.105)*(0.71+0.42*patch+0.065*light)
        }
        if shape == .mesa {
            // Uneven beds of rock. Regular thin lines across the cliff would look woven.
            let bed = noise(h/104+patch*1.7,2.5,seed)*0.72+noise(h/39+patch*2.3,7.5,seed)*0.28
            return original*(0.79+0.46*smooth(0.24,0.74,bed))
        }
        if shape == .glacier { return original * mix(V3(repeating:1),V3(0.53,0.91,1.23),snow*patch) }
        return original
    }

    func glow(_ color: V3, _ hit: Hit, _ hour: Int, _ water: Bool, _ patch: Float) -> V3 {
        let night = 1-Float(hour)*0.21
        let color = color*(1+0.31*night)
        if shape == .skerries {
            let grey = dot(color,V3(0.24,0.68,0.08))
            return mix(color,V3(0.82,0.95,1.07)*grey,0.76)
        }
        if !water && shape == .headland {
            let grain = noise(hit.x/40,hit.y/65,seed)
            return color + V3(0.096,0.069,0.043)*((1-night)*grain*patch)
        }
        if water && shape == .headland {
            let shelf = smooth(-0.24,-0.015,height(hit.x,hit.y)/summit+0.044*patch)
            return color*V3(0.46,0.86,1.24)+V3(0.015,0.31,0.26)*(shelf*(1-night)*patch*1.8)
        }
        if shape == .crater {
            let vein = abs(noise(hit.x/214,hit.y/214,seed)+patch*0.19-0.608)
            return color+accent*(smooth(0.023,0.003,vein)*0.8*(night+0.46))
        }
        if sky == .nebula || sky == .moons {
            if water { return color+accent*(night*0.72*smooth(0.52,0.78,patch)) }
            if hit.tree>=0 && hash(Int(hit.x),Int(hit.y),seed)>0.965 {
                return color+accent*(hit.top*night*0.63)
            }
        }
        return color
    }
}
