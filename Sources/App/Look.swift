import SwiftUI

/// Every colour, size and corner of the app in one place.
enum Look {
    /// Small words over a picture, which may be bright.
    static let onPicture = Color.white.opacity(0.88)
    static let second = Color.white.opacity(0.72), icon = Color.white.opacity(0.72)
    static let card = Color.white.opacity(0.09)
    static let chosen = Color.white.opacity(0.14), quiet = Color.white.opacity(0.055)
    static let inner = 11.0, edge = 14.0
    /// The ground of a large window, where black would be a hole.
    static let graphite = LinearGradient(colors: [Color(red: 0.137, green: 0.145, blue: 0.161), Color(red: 0.082, green: 0.086, blue: 0.098)], startPoint: .top, endPoint: .bottom)
    static let graphiteTop = NSColor(srgbRed: 0.137, green: 0.145, blue: 0.161, alpha: 1)
}

/// The colours that the picture on screen gives to the window around it.
struct Glow: Equatable {
    var left = Color(red: 0.31, green: 0.55, blue: 1), right = Color(red: 0.21, green: 0.82, blue: 0.93), accent = Color.white

    @MainActor static var kept: [String: Glow] = [:]

    @MainActor static func of(_ place: Place?, _ pictures: PlacePictures, light: Double) -> Glow {
        guard let place else { return Glow() }
        let index = min(Place.pictures - 2, max(0, Int(light))), second = light - Double(index) >= 0.5
        let key = "\(place.id)-\(index)-\(second)"
        if let glow = kept[key] { return glow }
        let pair = pictures.pair(place, index, width: .menu)
        guard let image = second ? pair.1 : pair.0, let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return Glow() }
        let w = 32, h = 18
        var px = [UInt8](repeating: 0, count: w * h * 4)
        px.withUnsafeMutableBytes { raw in
            let c = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            c.interpolationQuality = .high
            c.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        /// The strong colours of an area count more than its greys.
        func mix(_ xs: Range<Int>, _ ys: Range<Int>) -> NSColor {
            var sum = (0.0, 0.0, 0.0), whole = 0.0
            for y in ys { for x in xs {
                let i = (y * w + x) * 4, r = Double(px[i]) / 255, g = Double(px[i + 1]) / 255, b = Double(px[i + 2]) / 255
                let weight = 0.02 + pow(max(r, g, b) - min(r, g, b), 1.5)
                sum = (sum.0 + r * weight, sum.1 + g * weight, sum.2 + b * weight); whole += weight
            } }
            return NSColor(srgbRed: sum.0 / whole, green: sum.1 / whole, blue: sum.2 / whole, alpha: 1)
        }
        func lit(_ c: NSColor, _ s: ClosedRange<Double>, _ b: Double) -> Color {
            let s0 = Double(c.saturationComponent)
            return Color(hue: Double(c.hueComponent), saturation: s0 < 0.12 ? s0 : min(s.upperBound, max(s.lowerBound, s0)), brightness: b)
        }
        // The land and water at the lower left, and the sky at the upper right.
        let a = mix(0..<w / 2, h / 2..<h), b = mix(w / 2..<w, 0..<h / 2), all = mix(0..<w, 0..<h)
        let glow = Glow(left: lit(a, 0.55...0.9, 0.85), right: lit(b, 0.5...0.85, 0.85), accent: lit(all, 0.25...0.42, 0.97))
        // Only the hours around the one on screen are worth keeping.
        if kept.count > 8 { kept.removeAll() }
        kept[key] = glow
        return glow
    }
}

