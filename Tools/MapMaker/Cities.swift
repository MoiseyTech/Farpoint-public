import Foundation

/// Street plans in metres, viewed from the south. These cities are fictional.
struct City {
    enum Style { case aegean, river, glass, garden, oasis }
    let id, name, place: String
    let style: Style
    let seed: Int
    let tilt: Float
    let road: [SIMD2<Float>]
    let stops: [String]
    let roof, wall, leaves, water, sky: V3
    var world: World? = nil
    var scene: ShoreScene? = nil
}

let cities = [
    City(id: "azurasteps", name: "Azure Basilica", place: "Port of Thalia", style: .aegean, seed: 61, tilt: 0.48,
         road: [SIMD2(-270, 8), SIMD2(-229, 105), SIMD2(-101, 141), SIMD2(-139, 230),
                SIMD2(-24, 268), SIMD2(112, 226), SIMD2(244, 315), SIMD2(121, 403),
                SIMD2(22, 421), SIMD2(64, 518), SIMD2(213, 552), SIMD2(261, 638)],
         stops: ["Ferry Steps", "Olive Market", "Upper Lane"],
         roof: V3(0.028, 0.21, 0.60), wall: V3(0.87, 0.83, 0.70), leaves: V3(0.11, 0.23, 0.064),
         water: V3(0.018, 0.30, 0.39), sky: V3(0.81, 1.12, 1.20)),
    City(id: "bellwater", name: "Belfry Square", place: "Vesperstadt", style: .river, seed: 83, tilt: 0.565,
         road: [SIMD2(-404, 28), SIMD2(-332, 100), SIMD2(-369, 217), SIMD2(-254, 300),
                SIMD2(13, 300), SIMD2(144, 209), SIMD2(278, 322), SIMD2(279, 428),
                SIMD2(157, 502), SIMD2(168, 601), SIMD2(238, 681)],
         stops: ["West Station", "Stone Bridge", "Guild Row"],
         roof: V3(0.54, 0.139, 0.052), wall: V3(0.82, 0.64, 0.46), leaves: V3(0.12, 0.195, 0.053),
         water: V3(0.035, 0.155, 0.258), sky: V3(1.19, 1.02, 0.92)),
    City(id: "neonarc", name: "Prism Tower", place: "Meridian Bay", style: .glass, seed: 102, tilt: 0.55,
         road: [SIMD2(384, 12), SIMD2(211, 122), SIMD2(53, 39), SIMD2(-134, 155), SIMD2(-267, 211),
                SIMD2(-237, 329), SIMD2(-101, 393), SIMD2(61, 308), SIMD2(196, 382),
                SIMD2(115, 492), SIMD2(217, 559)],
         stops: ["South Terminal", "Loop Park", "Sky Avenue"],
         roof: V3(0.17,0.29,0.41), wall: V3(0.22,0.33,0.49), leaves: V3(0.043,0.204,0.147),
         water: V3(0.029,0.12,0.27), sky: V3(1.32,0.77,1.42)),
    City(id: "sakuraward", name: "Seven Eaves", place: "Haru Gardens", style: .garden, seed: 146, tilt: 0.625,
         road: [SIMD2(374, 18), SIMD2(242, 128), SIMD2(87, 51), SIMD2(-73, 153),
                SIMD2(-223, 141), SIMD2(-224, 355), SIMD2(-76, 424), SIMD2(43, 335),
                SIMD2(178, 405), SIMD2(222, 534)],
         stops: ["Paper Market", "Cherry Walk", "Tea Gardens"],
         roof: V3(0.068,0.12,0.16), wall: V3(0.71,0.43,0.28), leaves: V3(0.045,0.196,0.107),
         water: V3(0.041,0.29,0.266), sky: V3(1.31,0.99,1.16)),
    City(id: "saffrongate", name: "Saffron Palace", place: "Mirage Quarter", style: .oasis, seed: 54, tilt: 0.468,
         road: [SIMD2(-401, 22), SIMD2(-265, 81), SIMD2(-132, 57), SIMD2(8, 122), SIMD2(64, 228),
                SIMD2(58, 345), SIMD2(182, 375), SIMD2(307, 351), SIMD2(360, 473),
                SIMD2(255, 538), SIMD2(124, 530), SIMD2(129, 632), SIMD2(218, 704)],
         stops: ["Caravan Road", "Pool Terrace", "East Market"],
         roof: V3(0.035,0.35,0.32), wall: V3(0.82,0.44,0.217), leaves: V3(0.12,0.25,0.071),
         water: V3(0.032,0.36,0.327), sky: V3(1.53,0.95,0.65)),
]
