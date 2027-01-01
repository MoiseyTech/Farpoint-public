import CoreGraphics
import Foundation

/// The hours one journey passes through. The five pictures make a full day when they are walked
/// there and back: night, late night, dawn, golden light, day, and then the same way to night again.
struct DayCourse: Codable, Equatable {
    /// Where on that round the journey starts (0 is midnight, 4 is noon, 8 is midnight again), and how far it goes.
    private(set) var start: Double
    private(set) var length: Double

    /// Journeys from before version 0.7 always went from night to day.
    static let nightToDay = DayCourse(start: 0, length: 4)

    /// Another hour every time: never close to where the last journey started, always with a clear change
    /// of light, and never arriving in the dark.
    static func random(after last: DayCourse?) -> DayCourse {
        while true {
            let course = DayCourse(start: .random(in: 0..<8), length: .random(in: 3...6))
            let gap = abs(course.start - (last?.start ?? course.start + 4)), apart = min(gap, 8 - gap)
            let hours = (0...20).map { course.light(at: Double($0) / 20) }
            if apart >= 1.5, course.light(at: 1) >= 1.3, hours.max()! - hours.min()! >= 2 { return course }
        }
    }

    /// Which pictures are showing: 0 is night, 4 is day, and 2.5 is halfway between the third and the fourth.
    func light(at progress: Double) -> Double {
        let hour = (start + length * min(1, max(0, progress))).truncatingRemainder(dividingBy: 8)
        return hour <= 4 ? hour : 8 - hour
    }
}

/// A journey made of several study segments. Every segment is 20 steps.
/// Segments end at a stop, the last one at the goal, so only all of them together get there.
struct Journey: Codable, Equatable {
    static let stepsPerSegment = 20

    /// Counts up from 0, including repeat visits after a full round.
    private(set) var number: Int
    private(set) var segments: Int
    private(set) var steps = 0
    // Older saves only have a number, which indexes the original catalogue.
    private var itinerary: Itinerary?
    private var hours: DayCourse?

    init(segments: Int) {
        number = 0
        self.segments = max(1, segments)
        itinerary = Itinerary()
        hours = .random(after: nil)
    }

    /// Called once when opening a save. Keep the current picture and all earned places.
    mutating func preparePlaces() {
        // A save that was edited by hand, or comes from another version, must never stop the app from opening.
        number = max(0, number)
        segments = min(max(1, segments), 100)
        steps = min(max(0, steps), totalSteps)
        itinerary?.forgetUnknown()
        if itinerary?.isValid != true { itinerary = Itinerary(legacyNumber: number) }
        itinerary?.includeAdditions()
        // A journey that has begun keeps its light.
        if hours == nil, steps == 0 { hours = .random(after: nil) }
    }

    var dayCourse: DayCourse { hours ?? .nightToDay }
    var light: Double { dayCourse.light(at: progress) }

    var placeID: String { itinerary?.current ?? Itinerary(legacyNumber: number).current }
    var placesReached: [String] {
        let past = itinerary?.past ?? Array(Place.original.prefix(number).reversed())
        return isFinished ? [placeID] + past.filter { $0 != placeID } : past
    }

    /// Browsing before the first step never earns a place or discards one.
    mutating func previewNextPlace() {
        guard steps == 0 else { return }
        itinerary?.rotate()
        hours = .random(after: hours)
    }

    var totalSteps: Int { segments * Self.stepsPerSegment }
    var progress: Double { Double(steps) / Double(totalSteps) }
    var isFinished: Bool { steps >= totalSteps }
    /// Places reached so far, including this one.
    var arrivals: Int { number + (isFinished ? 1 : 0) }
    var campsReached: Int { steps / Self.stepsPerSegment }
    /// The camp that ends the segment being walked now, in steps.
    var nextCamp: Int { min(totalSteps, (campsReached + 1) * Self.stepsPerSegment) }

    mutating func advance(to target: Int) { steps = max(steps, min(target, totalSteps)) }

    /// The journey to walk when a session starts: this one, or a new one after arriving.
    /// The number of segments only changes before the first step.
    func forNextSession(segments: Int) -> Journey {
        guard steps == 0 || isFinished else { return self }
        var next = self
        next.segments = max(1, segments)
        if isFinished {
            next.preparePlaces()
            next.itinerary?.finish(past: placesReached)
            next.number += 1
            next.hours = .random(after: dayCourse)
            next.steps = 0
        }
        return next
    }
}

/// Only IDs are saved. The first of the remaining places is the one on screen.
private struct Itinerary: Codable, Equatable {
    private(set) var past: [String]
    private var remaining: [String]
    var current: String { remaining[0] }
    var isValid: Bool { !remaining.isEmpty && Set(remaining).isSubset(of: Place.order) }