/// Black above, and the light of the picture rising from the lower edge.
struct LitSurface: View, Equatable {
    let glow: Glow
    var body: some View {
        GeometryReader { g in
            let r = max(g.size.width * 0.95, 150)
            ZStack {
                Color.black
                RadialGradient(colors: [glow.left, glow.left.opacity(0)], center: UnitPoint(x: 0.02, y: 1.08), startRadius: 0, endRadius: r)
                RadialGradient(colors: [glow.right, glow.right.opacity(0)], center: UnitPoint(x: 0.98, y: 1.08), startRadius: 0, endRadius: r)
                LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black.opacity(0.93), location: 0.42), .init(color: .black.opacity(0.5), location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
        }
    }
}

/// A thin icon. Its name shows in the window at once, a tooltip would take a second to come.
struct LineIcon: View {
    @ObservedObject var window: WindowState
    /// Stays the same when the icon or the name changes under the mouse.
    let id: String
    let icon: String, name: String
    var badge = 0
    var chosen = false
    /// On a picture it needs a dark ground to be seen.
    var onPicture = false
    let action: () -> Void

    var body: some View {
        let pointed = window.pointed == id, size = onPicture ? 28.0 : 32.0
        Button(action: action) {
            Group {
                if icon == PhoneIcon.name { PhoneIcon(size: 16) } else { Image(systemName: icon) }
            }
            .font(.system(size: onPicture ? 12 : 15, weight: onPicture ? .medium : .regular))
            .foregroundStyle(pointed || chosen || onPicture ? .white : Look.icon)
            .overlay(alignment: .topTrailing) {
                if badge > 0 {
                    Text("\(badge)").font(.system(size: 9, weight: .bold)).monospacedDigit().foregroundStyle(.black)
                        .padding(.horizontal, 3).frame(minWidth: 13, minHeight: 13)
                        .background(Gold.color, in: Capsule())
                        .fixedSize().offset(x: 9, y: -5)
                }
            }
            .frame(width: size, height: size)
            .background(onPicture ? .black.opacity(pointed ? 0.6 : 0.38) : .white.opacity(pointed || chosen ? 0.14 : 0),
                        in: RoundedRectangle(cornerRadius: Look.inner - 2))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressDown())
        .onHover { inside in
            if inside { (window.pointed, window.pointedName) = (id, name) }
            else if window.pointed == id { (window.pointed, window.pointedName) = (nil, nil) }
        }
        .accessibilityLabel(name)
        .accessibilityValue(badge > 0 ? "\(badge) today" : "")
    }
}

/// A small button with a word.
struct SoftButton: ButtonStyle {
    var accent: Color?
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold)).lineLimit(1)
            .padding(.horizontal, 12).frame(height: 28)
            .foregroundStyle(accent == nil ? .white : .black)
            .background(accent ?? Look.card, in: RoundedRectangle(cornerRadius: Look.inner - 2))
            .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.7 : 1)
            .contentShape(Rectangle())
    }
}

/// How far along, in fine lines. The ones that are done are lit.
struct FineBar: View {
    let done: Double
    /// Goes on in the color of extra time up to here.
    var more = 0.0
    var color = StatsView.Mark.study
    var height = 16.0

    var body: some View {
        Canvas { context, size in
            let count = Int((size.width + 2) / 4)
            for n in 0..<count {
                let at = (Double(n) + 0.5) / Double(count)
                let paint = at <= done ? color : at <= more ? StatsView.Mark.extra : .white.opacity(0.16)
                context.fill(Path(roundedRect: CGRect(x: Double(n) * 4, y: 0, width: 2, height: size.height), cornerRadius: 1),
                             with: .color(paint))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// The main card of a large window: the place of the journey at its side, melting into black, and its light from below.
struct PlaceCard: ViewModifier {
    @ObservedObject var model: AppModel

    func body(content: Content) -> some View {
        let light = model.journey.light
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack(alignment: .trailing) {
                    LitSurface(glow: Glow.of(model.place, model.pictures, light: light)).equatable()
                    // Small words stand on it, also when the place is bright.
                    LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .center, endPoint: .bottom)
                    if let place = model.place { Backdrop(place: place, pictures: model.pictures, light: light).equatable() }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
