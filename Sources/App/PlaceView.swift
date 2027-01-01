import SwiftUI

/// Keeps the pictures of the current place, and only the ones on screen.
@MainActor
final class PlacePictures {
    private let folder: URL
    /// By the width they were loaded at.
    private var loaded: [Int: [String: NSImage]] = [:]

    enum Width: Int { case menu = 480, small = 1280, full = 0 }

    init(folder: URL) { self.folder = folder }

    func release(_ width: Width) { loaded[width.rawValue] = nil }

    /// The picture at the index and the one after it. Only these two are kept, separately for each window.
    func pair(_ place: Place, _ index: Int, width: Width) -> (NSImage?, NSImage?) {
        let names = [index, index + 1].map { "\(place.id)-\($0)" }
        var kept = (loaded[width.rawValue] ?? [:]).filter { names.contains($0.key) }
        guard kept.count < 2 else { return (kept[names[0]], kept[names[1]]) }
        for name in names where kept[name] == nil {
            let url = folder.appendingPathComponent(name + ".heic")
            kept[name] = width == .full ? NSImage(contentsOf: url) : reduced(url, width: width.rawValue)
        }
        loaded[width.rawValue] = kept
        return (kept[names[0]], kept[names[1]])
    }

    private let small = NSCache<NSString, NSImage>()

    /// A small morning picture for the collection.
    func thumbnail(_ id: String) -> NSImage? {
        if let image = small.object(forKey: id as NSString) { return image }
        guard let image = reduced(folder.appendingPathComponent("\(id)-4.heic"), width: 112) else { return nil }
        small.setObject(image, forKey: id as NSString)
        return image
    }

    private func reduced(_ url: URL, width: Int) -> NSImage? {
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: width] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let picture = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return NSImage(cgImage: picture, size: .zero)
    }
}

/// The place, the light of the hour, and the glowing trail so far. Fills any size it is given.
struct PlaceView: View {
    let place: Place
    let pictures: PlacePictures
    let segments: Int
    let progress: Double
    /// Which of the pictures are showing, from 0 (night) to 4 (day).
    let light: Double
    /// On a break at a stop: the picture shows a camp there.
    var isResting = false
    /// Names and distances along the trail, for the large window.
    var labels = false
    /// The lower edge melts into the window. The trail stays whole.
    var melts = false
    var width = PlacePictures.Width.menu

    var body: some View {
        GeometryReader { space in
            // A journey can span the entire map. Keep both ends visible on a 16:10 display.
            let size = labels ? Self.mapSize(space.size) : space.size
            ZStack {
                LightView(place: place, pictures: pictures, width: labels ? .full : width, light: light)
                    .mask { LinearGradient(stops: melts ? [.init(color: .black, location: 0.64), .init(color: .black.opacity(0.5), location: 0.87), .init(color: .clear, location: 1)] : [.init(color: .black, location: 0)], startPoint: .top, endPoint: .bottom) }
                TrailView(place: place, segments: segments, isResting: isResting, labels: labels, progress: progress)
            }
            .frame(width: size.width, height: size.height)
            .position(x: space.size.width / 2, y: space.size.height / 2)
        }
        .clipped()
        .accessibilityElement()
        .accessibilityLabel("\(place.name), \(place.distance(at: progress))")
    }

    static func mapSize(_ size: CGSize) -> CGSize {
        CGSize(width: min(size.width, size.height * 2), height: min(size.height, size.width * 0.67))
    }
}

/// Only the picture, quiet enough to write on.
struct Backdrop: View, Equatable {
    let place: Place
    let pictures: PlacePictures
    let light: Double

    nonisolated static func == (a: Backdrop, b: Backdrop) -> Bool { a.place.id == b.place.id && a.light == b.light }