    /// Places that this version does not have are left out. The rest of the collection stays.
    mutating func forgetUnknown() {
        let known = Set(Place.order)
        past.removeAll { !known.contains($0) }
        remaining.removeAll { !known.contains($0) }
        if remaining.isEmpty { remaining = Self.mixed(Place.order.filter { !past.contains($0) }) }
        if remaining.isEmpty { remaining = Self.mixed(Place.order) }
    }

    init(legacyNumber: Int? = nil) {
        if let n = legacyNumber {
            let visited = Array(Place.original.prefix(n).reversed()).filter { !Place.retired.contains($0) }
            past = visited
            // A place that was taken out gives its turn to the one after it.
            let from = n % Place.original.count
            let active = (Place.original[from...] + Place.original[..<from]).first { !Place.retired.contains($0) }!
            remaining = [active] + Self.mixed(Place.order.filter { $0 != active && !visited.contains($0) })
        } else {
            past = []
            remaining = Self.mixed(Place.order)
        }
    }

    /// Spread the illustrations throughout the older terrain views, starting with an illustration.
    private static func mixed(_ ids: [String]) -> [String] {
        let originals = Set(Place.original)
        let terrain = ids.filter { originals.contains($0) }.shuffled()
        let art = ids.filter { !originals.contains($0) }.shuffled()
        guard !art.isEmpty else { return terrain }
        var result = [String]()
        for i in art.indices {
            result.append(art[i])
            result += terrain[(i * terrain.count / art.count)..<((i + 1) * terrain.count / art.count)]
        }
        return result
    }

    mutating func includeAdditions() {
        let known = Set(past + remaining)
        let added = Place.order.filter { !known.contains($0) }
        if !added.isEmpty { remaining = [current] + Self.mixed(remaining.dropFirst() + added) }
    }

    mutating func rotate() {
        guard remaining.count > 1 else { return }
        let first = remaining.removeFirst()
        remaining.append(first)
    }

    mutating func finish(past: [String]) {
        self.past = past
        let last = remaining.removeFirst()
        if remaining.isEmpty {
            remaining = Self.mixed(Place.order)
            if current == last { rotate() }
        }
    }
}

/// One JSON file and five pictures per place, from night (0) to morning (4).
struct Place: Decodable {
    static let pictures = 5
    /// Keep this order for saves made before journeys were shuffled.
    static let original = [
        "santorini", "matterhorn", "piton", "halfdome", "milford", "fuji", "shiprock", "elnido", "amadablam", "moorea",
        "trecime", "capri", "montblanc", "uluru", "borabora", "hermon", "arenal", "lofoten", "etna", "assiniboine",
        "phiphi", "wadirum", "everest", "stromboli", "kinabalu", "rainier", "rio", "tabor", "fitzroy", "sanfrancisco",
        "mayon", "teide", "kotor", "eiger", "kilimanjaro", "napali", "aoraki", "olympus", "halong", "k2",
        "lemorne", "capetown", "cotopaxi", "amalfi", "kailash", "rinjani", "machapuchare", "ararat", "denali", "aconcagua",
    ]
    /// Places that were taken out. They stay in `original`, because old saves count along that list.
    static let retired: Set<String> = ["shiprock", "lemorne"]
    static let order = original.filter { !retired.contains($0) } + [
        "aether", "larch", "cyclades", "hinoki", "harvest", "portlight", "frostfjord", "atlas", "lagoonmap", "alder", "hanriver", "aeolis",
        "olympia", "milkyway", "valletta", "rainbelt", "bahia", "petals",
        "northstar", "juniper", "cinder", "bluehorn", "amber", "boreal",
        "devilstower", "huayna", "stobdearg", "batian", "vesuvius", "cradle", "mutrah", "ladigue", "miyajima", "ushuaia",
        "frostkeep", "foxshrine", "elderoak", "glassspire", "sungate",
        "owlwatch", "ashdial", "marblecourt", "voidring", "orchid",
        "winterlens", "redthrone", "icewick", "jadeharbor", "willowtide",
        "autumnport", "nightquay", "starwater", "opalquay", "emberbay",
        "azurasteps", "bellwater", "neonarc", "sakuraward", "saffrongate",
        "eiffel", "machu", "tiantan", "himeji", "sunpylons",
        "pudong", "senanque", "mutianyu", "fushimi", "chambord",
        "shiba", "longji", "oia", "yamuna", "midtown",
        "valdorcia", "angkorwalk", "goreme", "bollen", "redstairs",
        "fernmist", "saturnice", "rustfalls", "maplewild", "opalpine",
        "driftfir", "solsticeash", "lemonbluff", "nightbloom",
        "winterfang", "sorrel", "rosequartz", "kingsmoss", "reefgarden",
        "iceecho", "mothbay", "birchwater", "starshoal",
        // Landscapes and city walks inspired by the reference collection.
        "sprucecut", "tarnring", "grasscape", "ivorysound",
        "lanternfjord", "tileholm", "suncottages", "rosefrost",
        "goldenspan", "mistroad", "cranehill", "canalbell",
        "flavian", "tideabbey", "gaudigold", "reservoir",
        // Morning landscapes: 38 painted, then 15 that look like photographs.
        "amberfold", "stillwater", "silverbeck", "jadecurtain", "copperbend",
        "twinspires", "hanginglake", "mistbridge", "sunstone", "iceconfluence",
        "threeleaps", "cobaltnarrows", "larchmeadows", "seagate", "redcrossing",
        "stonesails", "silveroxbows", "cloudobservatory", "opalsprings", "wovencrossing",
        "silverbraid", "slatebowl", "dividedveil", "highbreach", "winterbells",
        "palmravine", "lakestair", "eyeofrange", "sicklelake", "copperfold",
        "frozensound", "millvalley", "turningtide", "cornice", "ironspan",
        "hiddenreach", "acaciaspur", "twinlakes",
        "doublefalls", "seawall", "windblown", "reedislands", "desertgate",
        "tearidge", "oldcrossing", "redspur", "aboveclouds", "twobays",
        "basaltfalls", "frostedpasture", "icefront", "highfootbridge", "lakevalley",
        // Long journeys with the way drawn into the picture, from a house or a pier to a landmark.
        "atlasgranary", "cherryascent", "pearlsteps", "tidalthread", "jadewindow",
        "highlandstele", "ribbonfalls", "floodedsanctuary", "moonbridge", "silkdunes",
        "snowshoewatch", "heathercourt", "glaciergarden", "baobabbend", "cinderbeacon",
        "emberhollow", "copperpassage", "orchardkeep", "chalkinlet", "morainepass",
        "snowobservatory", "tarnladder", "apricotvalley", "bluevault", "coralcompass",
        "fjordhorseshoe", "hometotheloch", "rosesaltarch", "splitcrown", "windmilltosea",
    ]

