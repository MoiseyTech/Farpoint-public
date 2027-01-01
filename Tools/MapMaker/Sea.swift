import Foundation

// What makes a voyage more than open water: islands to pass between, shallows, boats and a village.
// The islands here are imagined. The coast behind them is real.

struct Isle {
    enum Kind { case tower, hill, rocks, sand }
    /// Middle of the island in the picture (0 to 1, from the upper left), and its width as a part of the picture.
    var u, v, width: Float
    var kind: Kind
    /// Height compared with half its width.
    var tall: Float
    var x: Float = 0, y: Float = 0, radius: Float = 0

    init(_ u: Float, _ v: Float, _ width: Float, _ kind: Kind, _ tall: Float) {
        (self.u, self.v, self.width, self.kind, self.tall) = (u, v, width, kind, tall)
    }

    /// Height above the water in metres at a point, or how deep the water around it is (negative).
    func height(_ px: Float, _ py: Float, away: SIMD2<Float>) -> Float {
        let dx = px - x, dy = py - y, reach = radius * (kind == .sand ? 5 : 3.4)
        guard abs(dx) < reach, abs(dy) < reach else { return -1000 }
        // Longer along the view, because the camera sees it from low above the water.
        let seed = Int(u * 1000) + Int(v * 777)
        let turn = (hash(seed, 1, 95) - 0.5) * 1.2, c = cos(turn), s = sin(turn)
        let along = dx * away.x + dy * away.y, across = dx * away.y - dy * away.x
        let a = (along * c - across * s) / (radius * 1.5), b = (along * s + across * c) / radius
        let size = radius * 0.75
        let rough = fbm(px / size, py / size, octaves: 4, seed: seed) - 0.5
        let inside = 1 - (a * a + b * b).squareRoot() * (1 + rough * 1.3)
        if inside < 0 { return -0.6 - 26 * min(1, -inside / (kind == .sand ? 1.7 : 0.75)) }
        let peaks = fbm(px / size * 2.1, py / size * 2.1, octaves: 4, seed: seed + 9), top = radius * tall
        switch kind {
        case .tower: return top * 0.46 * (0.62 * smooth(0, 0.42, inside) + 0.38 * smooth(0.2, 0.9, inside)) * (0.62 + 0.7 * fbm(px / size, py / size, octaves: 2, seed: seed + 9)) + 2
        case .hill: return top * pow(inside, 1.15) * (0.7 + 0.6 * peaks) + 3 * inside
        case .rocks: return top * smooth(0, 0.5, inside) * max(0.05, peaks * 1.9 - 0.5) + 1.5
        case .sand: return top * smooth(0, 0.8, inside) * (0.4 + peaks) + 6 * inside
        }
    }
}

struct Seascape {
    /// Camera height above the water in metres. From higher up, the water between the islands is seen.
    var above: Float
    /// Where the ship sails, in the picture. The harbour comes last by itself.
    var course: [SIMD2<Float>]
    var isles: [Isle]
    var boats = 8
    /// Houses around the harbour: how many, the lowest and highest ground, and how far away.
    var houses = 60, lowest: Float = 3, highest: Float = 90, spread: Float = 1100
    var roof = V3(0.42, 0.13, 0.07)
    var sail = V3(0.95, 0.93, 0.88)
    /// Optional coastal palette for tiles with a uniform depth offshore.
    var shallows: V3? = nil
}

