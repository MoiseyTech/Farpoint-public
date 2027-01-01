import Foundation

enum Cover { case conifers, jungle }

/// A climb ends on a summit. A voyage ends at a harbour, and its coordinates are the harbour's.
struct Mountain {
    var id: String
    var name: String
    var place: String
    var lat: Double, lon: Double
    /// Official height of the summit in metres.
    var height: Float
    /// Where the camera stands: compass direction seen from the summit, distance and height above it (metres).
    var from: Float, distance: Float, above: Float
    var fov: Float = 46
    /// Moves the summit away from the middle of the picture, in degrees (right, up).
    var shift: SIMD2<Float> = SIMD2(6, 7)
    /// Start of the climb: compass direction and distance from the summit.
    var start: SIMD2<Float>
    var snowline: Float, treeline: Float
    /// Top of the clouds that fill the valleys.
    var clouds: Float
    /// Sun direction relative to the view: positive is from the right.
    var sun: Float = 75
    var stretch: Float = 1.2
    var isVoyage = false
    /// Ground below sea level is drawn as sea.
    var hasSea = false
    var cover = Cover.conifers
    /// Trees in red and gold.
    var autumn = false
    /// Cuts off towers that are only faults in the data.
    var ceiling: Float = 9000
    /// How much steeper than usual the snow holds.
    var cling: Float = 0
    var rock = V3(1, 1, 1)
    /// Colours of the low ground, from the shaded to the dry parts.
    var soil = V3(0.095, 0.150, 0.075), dry = V3(0.26, 0.26, 0.11)
    var relief: Float = 1, treeScale: Float = 1
    /// New journeys name their start and both third-way stops.
    var landmarks: [String] = []
    /// Optional visible bends for a climb, in a 400 × 225 proof. The summit is added automatically.
    var bends: [SIMD2<Float>] = []
    /// The walk ends at its last bend, at the foot of a wall that nobody walks up.
    var endsBelow = false
    /// How far a ray moves for every metre above the ground. Smaller finds thin edges and draws slower.
    var stride: Float = 0.38
    /// Smooths torn edges in the data over this many metres.
    var rounding: Float = 0
    /// Hills near the camera are lowered towards this height, so they do not hide the climb.
    var clearing: Float = 0
    /// Breaks up long smears of snow and rock on a slope close to the camera, from 0 to 1.
    var grain: Float = 0
    var tower: Tower? = nil
    /// After the harbour a voyage can go on by foot, along these points of a 400 × 225 proof.
    var ashore: [SIMD2<Float>] = []
    /// Favour longer traverses and a gentler grade where the slopes allow them.
    var gentleApproach = false
    var realm: Realm? = nil
    var wild: Wilderness? = nil
}

/// A rock tower with steep walls of stone columns, which the elevation data is too coarse to show.
struct Tower {
    /// Middle of the tower in metres east and north of the coordinates, and its radius at the foot.
    var x: Float, y: Float, radius: Float
    /// Height of the foot of the walls and of the top, in metres.
    var foot: Float, top: Float
    var columns: Float

    /// Which column a point belongs to, and how deep in the gap between two columns it is (0 to 1).
    private func column(_ px: Float, _ py: Float) -> (Int, Float) {
        let around = (atan2(py - y, px - x) / (2 * .pi) + 0.5) * columns
        let a = around + (noise(around * 0.7, 3, 121) - 0.5) * 0.9
        let part = a - a.rounded(.down)
        return (Int(a.rounded(.down)), smooth(0.45, 1, abs(part - 0.5) * 2))
    }
    private func near(_ px: Float, _ py: Float) -> Float {
        smooth(radius * 1.25, radius * 0.85, ((px - x) * (px - x) + (py - y) * (py - y)).squareRoot())
    }
    func moved(_ px: Float, _ py: Float) -> SIMD2<Float> {
        let near = near(px, py)
        guard near > 0 else { return SIMD2(px, py) }
        let (k, gap) = column(px, py), d = SIMD2(px - x, py - y), r = max(1, (d * d).sum().squareRoot())
        let out = (gap * 6 + hash(k, 2, 122) * 5) * near * smooth(12, 40, r)
        return SIMD2(px, py) + d / r * out
    }
    func steeper(_ h: Float, _ px: Float, _ py: Float) -> Float {
        let near = near(px, py), t = (h - foot) / (top - foot)
        guard near > 0, t > 0 else { return h }
        return mix(h, foot + (top - foot) * (smooth(0, 0.72, t) * 0.97 + 0.03 * t), near)
    }
    func shadeOfColumn(_ px: Float, _ py: Float, steep: Float) -> Float {
        let near = near(px, py)
        guard near > 0 else { return 1 }
        let (k, gap) = column(px, py)
        return 1 - near * steep * (0.52 * gap + 0.26 * hash(k, 5, 123))
    }
}