    let id: String
    let name: String
    let place: String
    /// Whether the way is told in kilometres: a trip by ship, or a walk that does not lead up.
    let isVoyage: Bool
    /// Evenly spaced points from the start to the goal: x and y in the picture (0 to 1, y down),
    /// and the height in metres, or the kilometres covered.
    let trail: [[Double]]
    /// Start, first and second third of the route. Original terrain maps use numbered stops.
    let landmarks: [String]?
    let profile: Bool?
    /// Where a voyage reaches the shore and goes on by foot, as a part of the whole way. 0 is a walk from the start.
    let landing: Double?
    /// Where a walk reaches the water and goes on by ship, as a part of the whole way.
    let boarding: Double?

    func sails(at progress: Double) -> Bool {
        guard isVoyage else { return false }
        if let boarding { return progress >= boarding }
        return landing.map { $0 > 0 && progress <= $0 } ?? true
    }
    /// The large window writes the state of the session in the upper left corner. When the goal is there, it goes to the right.
    var hasGoalInCorner: Bool { trail.last.map { $0[0] < 0.36 && $0[1] < 0.42 } ?? false }
    var stopName: String { isVoyage ? "STOP" : "CAMP" }

    func stopTitle(_ stop: Int, of segments: Int) -> String {
        if stop == segments { return name }
        if let landmarks, stop * 3 % segments == 0 {
            let index = stop * 3 / segments
            if landmarks.indices.contains(index) { return landmarks[index] }
        }
        return stop == 0 ? "Start" : "\(stopName.capitalized) \(stop)"
    }

    static func load(id: String, from folder: URL) throws -> Place {
        let file = folder.appendingPathComponent("\(id).json")
        return try JSONDecoder().decode(Place.self, from: Data(contentsOf: file))
    }

    private func position(_ progress: Double) -> [Double] {
        let exact = min(1, max(0, progress)) * Double(trail.count - 1)
        let i = min(trail.count - 2, Int(exact)), rest = exact - Double(i)
        return zip(trail[i], trail[i + 1]).map { $0 + ($1 - $0) * rest }
    }

    func point(at progress: Double) -> CGPoint {
        let p = position(progress)
        return CGPoint(x: p[0], y: p[1])
    }

    /// How far the trail has come, such as "3,516 m" up or "4.2 km" along.
    func distance(at progress: Double) -> String {
        let value = position(progress)[2]
        return isVoyage ? String(format: "%.1f km", value) : "\(Int(value.rounded()).formatted()) m"
    }

    func trail(from start: Double, to end: Double) -> [CGPoint] {
        let last = Double(trail.count - 1)
        let inside = trail.indices.filter { Double($0) > start * last && Double($0) < end * last }
        return [point(at: start)] + inside.map { CGPoint(x: trail[$0][0], y: trail[$0][1]) } + [point(at: end)]
    }
}