let seascapes: [String: Seascape] = [
    "santorini": Seascape(above: 1750, course: [SIMD2(0.20, 0.93), SIMD2(0.44, 0.76), SIMD2(0.72, 0.66)], isles: [
        Isle(0.24, 0.66, 0.15, .rocks, 0.40), Isle(0.62, 0.88, 0.13, .rocks, 0.45), Isle(0.90, 0.74, 0.16, .hill, 0.45), Isle(0.05, 0.80, 0.13, .hill, 0.5),
        Isle(0.85, 0.95, 0.15, .rocks, 0.5), Isle(0.40, 0.92, 0.05, .rocks, 0.6), Isle(0.50, 0.68, 0.035, .rocks, 0.7)],
        houses: 260, lowest: 60, highest: 330, spread: 3600, roof: V3(0.10, 0.27, 0.62)),
    "milford": Seascape(above: 1900, course: [SIMD2(0.25, 0.92), SIMD2(0.47, 0.80), SIMD2(0.27, 0.72), SIMD2(0.46, 0.62), SIMD2(0.42, 0.50)], isles: [], boats: 6, houses: 0),
    "borabora": Seascape(above: 1500, course: [SIMD2(0.84, 0.92), SIMD2(0.52, 0.76), SIMD2(0.28, 0.62)], isles: [
        Isle(0.70, 0.70, 0.17, .sand, 0.04), Isle(0.90, 0.64, 0.13, .sand, 0.05), Isle(0.34, 0.80, 0.16, .sand, 0.04), Isle(0.10, 0.70, 0.17, .hill, 0.35),
        Isle(0.56, 0.92, 0.13, .sand, 0.05), Isle(0.12, 0.92, 0.20, .sand, 0.04), Isle(0.46, 0.63, 0.08, .sand, 0.05)], boats: 9, houses: 50, roof: V3(0.36, 0.24, 0.12)),
    "lofoten": Seascape(above: 1400, course: [SIMD2(0.16, 0.92), SIMD2(0.42, 0.78), SIMD2(0.55, 0.62)], isles: [
        Isle(0.28, 0.72, 0.16, .hill, 0.75), Isle(0.64, 0.76, 0.15, .rocks, 0.5), Isle(0.86, 0.70, 0.17, .hill, 0.8), Isle(0.46, 0.92, 0.12, .rocks, 0.4),
        Isle(0.07, 0.72, 0.12, .rocks, 0.5), Isle(0.84, 0.92, 0.22, .hill, 0.45), Isle(0.40, 0.62, 0.05, .rocks, 0.6)], houses: 110, highest: 60, spread: 1800, roof: V3(0.10, 0.09, 0.10)),
    "kotor": Seascape(above: 1900, course: [], isles: [Isle(0.42, 0.72, 0.028, .sand, 0.12), Isle(0.36, 0.76, 0.034, .sand, 0.25)], boats: 8, houses: 150, highest: 110, spread: 2200),
    "halong": Seascape(above: 1500, course: [SIMD2(0.36, 0.92), SIMD2(0.50, 0.83), SIMD2(0.68, 0.73)], isles: [
        Isle(0.24, 0.80, 0.11, .tower, 1.7), Isle(0.68, 0.86, 0.10, .tower, 1.3), Isle(0.36, 0.68, 0.07, .tower, 1.9), Isle(0.10, 0.90, 0.13, .tower, 1.4),
        Isle(0.80, 0.93, 0.12, .tower, 1.6), Isle(0.58, 0.66, 0.045, .tower, 2.3), Isle(0.90, 0.74, 0.06, .tower, 2.2)],
        boats: 11, houses: 0, sail: V3(0.62, 0.22, 0.07)),
    "rio": Seascape(above: 1700, course: [SIMD2(0.16, 0.90), SIMD2(0.42, 0.80), SIMD2(0.62, 0.68)], isles: [
        Isle(0.28, 0.72, 0.12, .hill, 0.7), Isle(0.66, 0.90, 0.13, .hill, 0.6), Isle(0.88, 0.76, 0.12, .tower, 0.9), Isle(0.42, 0.93, 0.09, .rocks, 0.5), Isle(0.07, 0.76, 0.09, .hill, 0.6)],
        houses: 300, highest: 70, spread: 3200, roof: V3(0.55, 0.50, 0.46)),
    "capri": Seascape(above: 1500, course: [SIMD2(0.12, 0.90), SIMD2(0.38, 0.80), SIMD2(0.70, 0.66)], isles: [
        Isle(0.24, 0.70, 0.13, .hill, 0.6), Isle(0.57, 0.92, 0.055, .tower, 2.6), Isle(0.64, 0.89, 0.045, .tower, 3.2), Isle(0.51, 0.95, 0.035, .tower, 2.8),
        Isle(0.88, 0.76, 0.17, .hill, 0.6), Isle(0.08, 0.72, 0.09, .rocks, 0.7), Isle(0.48, 0.66, 0.06, .rocks, 0.6), Isle(0.86, 0.95, 0.12, .rocks, 0.5)],
        boats: 10, houses: 130, highest: 170, spread: 1500, roof: V3(0.50, 0.22, 0.12)),
    "amalfi": Seascape(above: 1500, course: [SIMD2(0.88, 0.90), SIMD2(0.60, 0.78), SIMD2(0.42, 0.64)], isles: [
        Isle(0.72, 0.68, 0.10, .hill, 0.7), Isle(0.80, 0.73, 0.045, .rocks, 0.8), Isle(0.40, 0.80, 0.14, .hill, 0.55), Isle(0.14, 0.74, 0.13, .hill, 0.6), Isle(0.60, 0.93, 0.09, .rocks, 0.6),
        Isle(0.12, 0.93, 0.18, .hill, 0.4), Isle(0.94, 0.70, 0.08, .rocks, 0.7), Isle(0.25, 0.66, 0.05, .rocks, 0.7)],
        boats: 10, houses: 220, highest: 190, spread: 1900, roof: V3(0.50, 0.20, 0.10)),
    "capetown": Seascape(above: 1900, course: [SIMD2(0.16, 0.92), SIMD2(0.34, 0.76), SIMD2(0.62, 0.68)], isles: [
        Isle(0.16, 0.72, 0.17, .sand, 0.08), Isle(0.56, 0.80, 0.13, .rocks, 0.4), Isle(0.86, 0.72, 0.14, .hill, 0.4), Isle(0.40, 0.93, 0.10, .rocks, 0.4), Isle(0.84, 0.92, 0.18, .hill, 0.35), Isle(0.44, 0.64, 0.05, .rocks, 0.5)],
        houses: 320, highest: 90, spread: 3500, roof: V3(0.45, 0.36, 0.30)),
    "elnido": Seascape(above: 1500, course: [SIMD2(0.16, 0.90), SIMD2(0.44, 0.76), SIMD2(0.36, 0.62)], isles: [
        Isle(0.28, 0.72, 0.09, .tower, 1.8), Isle(0.60, 0.72, 0.11, .tower, 1.7), Isle(0.46, 0.95, 0.10, .tower, 1.2), Isle(0.82, 0.74, 0.13, .tower, 1.5), Isle(0.72, 0.92, 0.15, .sand, 0.05),
        Isle(0.06, 0.76, 0.07, .tower, 2.0), Isle(0.50, 0.63, 0.04, .tower, 2.2), Isle(0.93, 0.90, 0.08, .tower, 1.7)], boats: 9, houses: 50, roof: V3(0.36, 0.24, 0.12)),
    "phiphi": Seascape(above: 1200, course: [SIMD2(0.14, 0.92), SIMD2(0.40, 0.78), SIMD2(0.72, 0.68)], isles: [
        Isle(0.22, 0.74, 0.11, .tower, 1.8), Isle(0.44, 0.92, 0.09, .tower, 1.6), Isle(0.54, 0.68, 0.05, .tower, 2.2), Isle(0.60, 0.85, 0.12, .sand, 0.05), Isle(0.06, 0.70, 0.07, .tower, 2.0), Isle(0.36, 0.66, 0.05, .tower, 2.0)],
        boats: 9, houses: 40, roof: V3(0.36, 0.24, 0.12)),
    "napali": Seascape(above: 1500, course: [SIMD2(0.12, 0.92), SIMD2(0.42, 0.80), SIMD2(0.66, 0.66)], isles: [
        Isle(0.24, 0.72, 0.13, .hill, 0.9), Isle(0.62, 0.88, 0.12, .tower, 0.8), Isle(0.86, 0.74, 0.16, .hill, 0.8), Isle(0.42, 0.93, 0.14, .sand, 0.05), Isle(0.07, 0.74, 0.07, .rocks, 0.8),
        Isle(0.82, 0.94, 0.18, .sand, 0.04), Isle(0.48, 0.66, 0.04, .tower, 1.8)], boats: 8, houses: 30, roof: V3(0.36, 0.24, 0.12)),
    "stromboli": Seascape(above: 1350, course: [SIMD2(0.14, 0.92), SIMD2(0.42, 0.80), SIMD2(0.72, 0.70)], isles: [
        Isle(0.20, 0.70, 0.17, .hill, 0.75), Isle(0.60, 0.90, 0.05, .tower, 1.4), Isle(0.88, 0.70, 0.15, .hill, 0.8), Isle(0.40, 0.93, 0.13, .rocks, 0.5), Isle(0.84, 0.93, 0.19, .hill, 0.45), Isle(0.42, 0.66, 0.05, .rocks, 0.7), Isle(0.66, 0.94, 0.035, .rocks, 0.8)],
        houses: 110, highest: 70, spread: 1300, roof: V3(0.62, 0.58, 0.52)),
    "sanfrancisco": Seascape(above: 1700, course: [SIMD2(0.86, 0.90), SIMD2(0.58, 0.80), SIMD2(0.50, 0.64)], isles: [
        Isle(0.68, 0.70, 0.09, .rocks, 0.6), Isle(0.40, 0.88, 0.12, .hill, 0.45), Isle(0.42, 0.66, 0.05, .hill, 0.6), Isle(0.66, 0.94, 0.09, .rocks, 0.5), Isle(0.88, 0.74, 0.12, .hill, 0.45)],
        boats: 12, houses: 420, highest: 120, spread: 4200, roof: V3(0.42, 0.38, 0.36)),
    "mutrah": Seascape(above: 1600, course: [SIMD2(0.10, 0.91), SIMD2(0.36, 0.75), SIMD2(0.78, 0.64)], isles: [
        Isle(0.15, 0.68, 0.18, .hill, 0.37), Isle(0.38, 0.93, 0.13, .hill, 0.46), Isle(0.54, 0.63, 0.10, .rocks, 0.5),
        Isle(0.67, 0.86, 0.17, .rocks, 0.3), Isle(0.93, 0.75, 0.11, .hill, 0.65), Isle(0.84, 0.92, 0.07, .rocks, 0.56)],
        boats: 7, houses: 220, highest: 100, spread: 2200, roof: V3(0.69, 0.54, 0.39), shallows: V3(0.12, 0.50, 0.41)),
    "ladigue": Seascape(above: 1310, course: [SIMD2(0.9, 0.91), SIMD2(0.63, 0.78), SIMD2(0.4, 0.75), SIMD2(0.29, 0.64), SIMD2(0.36, 0.52)], isles: [
        Isle(0.10, 0.61, 0.19, .sand, 0.04), Isle(0.19, 0.91, 0.15, .rocks, 0.39), Isle(0.41, 0.92, 0.12, .sand, 0.08),
        Isle(0.5, 0.59, 0.15, .rocks, 0.33), Isle(0.84, 0.66, 0.18, .hill, 0.44), Isle(0.68, 0.94, 0.18, .sand, 0.035)],
        boats: 6, houses: 58, highest: 70, spread: 1250, roof: V3(0.5, 0.12, 0.045), shallows: V3(0.13, 0.7, 0.54)),
    "miyajima": Seascape(above: 900, course: [SIMD2(0.08, 0.92), SIMD2(0.31, 0.66), SIMD2(0.58, 0.76), SIMD2(0.75, 0.59)], isles: [
        Isle(0.13, 0.61, 0.18, .hill, 0.69), Isle(0.48, 0.93, 0.15, .hill, 0.46), Isle(0.50, 0.56, 0.12, .rocks, 0.31),
        Isle(0.89, 0.78, 0.14, .hill, 0.86), Isle(0.30, 0.94, 0.07, .rocks, 0.38)],
        boats: 6, houses: 73, highest: 70, spread: 1050, roof: V3(0.19, 0.15, 0.17), sail: V3(0.86, 0.22, 0.05), shallows: V3(0.09, 0.36, 0.38)),
    "ushuaia": Seascape(above: 1440, course: [SIMD2(0.91, 0.92), SIMD2(0.69, 0.83), SIMD2(0.42, 0.78), SIMD2(0.31, 0.66), SIMD2(0.39, 0.56)], isles: [
        Isle(0.14, 0.9, 0.14, .hill, 0.3), Isle(0.55, 0.64, 0.11, .rocks, 0.29), Isle(0.37, 0.93, 0.15, .rocks, 0.25),
        Isle(0.83, 0.66, 0.21, .hill, 0.38), Isle(0.71, 0.94, 0.07, .rocks, 0.29), Isle(0.277, 0.775, 0.055, .rocks, 0.4)],
        boats: 6, houses: 225, highest: 130, spread: 2200, roof: V3(0.52, 0.085, 0.035), shallows: V3(0.096, 0.31, 0.35)),
]