    var body: some View {
        GeometryReader { space in
            let width = min(space.size.width * 0.62, 460), height = width * 9 / 16
            LightView(place: place, pictures: pictures, width: .menu, light: light)
                .frame(width: width, height: height)
                // The land is the face of a place, not its sky.
                .offset(y: -max(0, height - space.size.height) * 0.45)
                .frame(width: width, height: space.size.height, alignment: .top)
                .clipped()
                .mask { LinearGradient(colors: [.clear, .black.opacity(0.9)], startPoint: .leading, endPoint: .trailing) }
                .mask { LinearGradient(stops: [.init(color: .black, location: 0.3), .init(color: .black.opacity(0.12), location: 0.8), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .accessibilityHidden(true)
    }
}

/// The clock redraws the window every second, and the picture only has to follow when the journey does.
extension PlaceView: Equatable {
    nonisolated static func == (a: PlaceView, b: PlaceView) -> Bool {
        a.place.id == b.place.id && a.segments == b.segments && a.progress == b.progress && a.light == b.light
            && a.isResting == b.isResting && a.labels == b.labels && a.melts == b.melts && a.width == b.width
    }
}

/// Two neighbouring pictures, one fading over the other. It follows the light through an animation,
/// so passing a picture never jumps, in either direction.
private struct LightView: View, Animatable {
    let place: Place
    let pictures: PlacePictures
    let width: PlacePictures.Width
    var light: Double

    var animatableData: Double {
        get { light }
        set { light = newValue }
    }

    var body: some View {
        let index = min(Place.pictures - 2, max(0, Int(light)))
        let pair = pictures.pair(place, index, width: width)
        ZStack {
            if let image = pair.0 { Image(nsImage: image).resizable().interpolation(.high) }
            if let image = pair.1 { Image(nsImage: image).resizable().interpolation(.high).opacity(light - Double(index)) }
        }
    }
}

/// The trail is drawn over the picture, so it can glide between steps.
private struct TrailView: View, Animatable {
    let place: Place
    let segments: Int
    let isResting: Bool
    let labels: Bool
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    static let gold = Color(red: 1, green: 0.80, blue: 0.42)

    var body: some View {
        Canvas { context, size in
            // Thin lines on a large picture, thicker ones on the small picture.
            let unit = max(size.width / 1300, 0.62)
            func spot(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * size.width, y: p.y * size.height) }
            func line(_ a: Double, _ b: Double) -> Path {
                var path = Path()
                path.addLines(place.trail(from: a, to: b).map(spot))
                return path
            }
            func disc(_ p: CGPoint, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)) }

            if progress < 1 {
                // A journey may start in broad daylight, where white dots alone get lost.
                context.stroke(line(progress, 1), with: .color(.black.opacity(0.38)),
                               style: StrokeStyle(lineWidth: 4 * unit, lineCap: .round, dash: [0.1, 7 * unit]))
                context.stroke(line(progress, 1), with: .color(place.profile == true ? Self.gold.opacity(0.68) : .white.opacity(0.9)),
                               style: StrokeStyle(lineWidth: 2.2 * unit, lineCap: .round, dash: [0.1, 7 * unit]))
            }
            if progress > 0 {
                let walked = line(0, progress)
                context.drawLayer { glow in
                    glow.addFilter(.blur(radius: 6 * unit))
                    glow.stroke(walked, with: .color(Self.gold.opacity(0.85)),
                                style: StrokeStyle(lineWidth: 6 * unit, lineCap: .round, lineJoin: .round))
                }
                context.stroke(walked, with: .color(Self.gold), style: StrokeStyle(lineWidth: 3 * unit, lineCap: .round, lineJoin: .round))
                context.stroke(walked, with: .color(Color(red: 1, green: 0.95, blue: 0.82)),
                               style: StrokeStyle(lineWidth: 1.1 * unit, lineCap: .round, lineJoin: .round))
            }

            let way = labels ? place.trail(from: 0, to: 1).map(spot) : []
            let next = Int(progress * Double(segments) + 0.0001) + 1
            // Resting between two stops gets a label of its own.
            let between = isResting && abs(progress * Double(segments) - (progress * Double(segments)).rounded()) > 0.001
            // The names that matter most come first. A name that would cover one of them stays out.
            // The state of the session stands in an upper corner.
            var taken = [CGRect(x: place.hasGoalInCorner ? size.width - 470 * unit : 0, y: 0, width: 470 * unit, height: (place.hasGoalInCorner ? 300 : 275) * unit)]
            let order = (between ? [-1] : []) + [Int((progress * Double(segments)).rounded()), segments, next, 0]
            let stops = Array(0...segments) + (between ? [-1] : [])
            for stop in stops.sorted(by: { (order.firstIndex(of: $0) ?? 9, $0) < (order.firstIndex(of: $1) ?? 9, $1) }) {
                let at = stop < 0 ? progress : Double(stop) / Double(segments), p = spot(place.point(at: at)), reached = progress >= at - 0.0001
                let isSummit = stop == segments, isHere = isResting && abs(at - progress) < 0.0001
                if isSummit && !place.isVoyage && place.landmarks != nil {
                    var pole = Path()
                    let top = CGPoint(x: p.x, y: p.y - min(26 * unit, p.y * 0.65))
                    pole.move(to: p)
                    pole.addLine(to: top)
                    context.stroke(pole, with: .color(.white.opacity(0.85)), lineWidth: unit)
                    var flag = Path()
                    flag.addLines([top, CGPoint(x: top.x + 15 * unit, y: top.y + 5 * unit),
                                   CGPoint(x: top.x, y: top.y + 10 * unit)])
                    flag.closeSubpath()
                    context.fill(flag, with: .color(Self.gold))
                }
                context.fill(disc(p, 3.4 * unit), with: .color(.black.opacity(0.35)))
                context.fill(disc(p, 2.5 * unit), with: .color(reached ? Self.gold : .white))
                // A long climb has many camps, so only the next one gets its name.
                guard labels, segments <= 4 || stop == 0 || isSummit || stop == next || isHere else { continue }

                let left = !isSummit && p.x > 170 * unit && labelGoesLeft(of: p, way, unit) || p.x > size.width - 199 * unit
                let rise: CGFloat = place.profile == true && !left ? 52 : 16
                let end = CGPoint(x: p.x + (left ? -26 : 26) * unit, y: max(22 * unit, p.y - rise * unit))
                let room = CGRect(x: end.x + (left ? -105 : 5) * unit, y: end.y - 14 * unit, width: 100 * unit, height: 28 * unit)
                guard !taken.contains(where: room.intersects) else { continue }
                taken.append(room)
                var leader = Path()
                leader.addLines([p, end])
                context.stroke(leader, with: .color(.white.opacity(0.7)), lineWidth: 0.8 * unit)
                let title = (isHere && place.landmarks == nil) || stop < 0 ? "YOU ARE HERE" : place.stopTitle(stop, of: segments).uppercased()
                let text = Text("\(title)\n\(place.distance(at: at).uppercased())")
                    .font(.system(size: 11.5 * unit, weight: isSummit || isHere ? .semibold : .regular))
                    .tracking(1.6 * unit)
                    .foregroundColor(isHere ? Self.gold : .white)
                context.drawLayer { layer in
                    layer.addFilter(.shadow(color: .black.opacity(0.8), radius: 1.5 * unit))
                    layer.addFilter(.shadow(color: .black.opacity(0.8), radius: 5 * unit))
                    layer.draw(text, at: CGPoint(x: end.x + (left ? -5 : 5) * unit, y: end.y), anchor: left ? .trailing : .leading)
                }
            }

            let here = spot(place.point(at: progress))
            // Arriving shines.
            let shine = (progress >= 1 ? 64 : isResting ? 48 : 26) * unit
            context.fill(disc(here, shine), with: .radialGradient(
                Gradient(colors: [Self.gold.opacity(0.85), Self.gold.opacity(0.25), Self.gold.opacity(0)]),
                center: here, startRadius: 0, endRadius: shine))
            if isResting {
                context.stroke(disc(here, 24 * unit), with: .color(Self.gold), lineWidth: 1.6 * unit)
            }
            if isResting && !place.sails(at: progress) {
                drawTent(context, at: here, size: 14 * unit)
            } else if place.sails(at: progress) {
                let ahead = place.point(at: min(1, progress + 0.02)).x - place.point(at: max(0, progress - 0.02)).x
                drawShip(context, at: here, size: 15 * unit, facing: ahead < 0 ? -1 : 1)
            } else {
                context.fill(disc(here, 5.5 * unit), with: .color(Color(red: 1, green: 0.96, blue: 0.86)))
            }
        }
    }

    private func drawTent(_ context: GraphicsContext, at p: CGPoint, size: Double) {
        func shape(_ points: [(Double, Double)]) -> Path {
            var path = Path()
            path.addLines(points.map { CGPoint(x: p.x + $0.0 * size, y: p.y + $0.1 * size) })
            path.closeSubpath()
            return path
        }
        context.drawLayer { layer in
            layer.addFilter(.shadow(color: .black.opacity(0.45), radius: size * 0.12, y: size * 0.06))
            layer.fill(shape([(0, -0.95), (1.15, 0.5), (-1.15, 0.5)]), with: .color(Color(red: 0.93, green: 0.42, blue: 0.20)))
            layer.fill(shape([(0, -0.5), (0.42, 0.5), (-0.42, 0.5)]), with: .color(Color(red: 1, green: 0.93, blue: 0.70)))
        }
    }

    /// A small sailing boat that floats on the point.
    private func drawShip(_ context: GraphicsContext, at p: CGPoint, size: Double, facing: Double) {
        func shape(_ points: [(Double, Double)]) -> Path {
            var path = Path()
            path.addLines(points.map { CGPoint(x: p.x + $0.0 * size * facing, y: p.y + $0.1 * size) })
            path.closeSubpath()
            return path
        }
        let sail = Color(red: 1, green: 0.97, blue: 0.90)
        context.drawLayer { layer in
            layer.addFilter(.shadow(color: .black.opacity(0.45), radius: size * 0.12, y: size * 0.06))
            layer.fill(shape([(-0.75, -0.18), (0.95, -0.18), (0.55, 0.22), (-0.55, 0.22)]), with: .color(Color(red: 0.42, green: 0.20, blue: 0.12)))
            layer.fill(shape([(0.02, -1.75), (0.02, -0.28), (-0.72, -0.28)]), with: .color(sail))
            layer.fill(shape([(0.12, -1.45), (0.88, -0.28), (0.12, -0.28)]), with: .color(Self.gold))
        }
    }

    /// Whether the trail leaves more room for a label on the left of a stop than on the right.
    private func labelGoesLeft(of p: CGPoint, _ way: [CGPoint], _ unit: Double) -> Bool {
        func covered(_ x: Double) -> Int {
            let label = CGRect(x: x, y: p.y - 36 * unit, width: 74 * unit, height: 40 * unit)
            return way.filter(label.contains).count
        }
        return covered(p.x - 102 * unit) < covered(p.x + 28 * unit)
    }
}