let jungleSoil = V3(0.030, 0.105, 0.045), jungleDry = V3(0.085, 0.190, 0.050)

let mountains: [Mountain] = [
    Mountain(id: "matterhorn", name: "Matterhorn", place: "Switzerland", lat: 45.97639, lon: 7.65861, height: 4478,
             from: 45, distance: 7300, above: 300, start: SIMD2(38, 4800), snowline: 2900, treeline: 2150, clouds: 1900),
    Mountain(id: "fuji", name: "Fuji", place: "Japan", lat: 35.36278, lon: 138.73083, height: 3776,
             from: 12, distance: 16300, above: 700, start: SIMD2(18, 11500), snowline: 2650, treeline: 2300, clouds: 700, sun: -80, stretch: 1.35, cling: 0.08,
             rock: V3(1.0, 0.82, 0.80)),
    Mountain(id: "amadablam", name: "Ama Dablam", place: "Nepal", lat: 27.86139, lon: 86.86111, height: 6812,
             from: 245, distance: 7300, above: -200, start: SIMD2(240, 5500), snowline: 5100, treeline: 4000, clouds: 3900, sun: -75),
    Mountain(id: "montblanc", name: "Mont Blanc", place: "France and Italy", lat: 45.83278, lon: 6.86472, height: 4806,
             from: 335, distance: 10800, above: 300, start: SIMD2(338, 8000), snowline: 2850, treeline: 2050, clouds: 1300, sun: -75),
    Mountain(id: "hermon", name: "Hermon", place: "Israel, Syria and Lebanon", lat: 33.41611, lon: 35.85750, height: 2814,
             from: 215, distance: 14600, above: 500, start: SIMD2(212, 11500), snowline: 2050, treeline: 1500, clouds: 500, sun: -80, stretch: 1.6,
             rock: V3(1.2, 1.05, 0.85), dry: V3(0.38, 0.33, 0.15)),
    Mountain(id: "assiniboine", name: "Assiniboine", place: "Canada", lat: 50.86972, lon: -115.65083, height: 3618,
             from: 20, distance: 6400, above: 100, start: SIMD2(15, 5200), snowline: 2650, treeline: 2250, clouds: 1500),
    Mountain(id: "everest", name: "Everest", place: "Nepal and Tibet", lat: 27.98806, lon: 86.92528, height: 8849,
             from: 350, distance: 11200, above: 200, start: SIMD2(20, 5200), snowline: 5600, treeline: 0, clouds: 5200, sun: -75, cling: 0.10),
    Mountain(id: "rainier", name: "Rainier", place: "Washington", lat: 46.85278, lon: -121.76028, height: 4392,
             from: 60, distance: 12900, above: 300, start: SIMD2(55, 9500), snowline: 2350, treeline: 1900, clouds: 900),
    Mountain(id: "fitzroy", name: "Fitz Roy", place: "Patagonia", lat: -49.27139, lon: -73.04333, height: 3405,
             from: 95, distance: 7300, above: 100, start: SIMD2(100, 6000), snowline: 1500, treeline: 1050, clouds: 700,
             rock: V3(1.15, 0.92, 0.80), dry: V3(0.42, 0.24, 0.09)),
    Mountain(id: "eiger", name: "Eiger", place: "Switzerland", lat: 46.57750, lon: 8.00528, height: 3967,
             from: 320, distance: 7300, above: 100, start: SIMD2(310, 5500), snowline: 2900, treeline: 2000, clouds: 1200, sun: -80),
    Mountain(id: "aoraki", name: "Aoraki", place: "New Zealand", lat: -43.59500, lon: 170.14194, height: 3724,
             from: 165, distance: 11200, above: 300, start: SIMD2(160, 9000), snowline: 1900, treeline: 1150, clouds: 500, sun: -75),
    Mountain(id: "k2", name: "K2", place: "Pakistan and China", lat: 35.88083, lon: 76.51361, height: 8611,
             from: 200, distance: 10300, above: 100, start: SIMD2(196, 7800), snowline: 5400, treeline: 0, clouds: 4900, cling: 0.06),
    Mountain(id: "cotopaxi", name: "Cotopaxi", place: "Ecuador", lat: -0.68389, lon: -78.43778, height: 5897,
             from: 330, distance: 11600, above: 300, start: SIMD2(335, 8500), snowline: 4850, treeline: 3600, clouds: 3000, sun: -75, stretch: 1.35, cling: 0.14,
             rock: V3(1.2, 0.85, 0.72), dry: V3(0.36, 0.29, 0.13)),
    Mountain(id: "machapuchare", name: "Machapuchare", place: "Nepal", lat: 28.49500, lon: 83.94917, height: 6993,
             from: 170, distance: 10300, above: -300, start: SIMD2(176, 7500), snowline: 4700, treeline: 3500, clouds: 2300),
    Mountain(id: "denali", name: "Denali", place: "Alaska", lat: 63.06917, lon: -151.00750, height: 6190,
             from: 15, distance: 16300, above: 0, start: SIMD2(18, 12500), snowline: 1700, treeline: 0, clouds: 1300, sun: -70),
    Mountain(id: "aconcagua", name: "Aconcagua", place: "Argentina", lat: -32.65306, lon: -70.01111, height: 6961,
             from: 190, distance: 11200, above: 100, start: SIMD2(196, 8500), snowline: 5200, treeline: 0, clouds: 3300, sun: -75,
             rock: V3(1.25, 0.95, 0.75)),
    // Jungle
    Mountain(id: "piton", name: "Gros Piton", place: "Saint Lucia", lat: 13.8100, lon: -61.0675, height: 798,
             from: 305, distance: 3900, above: 200, start: SIMD2(300, 1200), snowline: 9000, treeline: 3000, clouds: -3000, stretch: 1.3,
             hasSea: true, cover: .jungle, soil: jungleSoil, dry: jungleDry, gentleApproach: true),
    Mountain(id: "moorea", name: "Mount Rotui", place: "French Polynesia", lat: -17.5079, lon: -149.8425, height: 899,
             from: 5, distance: 7600, above: 500, start: SIMD2(5, 2500), snowline: 9000, treeline: 3000, clouds: -3000, stretch: 1.3,
             hasSea: true, cover: .jungle, soil: jungleSoil, dry: jungleDry),
    Mountain(id: "kinabalu", name: "Kinabalu", place: "Borneo", lat: 6.0750, lon: 116.5583, height: 4095,
             from: 175, distance: 15000, above: 300, start: SIMD2(175, 10000), snowline: 9000, treeline: 3000, clouds: 1500, stretch: 1.3,
             cover: .jungle, soil: jungleSoil, dry: jungleDry),
    Mountain(id: "arenal", name: "Arenal", place: "Costa Rica", lat: 10.4630, lon: -84.7030, height: 1670,
             from: 60, distance: 9500, above: 350, start: SIMD2(65, 5000), snowline: 9000, treeline: 1250, clouds: 300, stretch: 1.3,
             cover: .jungle, soil: jungleSoil, dry: jungleDry),
    // Desert and savanna
    Mountain(id: "wadirum", name: "Jabal Rum", place: "Jordan", lat: 29.5786, lon: 35.4003, height: 1734,
             from: 100, distance: 9000, above: 750, start: SIMD2(140, 3000), snowline: 9000, treeline: 0, clouds: -3000, stretch: 1.4,
             rock: V3(1.9, 0.82, 0.45), soil: V3(0.50, 0.27, 0.13), dry: V3(0.66, 0.42, 0.22), bends: [SIMD2(27, 211), SIMD2(134, 204), SIMD2(80, 175), SIMD2(170, 166), SIMD2(54, 150), SIMD2(98, 127), SIMD2(134, 123), SIMD2(147, 105), SIMD2(174, 89), SIMD2(210, 71)], clearing: 1050, grain: 0.6),
    Mountain(id: "kilimanjaro", name: "Kilimanjaro", place: "Tanzania", lat: -3.0758, lon: 37.3533, height: 5895,
             from: 200, distance: 25000, above: 200, start: SIMD2(200, 16000), snowline: 5100, treeline: 2900, clouds: 2200, stretch: 1.5,
             dry: V3(0.36, 0.30, 0.12)),
    // Voyages
    Mountain(id: "lofoten", name: "Reine", place: "Norway", lat: 67.9324, lon: 13.0887, height: 0,
             from: 140, distance: 8500, above: 800, shift: SIMD2(4, 2), start: SIMD2(150, 5600), snowline: 380, treeline: 150, clouds: -3000, sun: -50, stretch: 1.3,
             isVoyage: true, hasSea: true),
    Mountain(id: "milford", name: "Milford Sound", place: "New Zealand", lat: -44.65, lon: 167.912, height: 0,
             from: 305, distance: 10500, above: 1900, shift: SIMD2(4, 2), start: SIMD2(315, 7600), snowline: 1300, treeline: 900, clouds: -3000, sun: 45,
             isVoyage: true, hasSea: true),
    Mountain(id: "borabora", name: "Bora Bora", place: "French Polynesia", lat: -16.5050, lon: -151.7520, height: 0,
             from: 262, distance: 9000, above: 900, shift: SIMD2(4, 2), start: SIMD2(255, 5800), snowline: 9000, treeline: 3000, clouds: -3000, sun: 50, stretch: 1.4,
             isVoyage: true, hasSea: true, cover: .jungle, soil: jungleSoil, dry: jungleDry),
    Mountain(id: "santorini", name: "Santorini", place: "Greece", lat: 36.4180, lon: 25.4270, height: 0,
             from: 242, distance: 11000, above: 1100, shift: SIMD2(4, 2), start: SIMD2(244, 7600), snowline: 9000, treeline: 0, clouds: -3000, sun: 45, stretch: 1.5,
             isVoyage: true, hasSea: true, rock: V3(1.5, 1.15, 0.95)),
    Mountain(id: "halong", name: "Ha Long Bay", place: "Vietnam", lat: 20.8580, lon: 107.0810, height: 0,
             from: 100, distance: 9000, above: 800, shift: SIMD2(4, 2), start: SIMD2(100, 6200), snowline: 9000, treeline: 3000, clouds: -3000, sun: 45, stretch: 1.7,
             isVoyage: true, hasSea: true, cover: .jungle, ceiling: 260, soil: jungleSoil, dry: jungleDry),
    Mountain(id: "rio", name: "Rio de Janeiro", place: "Brazil", lat: -22.9450, lon: -43.1780, height: 0,
             from: 112, distance: 10500, above: 1000, shift: SIMD2(4, 2), start: SIMD2(120, 7000), snowline: 9000, treeline: 3000, clouds: -3000, sun: 50, stretch: 1.4,
             isVoyage: true, hasSea: true, cover: .jungle, soil: jungleSoil, dry: jungleDry),
    Mountain(id: "kotor", name: "Kotor", place: "Montenegro", lat: 42.4270, lon: 18.7670, height: 0,
             from: 322, distance: 11500, above: 1900, shift: SIMD2(4, -0.6), start: SIMD2(320, 7200), snowline: 1300, treeline: 700, clouds: -3000, sun: 45,
             isVoyage: true, hasSea: true, grain: 0.9,
             ashore: [SIMD2(213, 118), SIMD2(200, 109), SIMD2(217, 100), SIMD2(200, 90), SIMD2(189, 80), SIMD2(211, 72), SIMD2(197, 62), SIMD2(211, 53), SIMD2(200, 46), SIMD2(189, 36.5)]),
    // More of everything
    Mountain(id: "halfdome", name: "Half Dome", place: "California", lat: 37.7459, lon: -119.5332, height: 2694,
             from: 108, distance: 5600, above: 650, start: SIMD2(95, 2900), snowline: 9000, treeline: 2500, clouds: -3000, autumn: true, gentleApproach: true),
    Mountain(id: "trecime", name: "Tre Cime", place: "Italy", lat: 46.6187, lon: 12.3025, height: 2999,
             from: 5, distance: 5200, above: 480, start: SIMD2(15, 3200), snowline: 2900, treeline: 2150, clouds: 1500, autumn: true, grain: 0.9, gentleApproach: true),
    Mountain(id: "olympus", name: "Olympus", place: "Greece", lat: 40.0856, lon: 22.3586, height: 2917,
             from: 60, distance: 9500, above: 300, start: SIMD2(65, 6500), snowline: 2500, treeline: 1900, clouds: 700, autumn: true),
    Mountain(id: "teide", name: "Teide", place: "Tenerife", lat: 28.2725, lon: -16.6425, height: 3715,
             from: 160, distance: 12500, above: 300, start: SIMD2(165, 8000), snowline: 3500, treeline: 1900, clouds: 1200, stretch: 1.4, rock: V3(1.5, 1.05, 0.8)),
    Mountain(id: "etna", name: "Etna", place: "Sicily", lat: 37.751, lon: 14.9934, height: 3403,
             from: 150, distance: 17000, above: 300, start: SIMD2(155, 11000), snowline: 2700, treeline: 1700, clouds: 500, stretch: 1.5, autumn: true),
    Mountain(id: "ararat", name: "Ararat", place: "Turkey", lat: 39.7019, lon: 44.2983, height: 5137,
             from: 20, distance: 23000, above: 300, start: SIMD2(25, 11500), snowline: 4000, treeline: 2500, clouds: 1500, stretch: 1.5, rock: V3(1.35, 1.02, 0.85), dry: V3(0.36, 0.30, 0.12), bends: [SIMD2(27, 210), SIMD2(98, 198), SIMD2(170, 209), SIMD2(223, 188), SIMD2(161, 168), SIMD2(192, 145), SIMD2(234, 143), SIMD2(207, 123), SIMD2(192, 105), SIMD2(223, 91), SIMD2(225, 73)]),
    Mountain(id: "kailash", name: "Kailash", place: "Tibet", lat: 31.0672, lon: 81.3122, height: 6638,
             from: 355, distance: 8500, above: 200, start: SIMD2(362, 3600), snowline: 5700, treeline: 0, clouds: 4300, sun: -70),
    Mountain(id: "uluru", name: "Uluru", place: "Australia", lat: -25.345, lon: 131.0361, height: 863,
             from: 250, distance: 4600, above: 150, start: SIMD2(260, 2600), snowline: 9000, treeline: 1100, clouds: -3000, stretch: 1.7, cover: .jungle, rock: V3(2.4, 1.0, 0.6), soil: V3(0.44, 0.17, 0.075), dry: V3(0.55, 0.25, 0.115), treeScale: 0.4, bends: [SIMD2(36, 201), SIMD2(107, 188), SIMD2(62, 165), SIMD2(116, 147), SIMD2(170, 141), SIMD2(223, 152), SIMD2(277, 143), SIMD2(326, 156), SIMD2(375, 143), SIMD2(357, 130)], endsBelow: true, grain: 0.8),
    Mountain(id: "tabor", name: "Mount Tabor", place: "Israel", lat: 32.6869, lon: 35.3906, height: 575,
             from: 215, distance: 5200, above: 350, start: SIMD2(225, 2600), snowline: 9000, treeline: 2000, clouds: -3000, stretch: 1.6, dry: V3(0.34, 0.29, 0.10)),
    Mountain(id: "mayon", name: "Mayon", place: "Philippines", lat: 13.2572, lon: 123.6856, height: 2463,
             from: 200, distance: 12500, above: 300, start: SIMD2(205, 7500), snowline: 9000, treeline: 1500, clouds: 200, stretch: 1.2, cover: .jungle, soil: jungleSoil, dry: jungleDry),
    Mountain(id: "rinjani", name: "Rinjani", place: "Lombok", lat: -8.4114, lon: 116.4572, height: 3726,
             from: 330, distance: 12500, above: 300, start: SIMD2(335, 7500), snowline: 9000, treeline: 2500, clouds: 700, stretch: 1.2, cover: .jungle, soil: jungleSoil, dry: jungleDry),
    Mountain(id: "capri", name: "Capri", place: "Italy", lat: 40.5575, lon: 14.243, height: 0,
             from: 25, distance: 8500, above: 750, shift: SIMD2(4, 2), start: SIMD2(37, 5600), snowline: 9000, treeline: 2000, clouds: -3000, sun: -50, stretch: 1.4, isVoyage: true, hasSea: true, rock: V3(1.4, 1.25, 1.1)),
    Mountain(id: "amalfi", name: "Amalfi", place: "Italy", lat: 40.631, lon: 14.603, height: 0,
             from: 190, distance: 9000, above: 900, shift: SIMD2(4, 2), start: SIMD2(178, 6000), snowline: 9000, treeline: 1200, clouds: -3000, sun: 50, stretch: 1.3, isVoyage: true, hasSea: true, rock: V3(1.3, 1.2, 1.1)),
    Mountain(id: "capetown", name: "Cape Town", place: "South Africa", lat: -33.9, lon: 18.423, height: 0,
             from: 350, distance: 11500, above: 1000, shift: SIMD2(4, 2), start: SIMD2(362, 7600), snowline: 9000, treeline: 0, clouds: -3000, sun: -50, stretch: 1.4, isVoyage: true, hasSea: true, rock: V3(1.3, 1.1, 0.9)),
    Mountain(id: "elnido", name: "El Nido", place: "Philippines", lat: 11.18, lon: 119.385, height: 0,
             from: 265, distance: 9500, above: 850, shift: SIMD2(4, 2), start: SIMD2(275, 6500), snowline: 9000, treeline: 3000, clouds: -3000, sun: 50, stretch: 1.6, isVoyage: true, hasSea: true, cover: .jungle, soil: jungleSoil, dry: jungleDry),
    Mountain(id: "phiphi", name: "Phi Phi", place: "Thailand", lat: 7.735, lon: 98.769, height: 0,
             from: 190, distance: 7000, above: 700, shift: SIMD2(4, 2), start: SIMD2(205, 4800), snowline: 9000, treeline: 3000, clouds: -3000, sun: 50, stretch: 1.6, isVoyage: true, hasSea: true, cover: .jungle, soil: jungleSoil, dry: jungleDry),
    Mountain(id: "napali", name: "Na Pali", place: "Hawaii", lat: 22.176, lon: -159.648, height: 0,
             from: 325, distance: 9000, above: 900, shift: SIMD2(4, 2), start: SIMD2(340, 6000), snowline: 9000, treeline: 3000, clouds: -3000, sun: 50, stretch: 1.3, isVoyage: true, hasSea: true, cover: .jungle, soil: jungleSoil, dry: jungleDry),
    Mountain(id: "stromboli", name: "Stromboli", place: "Italy", lat: 38.807, lon: 15.235, height: 0,
             from: 55, distance: 8000, above: 650, shift: SIMD2(4, 2), start: SIMD2(70, 5300), snowline: 9000, treeline: 500, clouds: -3000, sun: 50, stretch: 1.3, isVoyage: true, hasSea: true),
    Mountain(id: "sanfrancisco", name: "San Francisco", place: "California", lat: 37.812, lon: -122.43, height: 0,
             from: 268, distance: 11000, above: 1000, shift: SIMD2(4, 2), start: SIMD2(263, 7600), snowline: 9000, treeline: 900, clouds: -3000, sun: 50, stretch: 1.5, isVoyage: true, hasSea: true, dry: V3(0.36, 0.30, 0.12)),
    Mountain(id: "devilstower", name: "Devils Tower", place: "Wyoming", lat: 44.59056, lon: -104.71528, height: 1558,
             from: 134, distance: 1650, above: 78, start: SIMD2(116, 1470), snowline: 9000, treeline: 1550, clouds: -3000, sun: 65, stretch: 0.96,
             autumn: true, rock: V3(1.72, 1.12, 0.74), dry: V3(0.41, 0.27, 0.085), relief: 0.38, treeScale: 0.57, landmarks: ["Grassland", "Pine Belt", "Boulder Field"],
             bends: [SIMD2(44, 204), SIMD2(94, 192), SIMD2(126, 194), SIMD2(164, 180), SIMD2(146, 166), SIMD2(181, 151), SIMD2(208, 149), SIMD2(243, 134), SIMD2(262, 128), SIMD2(280, 131), SIMD2(292, 124)], endsBelow: true,
             stride: 0.15, tower: Tower(x: 5, y: -25, radius: 95, foot: 1385, top: 1558, columns: 34)),
    Mountain(id: "huayna", name: "Huayna Picchu", place: "Peru", lat: -13.15750, lon: -72.54722, height: 2693,
             from: 53, distance: 2620, above: 630, start: SIMD2(86, 2100), snowline: 9000, treeline: 3400, clouds: 2330, sun: 97, stretch: 1.06,
             cover: .jungle, soil: jungleSoil, dry: jungleDry, relief: 0.55, treeScale: 0.49, landmarks: ["Fern Bank", "Orchid Bend", "Cloud Steps"],
             bends: [SIMD2(373, 202), SIMD2(339, 191), SIMD2(354, 171), SIMD2(315, 165), SIMD2(289, 148), SIMD2(337, 133), SIMD2(302, 119), SIMD2(276, 116), SIMD2(248, 103), SIMD2(270, 93), SIMD2(261, 79), SIMD2(253, 75)]),
    Mountain(id: "stobdearg", name: "Stob Dearg", place: "Scotland", lat: 56.64730, lon: -4.89780, height: 1021,
             from: 47, distance: 4510, above: 123, start: SIMD2(61, 2900), snowline: 885, treeline: 380, clouds: 310, sun: 77, stretch: 1.35,
             rock: V3(1.32, 1.14, 1.07), soil: V3(0.13, 0.075, 0.075), dry: V3(0.31, 0.16, 0.068),
             relief: 0.85, treeScale: 0.66, landmarks: ["Moor", "Heather Bank", "Red Crag"],
             bends: [SIMD2(31, 203), SIMD2(74, 184), SIMD2(116, 181), SIMD2(136, 149), SIMD2(173, 161), SIMD2(186, 143), SIMD2(171, 129), SIMD2(204, 119), SIMD2(225, 98), SIMD2(222, 82), SIMD2(243, 72)], clearing: 270),
    Mountain(id: "batian", name: "Batian", place: "Mount Kenya", lat: -0.15074, lon: 37.30797, height: 5199,
             from: 296, distance: 5400, above: 110, shift: SIMD2(8, 7), start: SIMD2(305, 3450), snowline: 4700, treeline: 3500, clouds: 3990, sun: -72, stretch: 1.39,
             cling: 0.15, rock: V3(1.32, 0.91, 0.87), landmarks: ["Scree Gate", "Glacier Bed", "West Face"],
             bends: [SIMD2(39, 207), SIMD2(86, 198), SIMD2(113, 176), SIMD2(134, 179), SIMD2(161, 157), SIMD2(178, 150), SIMD2(187, 132), SIMD2(206, 136), SIMD2(226, 120), SIMD2(252, 117), SIMD2(240, 99), SIMD2(257, 88), SIMD2(266, 78), SIMD2(263, 64), SIMD2(269, 59)]),
    Mountain(id: "vesuvius", name: "Vesuvius", place: "Italy", lat: 40.821, lon: 14.426, height: 1281,
             from: 246, distance: 3230, above: 1650, shift: SIMD2(5, 5), start: SIMD2(264, 1620), snowline: 9000, treeline: 801, clouds: 580, sun: 72, stretch: 1.3,
             hasSea: true, rock: V3(1.8, 0.86, 0.55), dry: V3(0.29, 0.22, 0.085), relief: 0.1, treeScale: 0.62, landmarks: ["Pine Belt", "Lava Flow", "Rim Walk"],
             bends: [SIMD2(25, 195), SIMD2(69, 210), SIMD2(108, 183), SIMD2(148, 190), SIMD2(161, 155), SIMD2(187, 147), SIMD2(190, 128), SIMD2(189, 111), SIMD2(207, 88)], stride: 0.15, rounding: 45),
    Mountain(id: "cradle", name: "Cradle Mountain", place: "Tasmania", lat: -41.685, lon: 145.95, height: 1545,
             from: 86, distance: 3560, above: 240, start: SIMD2(75, 2800), snowline: 1700, treeline: 1390, clouds: 1150, sun: -88, stretch: 1.46,
             rock: V3(1.18, 1.07, 1.35), soil: V3(0.046, 0.13, 0.11), dry: V3(0.34, 0.26, 0.12),
             treeScale: 0.68, landmarks: ["Fern Hollow", "Pencil Pines", "Dolerite Pass"],
             bends: [SIMD2(31, 206), SIMD2(81, 187), SIMD2(102, 192), SIMD2(119, 169), SIMD2(108, 150), SIMD2(144, 138), SIMD2(161, 107), SIMD2(183, 103), SIMD2(192, 113), SIMD2(211, 98), SIMD2(216, 85), SIMD2(237, 82), SIMD2(248, 69), SIMD2(252, 61)]),
    Mountain(id: "mutrah", name: "Mutrah", place: "Oman", lat: 23.63115, lon: 58.56925, height: 0,
             from: 22, distance: 8700, above: 1600, shift: SIMD2(6, 1), start: SIMD2(38, 5900), snowline: 9000, treeline: 0, clouds: -3000, sun: -55, stretch: 1.4,
             isVoyage: true, hasSea: true, rock: V3(2.22, 1.24, 0.74), relief: 0.29, landmarks: ["Gulf", "Copper Rock", "Harbour Mouth"]),
    Mountain(id: "ladigue", name: "La Digue", place: "Seychelles", lat: -4.3482, lon: 55.8270, height: 0,
             from: 235, distance: 6200, above: 1310, shift: SIMD2(1, 2), start: SIMD2(280, 4150), snowline: 9000, treeline: 1200, clouds: -3000, sun: -65, stretch: 1.8,
             isVoyage: true, hasSea: true, cover: .jungle, rock: V3(1.5, 1.32, 1.15), soil: jungleSoil, dry: jungleDry,
             relief: 0.4, treeScale: 0.64, landmarks: ["Outer Reef", "Sandbar", "Lagoon"]),
    Mountain(id: "miyajima", name: "Miyajima", place: "Japan", lat: 34.30445, lon: 132.32264, height: 0,
             from: 18, distance: 5050, above: 900, shift: SIMD2(7, 3), start: SIMD2(42, 3100), snowline: 9000, treeline: 850, clouds: -3000, sun: -72, stretch: 1.36,
             isVoyage: true, hasSea: true, autumn: true, dry: V3(0.33, 0.19, 0.055), relief: 0.48, treeScale: 0.65,
             landmarks: ["Inland Sea", "Pine Key", "Maple Sound"]),
    Mountain(id: "ushuaia", name: "Ushuaia", place: "Argentina", lat: -54.8106, lon: -68.3017, height: 0,
             from: 117, distance: 8480, above: 1440, shift: SIMD2(3, 0), start: SIMD2(166, 5900), snowline: 635, treeline: 490, clouds: -3000, sun: -68, stretch: 1.31,
             isVoyage: true, hasSea: true, rock: V3(0.84, 0.96, 1.19), soil: V3(0.046, 0.105, 0.085), dry: V3(0.23, 0.24, 0.12),
             relief: 0.64, treeScale: 0.74, landmarks: ["Beagle Channel", "Sea Lion Rock", "Inner Bay"]),
]
