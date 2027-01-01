import SwiftUI

/// Draws the cube as a small 3D object. Each layer is a box: the boxes are drawn from
/// the farthest to the nearest, and only the sides that face the viewer are drawn.
struct CubeView: View {
    let cube: Cube
    var turning: (move: Move, progress: Double)?

    private typealias Vector = SIMD3<Double>

    private static let colors: [Vector] = [
        Vector(0.80, 0.22, 0.20), Vector(0.93, 0.52, 0.20),  // red, orange
        Vector(0.95, 0.95, 0.93), Vector(0.96, 0.80, 0.27),  // white, yellow
        Vector(0.20, 0.60, 0.40), Vector(0.20, 0.42, 0.74),  // green, blue
    ]
    private static let eye = Vector(0, 0, 13)

    var body: some View {
        Canvas { context, size in
            let axis = turning?.move.axis ?? 0
            let angle = turning.map { Double($0.move.turns) * .pi / 2 * $0.progress } ?? 0
            var direction = Vector()
            direction[axis] = 1
            let towardsViewer = Self.camera(direction).z > 0

            for layer in towardsViewer ? [-1, 0, 1] : [1, 0, -1] {
                let layerAngle = layer == turning?.move.layer ? angle : 0
                draw(layer: layer, axis: axis, angle: layerAngle, in: &context, size: size)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityLabel("Rubik's cube")
    }

    private func draw(layer: Int, axis: Int, angle: Double, in context: inout GraphicsContext, size: CGSize) {
        func place(_ v: Vector) -> Vector { Self.camera(Self.rotate(v, axis: axis, angle: angle)) }

        for face in Cube.faces {
            let normalAxis = (0..<3).first { face[$0] != 0 }!
            let normal = Vector(Double(face.x), Double(face.y), Double(face.z))
            let (u, v) = ((normalAxis + 1) % 3, (normalAxis + 2) % 3)

            var center = Vector()
            center[axis] = Double(layer)
            center[normalAxis] += normal[normalAxis] * (normalAxis == axis ? 0.5 : 1.5)

            let turnedNormal = place(normal)
            guard Self.dot(turnedNormal, Self.eye - place(center)) > 0 else { continue }
            let light = 0.86 + 0.14 * max(0, Self.dot(turnedNormal, Vector(0.25, 0.85, 0.46)))

            func quad(_ middle: Vector, _ halfU: Double, _ halfV: Double) -> Path {
                var path = Path()
                path.addLines([(-1.0, -1.0), (1, -1), (1, 1), (-1, 1)].map { a, b in
                    var corner = middle
                    corner[u] += a * halfU
                    corner[v] += b * halfV
                    return Self.project(place(corner), size: size)
                })
                path.closeSubpath()
                return path
            }

            let body = quad(center, u == axis ? 0.5 : 1.5, v == axis ? 0.5 : 1.5)
            context.fill(body, with: .color(Self.color(Vector(0.11, 0.11, 0.12) * light)))
            context.stroke(body, with: .color(Self.color(Vector(0.11, 0.11, 0.12) * light)),
                           style: StrokeStyle(lineWidth: size.width * 0.02, lineJoin: .round))

            for sticker in cube.stickers where sticker.normal == face && sticker.position[axis] == layer {
                var middle = Vector(Double(sticker.position.x), Double(sticker.position.y), Double(sticker.position.z))
                middle += normal * 0.5
                let shape = quad(middle, 0.37, 0.37)
                let color = GraphicsContext.Shading.color(Self.color(Self.colors[sticker.color] * light))
                context.fill(shape, with: color)
                context.stroke(shape, with: color, style: StrokeStyle(lineWidth: size.width * 0.022, lineJoin: .round))
            }
        }
    }

    // MARK: Geometry

    /// The fixed viewing angle: turned to show the right side, tilted to show the top.
    private static func camera(_ v: Vector) -> Vector {
        rotate(rotate(v, axis: 1, angle: -0.68), axis: 0, angle: 0.52)
    }

    /// Same direction as `Cube.rotate`, for any angle.
    private static func rotate(_ vector: Vector, axis: Int, angle: Double) -> Vector {
        let (u, v) = ((axis + 1) % 3, (axis + 2) % 3)
        var result = vector
        result[u] = vector[u] * cos(angle) - vector[v] * sin(angle)
        result[v] = vector[u] * sin(angle) + vector[v] * cos(angle)
        return result
    }

    private static func project(_ v: Vector, size: CGSize) -> CGPoint {
        let scale = size.width / 5.9 * eye.z / (eye.z - v.z)
        return CGPoint(x: size.width / 2 + v.x * scale, y: size.height / 2 - v.y * scale)
    }

    private static func dot(_ a: Vector, _ b: Vector) -> Double { (a * b).sum() }

    private static func color(_ v: Vector) -> Color { Color(red: v.x, green: v.y, blue: v.z) }
}
