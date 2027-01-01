import Foundation

/// Illustrated settings. Distances and heights belong to the miniature, not a survey.
enum World {
    case paris, inca, heaven, himeji, dunes, pearl, lavender, wall, inari, loire
    case tokyo, rice, caldera, agra, empire, tuscany, khmer, fairy, bulbs, ziggurat

    var rural: Bool {
        switch self {
        case .paris, .pearl, .empire, .tokyo, .heaven, .himeji, .caldera, .agra: return false
        default: return true
        }
    }

    var trees: Int {
        switch self {
        case .dunes, .ziggurat: return 0
        case .inari, .wall, .khmer: return 46000
        case .bulbs, .fairy, .rice: return 2200
        default: return 8200
        }
    }

    var path: V3 {
        switch self {
        case .dunes, .ziggurat: return V3(0.56,0.25,0.084)
        case .wall, .inca: return V3(0.39,0.35,0.28)
        default: return V3(0.56,0.39,0.218)
        }
    }

    func settled(_ p: XY, _ t: Float, _ density: Float) -> Bool {
        switch self {
        case .dunes, .ziggurat, .inca, .wall, .khmer: return false
        case .inari: return p.y < 230 && density > 0.36
        case .bulbs, .rice, .lavender, .tuscany: return density > 0.64 && t > 0.33
        default: return density > 0.53
        }
    }

    func grove(_ p: XY, _ i: Int, _ seed: Int) -> Bool {
        let clump = noise(p.x/84,p.y/110,seed)
        switch self {
        case .inari, .khmer, .wall: return clump > 0.22
        case .inca: return abs(p.x) > 330 || p.y > 720
        case .bulbs, .rice, .lavender: return clump > 0.73
        default: return clump > 0.56 || i%10 == 0
        }
    }

    // Signed distance from the waterline and local elevation in model metres.
    func relief(_ x: Float, _ y: Float, _ n: Float, _ gate: XY) -> (Float,Float) {
        let v = max(0,y), w = n-0.5
        var bank: Float = 500
        var rise: Float = 5 + 0.058*v + 12*n
        var summit: Float = 74
        var behind: Float = 0
        switch self {
        case .paris:
            bank = abs(y-290-0.26*x-52*sin(x/192))-62
            rise = 6+v*0.021+5*n
            summit = 36
        case .inca:
            let spine = 1-smooth(160,620,abs(x-84*sin(y/122)))
            rise = (0.157*v + 8*n + 8*sin(x/116))*spine + 9
            rise = terraces(rise,7)
            summit = 129
            behind = peak(x-125,y-963,227,n)*182 + peak(x+455,y-1111,310,n)*116
        case .heaven:
            bank = abs(y-202+35*sin(x/135))-21
            rise = 5+0.041*v+6*n
            summit = 58
        case .himeji:
            bank = abs(hypot((x-160)*0.78,y-632)-337+25*sin(x/64))-34
            rise = 9+14*n+0.087*v
            summit = 108
        case .dunes, .ziggurat:
            let s = self == .dunes ? x+0.54*y : y-0.59*x
            let wind = s/34+1.9*sin((x-y)/127)+(self == .dunes ? 1.5 : 0.41)*w
            let crest = 1-sqrt(max(0,0.5+0.5*cos(wind)))
            rise = v*0.065 + (12+n*18)*crest + 8*n
            summit = 101
            behind = 34*n*smooth(710,1020,y)
        case .pearl:
            bank = abs(x+124-179*sin(y/188))-104
            rise = 5+0.014*v+7*n
            summit = 32
        case .lavender:
            rise = 19+0.105*v+13*sin(x/146+y/79)+n*17
            summit = 122
        case .wall:
            rise = 20+0.161*v+sin(x/116+y/96)*19+27*w
            summit = 165
            behind = smooth(680,925,y)*(174*n+74*sin(x/101))
        case .inari:
            bank = abs(x+322-80*cos(y/144))-28
            rise = 0.172*v + 20*n + 14*sin(x/105)
            summit = 166
        case .loire:
            bank = abs(y-375-0.11*x+47*cos(x/141))-68
            rise = v*0.058+8+21*n
        case .tokyo:
            bank = min(abs(x+198+103*sin(y/206))-39,abs(y-248-0.31*x)-22)
            summit = 68
        case .rice:
            rise = terraces(32+0.136*v+18*cos(x/137+y/81)+18*n,6)
            summit = 158
        case .caldera:
            bank = x+226-y*0.35+80*sin(y/99)+104*w
            rise = 7+smooth(0,275,bank)*(38+12*n)+0.149*v
            summit = 166
        case .agra:
            bank = min(y-63-x*0.32,abs(x-212)-17+max(0,abs(y-382)-138))
            rise = 6+v*0.034+n*10
            summit = 56
        case .empire:
            bank = min(x+443-y*0.36,544-x-y*0.18)
            rise = 4+v*0.02+9*n
            summit = 37
        case .tuscany:
            rise = 26+0.099*v+17*cos(x/127-y/93)+14*n
            summit = 133
        case .khmer:
            bank = abs(max(abs(x-190)*0.84,abs(y-625))-355)-58+14*w
            rise = 7+0.05*v+13*n
        case .fairy:
            rise = 9+0.084*v+36*n+8*sin(y/64)
            summit = 117
        case .bulbs:
            // The long canal bends and narrows in the distance.
            let far = max(0,y-640)
            bank = min(abs(x+129-0.24*y+far*far*0.0011)-33*(1-0.94*smooth(700,1090,y)),abs(y+0.21*x-461)-22)
            rise = 3+0.018*v+4*n
            summit = 29
        }
        let apron = smooth(167,58,hypot(x-gate.x,y-gate.y-36))
        let slope = min(summit-5,4+max(0,rise)*smooth(0,133,bank))
        let hills = (self == .khmer ? smooth(0,145,bank) : 1)*smooth(748,1125,y)*(trees == 0 ? 0 : (self == .bulbs ? n*9 : (rural ? n*118 : n*52)))
        return (bank, (mix(slope,summit,apron)+hills+behind)*(1-smooth(1180,1360,y)))
    }

    private func peak(_ x: Float, _ y: Float, _ width: Float, _ n: Float) -> Float {
        let d = hypot(x,y)/width
        return smooth(1.3,0,d)*(0.61+n*0.65)
    }

    private func terraces(_ h: Float, _ step: Float) -> Float {
        let t = h/step
        return step*(floor(t)+smooth(0.62,1,t-floor(t)))
    }

    func soil(_ x: Float, _ y: Float, _ h: Float, _ n: Float, _ patch: Float, _ green: V3) -> V3 {
        var color = mix(green*0.52,green*1.55,n)
        switch self {
        case .inca, .rice:
            let t = h/(self == .rice ? 6 : 7)
            let lip = abs(t-t.rounded())
            let ledge = self == .inca ? V3(0.165,0.201,0.068) : green*0.31
            color = mix(color,ledge,smooth(0.04,0.19,lip))
            if self == .inca && (abs(x)>330 || y>705) { color = green*0.48 }
            if self == .rice && sin(t*2.1)>0.42 { color = mix(color,V3(0.23,0.45,0.47),0.66) }
        case .dunes, .ziggurat:
            let sand = self == .dunes ? V3(0.94,0.49,0.168) : V3(0.72,0.233,0.096)
            let ripple = sin(x*0.82+y*0.9+patch*5)
            color = sand*(0.6+0.7*n+0.048*ripple)
        case .lavender, .tuscany, .bulbs:
            let field = y+x*0.21+(self == .bulbs ? 0 : 60*cos(x/187+y/122))
            let parcel = Int(floor(field/72))
            let hue = noise(Float(parcel),floor((x-y*0.26)/255),194)
            let line = sin(field*0.43)
            if self == .lavender {
                let flowers = mix(V3(0.12,0.023,0.42),V3(0.52,0.165,0.84),hue)
                color = mix(green*0.48,flowers,smooth(-0.88,0.11,line))
            } else if self == .bulbs {
                let bands = [V3(0.78,0.03,0.073),V3(0.97,0.54,0.04),V3(0.95,0.31,0.62),V3(0.71,0.09,0.32),V3(0.89,0.87,0.66)]
                color = bands[min(4,Int(hue*5))]*(0.72+line*0.21)
            } else {
                color = mix(green,V3(0.78,0.49,0.096),hue)*(0.79+0.15*line)
            }
            if abs(field-Float(parcel)*72)<4 || hue<0.13 { color = green }
        case .fairy: color = mix(V3(0.71,0.39,0.24),green,smooth(0.48,0.71,n))
        default: break
        }
        return color * (0.79+0.41*patch)
    }
}
