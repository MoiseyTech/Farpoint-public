import Foundation

var failures = 0
func check(_ condition: Bool, _ name: String) {
    print(condition ? "ok    \(name)" : "FAIL  \(name)")
    if !condition { failures += 1 }
}

var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(identifier: "Asia/Jerusalem")!
calendar.firstWeekday = 1
func date(_ day: Int, _ hour: Int = 10, _ minute: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}
let minute: TimeInterval = 60
let t0 = date(28)

// Cube
var cube = Cube()
check(cube.stickers.count == 54 && cube.isSolved, "a new cube has 54 stickers and is solved")
let right = Move(axis: 0, layer: 1, turns: 1), up = Move(axis: 1, layer: 1, turns: 1)
cube.apply(right)
check(!cube.isSolved, "one turn unsolves the cube")
cube.apply(right.inverse)
check(cube == Cube(), "a turn and its inverse cancel out")
for _ in 0..<6 { [right, up, right.inverse, up.inverse].forEach { cube.apply($0) } }
check(cube == Cube(), "R U R' U' six times returns to solved, as on a real cube")
var generator = SystemRandomNumberGenerator()
check((0..<200).allSatisfy { _ in
    var puzzle = CubePuzzle.scrambled(using: &generator)
    let mixed = !puzzle.cube.isSolved
    let moves = puzzle.advance(to: 20)
    return mixed && moves.count == 20 && puzzle.isSolved && puzzle.cube.isSolved
}, "200 random scrambles are all solved by their 20 moves")
var part = CubePuzzle.scrambled(using: &generator)
var shown = part.cube
part.advance(to: 7).forEach { shown.apply($0) }
check(shown == part.cube && part.remaining == 13, "moves shown one by one match the saved cube")
check(part.advance(to: 5).isEmpty && part.done == 7, "the cube never goes backwards")

// Journey
var climb = Journey(segments: 2)
check(climb.totalSteps == 40 && climb.nextCamp == 20 && climb.arrivals == 0, "two segments are 40 pictures")
climb.advance(to: 13)
check(climb.nextCamp == 20 && climb.forNextSession(segments: 5) == climb, "a climb in progress keeps its place and its length")
climb.advance(to: 20)
check(climb.campsReached == 1 && climb.nextCamp == 40 && !climb.isFinished, "the first segment ends at the camp")
climb.advance(to: 5)
check(climb.steps == 20, "the climber never goes back down")
climb.advance(to: 40)
check(climb.isFinished && climb.arrivals == 1 && climb.progress == 1, "the second segment ends at the summit")
let second = climb.forNextSession(segments: 3)
check(second.number == 1 && second.segments == 3 && second.steps == 0 && second.arrivals == 1, "after the summit comes a new map")

// Places
let placeFolder = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Resources/Places")
let places = try Place.order.map { try Place.load(id: $0, from: placeFolder) }
check(places.count >= 74 && places.map(\.id) == Place.order && Set(places.map(\.name)).count == places.count,
      "at least 74 distinct places have matching files")
check(places.allSatisfy { m in (0..<Place.pictures).allSatisfy {
    FileManager.default.fileExists(atPath: placeFolder.appendingPathComponent("\(m.id)-\($0).heic").path)
} }, "every place has its five pictures")
check(places.allSatisfy { m in m.trail.allSatisfy { (0.02...0.98).contains($0[0]) && (0.02...0.98).contains($0[1]) } },
      "every trail stays inside its picture")
// The walk at Uluru stays on the plain around the rock.
check(places.allSatisfy { m in m.id == "uluru" || m.trail.allSatisfy { $0[2] <= m.trail.last![2] } }, "the summit is the highest point of every trail")
// Check the rounded paths that the timer actually draws. Projection across
// a pass can introduce a loop even when the route on the ground is continuous.
let terrainIDs: Set<String> = [
    "frostkeep", "foxshrine", "elderoak", "glassspire", "sungate", "owlwatch",
    "ashdial", "marblecourt", "voidring", "orchid", "winterlens", "redthrone",
]
let climbs = places.filter { terrainIDs.contains($0.id) }
func crossesItself(_ path: [[Double]]) -> Bool {
    func side(_ a: [Double], _ b: [Double], _ p: [Double]) -> Double {
        (b[0]-a[0]) * (p[1]-a[1]) - (b[1]-a[1]) * (p[0]-a[0])
    }
    for j in path.indices.dropFirst(3) {
        let c = path[j-1], d = path[j]
        for i in 1..<(j-1) {
            let a = path[i-1], b = path[i]
            if side(a,b,c) * side(a,b,d) < 0 && side(c,d,a) * side(c,d,b) < 0 { return true }
        }
    }
    return false
}
check(climbs.count == terrainIDs.count && climbs.allSatisfy { !$0.isVoyage && !crossesItself($0.trail) },
      "fantasy climbs have no projected crossings")
check(climbs.allSatisfy { place in
    guard let start = place.trail.first, let end = place.trail.last else { return false }
    let gain = end[2] - start[2]
    return start[1] > 0.7 && end[1] < 0.45 && gain > 0 &&
        zip(place.trail, place.trail.dropFirst()).allSatisfy { abs($1[2]-$0[2]) < gain * 0.04 }
}, "fantasy trails start low and climb without abrupt altitude jumps")

let cityIDs: Set<String> = ["azurasteps", "bellwater", "neonarc", "sakuraward", "saffrongate"]
let cityWalks = places.filter { cityIDs.contains($0.id) }
check(cityWalks.count == cityIDs.count && cityWalks.allSatisfy { city in
    guard let start = city.trail.first, let goal = city.trail.last else { return false }
    return !city.isVoyage && start[1] > 0.8 && goal[1] < 0.5 && goal[2] > start[2] &&
        !crossesItself(city.trail) && zip(city.trail, city.trail.dropFirst()).allSatisfy { abs($0[2]-$1[2]) < 6 }
}, "all five urban walks have gradual elevation changes and no self-crossings")

let landmarkIDs: Set<String> = [
    "eiffel", "machu", "tiantan", "himeji", "sunpylons",
    "pudong", "senanque", "mutianyu", "fushimi", "chambord",
    "shiba", "longji", "oia", "yamuna", "midtown",
    "valdorcia", "angkorwalk", "goreme", "bollen", "redstairs",
]
let walks = places.filter { landmarkIDs.contains($0.id) }
check(walks.count == landmarkIDs.count && walks.allSatisfy { walk in
    guard let start = walk.trail.first, let goal = walk.trail.last else { return false }
    // Tall towers leave space for the spire above the entrance.
    return !walk.isVoyage && start[1] > 0.8 && goal[1] < 0.54 && goal[2] > start[2] &&
        !crossesItself(walk.trail) && zip(walk.trail, walk.trail.dropFirst()).allSatisfy { abs($0[2]-$1[2]) < 6 }
}, "landmark walks have gradual elevation changes and no self-crossings")

let wildIDs: Set<String> = [
    "fernmist", "saturnice", "rustfalls", "maplewild", "opalpine",
    "driftfir", "solsticeash", "lemonbluff", "nightbloom",
    "winterfang", "sorrel", "rosequartz", "kingsmoss", "reefgarden",
    "iceecho", "mothbay", "birchwater", "starshoal",
]
let wildernessRoutes = places.filter { wildIDs.contains($0.id) }
check(wildernessRoutes.count == wildIDs.count && wildernessRoutes.filter(\.isVoyage).count == 5 && wildernessRoutes.allSatisfy { place in
    guard let start = place.trail.first, let end = place.trail.last,
          start[1] > 0.72, end[1] < 0.53, !crossesItself(place.trail) else { return false }
    let legs = zip(place.trail, place.trail.dropFirst())
    if place.isVoyage { return start[2] == 0 && legs.allSatisfy { $1[2] > $0[2] } }
    return start[2] > 0 && end[2] > start[2] &&
        legs.allSatisfy { abs($1[2]-$0[2]) < 0.04*(end[2]-start[2]) }
}, "wilderness routes stay continuous and voyages always advance")

let referenceIDs: Set<String> = [
    "sprucecut", "tarnring", "grasscape", "ivorysound",
    "lanternfjord", "tileholm", "suncottages", "rosefrost",
    "goldenspan", "mistroad", "cranehill", "canalbell",
    "flavian", "tideabbey", "gaudigold", "reservoir",
]
let referenceTrips = places.filter { referenceIDs.contains($0.id) }
check(referenceTrips.count == referenceIDs.count && referenceTrips.allSatisfy { place in
    guard let start = place.trail.first, let goal = place.trail.last,
          start[1] > 0.8, goal[1] < 0.5, !crossesItself(place.trail) else { return false }
    let steps = zip(place.trail, place.trail.dropFirst())
    if place.id == "ivorysound" { return place.isVoyage && steps.allSatisfy { $0[2] < $1[2] } }
    let maxStep = max(6, (goal[2]-start[2])*0.04)
    return !place.isVoyage && goal[2] > start[2] && steps.allSatisfy { abs($0[2]-$1[2]) < maxStep }
}, "reference journeys follow continuous routes to the landing, peak or entrance")

let morningIDs = Place.order.suffix(83).prefix(53)
let morning = places.filter { morningIDs.contains($0.id) }
check(morningIDs.first == "amberfold" && morning.filter(\.isVoyage).count == 7 && morning.allSatisfy { place in
    guard let start = place.trail.first, let goal = place.trail.last, goal[1] < 0.45, !crossesItself(place.trail) else { return false }
    return goal[2] > start[2] && zip(place.trail, place.trail.dropFirst()).allSatisfy { $0[2] <= $1[2] }
}, "morning landscapes lead to their goal without crossing themselves")

let longIDs = Place.order.suffix(30)
let longWays = places.filter { longIDs.contains($0.id) }
check(longIDs.first == "atlasgranary" && longWays.filter(\.isVoyage).count == 16 && longWays.allSatisfy { place in
    !crossesItself(place.trail) && zip(place.trail, place.trail.dropFirst()).allSatisfy { $0[2] <= $1[2] }
}, "the long journeys advance all the way without crossing themselves")
check(longWays.filter { place in place.isVoyage && !(0...10).contains { place.sails(at: Double($0) / 10) } }.count == 6,
      "a walk told in kilometres never turns into a ship")

check(Set(places.filter(\.hasGoalInCorner).map(\.id)) == [
    "rosequartz", "driftfir", "opalpine", "lemonbluff", "silkdunes", "cinderbeacon", "apricotvalley", "splitcrown"],
      "the state of the session makes room for a goal in its corner")

let heights = ["matterhorn": 4478, "fuji": 3776, "everest": 8849, "k2": 8611, "hermon": 2814]
check(places.allSatisfy { heights[$0.id] == nil || "\(heights[$0.id]!.formatted()) m" == $0.distance(at: 1) }, "summits have their official heights")

check(places.filter(\.isVoyage).count >= 22, "at least twenty-two voyages")
let additions = places.filter { !Place.original.contains($0.id) }
check(additions.allSatisfy { place in
    let route = place.trail(from: 0, to: 1)
    let length = zip(route, route.dropFirst()).reduce(CGFloat(0)) {
        $0 + hypot($1.1.x - $1.0.x, ($1.1.y - $1.0.y) * 9 / 16)
    }
    return length > 0.7 && place.landmarks?.count == 3 && place.trail.count >= 241
}, "new journeys have long routes with named landmarks")
check(additions.allSatisfy { place in
    (1...8).allSatisfy { n in
        let titles = (0...n).map { place.stopTitle($0, of: n) }
        return titles.last == place.name && Set(titles).count == n + 1
    }
}, "one to eight sessions have distinct stop names leading to the destination")
var trip = Journey(segments: 1)
check(!Place.original.contains(trip.placeID), "new travellers start at an illustration")
let preview = trip
var browsed = Set<String>()
for _ in Place.order {
    browsed.insert(trip.placeID)
    trip.previewNextPlace()
}
check(browsed == Set(Place.order) && trip.placeID == preview.placeID && trip.placesReached.isEmpty && trip.steps == 0, "every place can be previewed once without earning any")
var previous: String?
var unique = true
for _ in 0..<3 {
    var round = Set<String>()
    for _ in Place.order {
        let id = trip.placeID
        trip.advance(to: 1)
        trip.previewNextPlace()
        unique = unique && id != previous && trip.placeID == id && round.insert(id).inserted
        trip.advance(to: trip.totalSteps)
        let reached = trip.placesReached
        trip = trip.forNextSession(segments: 2)
        unique = unique && reached.first == id && reached == trip.placesReached && Set(reached).count == reached.count
        previous = id
    }
    unique = unique && round == Set(Place.order) && Set(trip.placesReached) == round
}
check(unique, "three shuffled rounds preserve the collection, avoid repeats and lock active journeys")
var old = try JSONDecoder().decode(Journey.self, from: Data(#"{"number":3,"segments":2,"steps":9}"#.utf8))
old.preparePlaces()
check(old.placeID == "halfdome" && old.placesReached == ["piton", "matterhorn", "santorini"] && old.steps == 9,
      "old numbered saves keep the picture, progress and earned places")
old.advance(to: 40)
var gone = try JSONDecoder().decode(Journey.self, from: Data(#"{"number":6,"segments":2,"steps":9}"#.utf8))
gone.preparePlaces()
check(gone.placeID == "elnido" && gone.steps == 9 && gone.placesReached.count == 6, "an old save at a place that was taken out goes on at the next one")
check(Place.order.count == 244 && Place.retired.isDisjoint(with: Place.order), "places that were taken out never come up")
let mixedTrip = places.first { $0.id == "kotor" }!
check(mixedTrip.sails(at: 0.2) && !mixedTrip.sails(at: 0.8) && !crossesItself(mixedTrip.trail), "the way to Kotor sails first and then walks up the mountain")
for id in ["copperpassage", "jadewindow", "cinderbeacon"] {
    let way = places.first { $0.id == id }!
    check(way.sails(at: 0) && way.sails(at: 0.3) && !way.sails(at: 0.7) && !way.sails(at: 1), "\(id) sails first and then walks")
}
let toSea = places.first { $0.id == "windmilltosea" }!
check(!toSea.sails(at: 0) && !toSea.sails(at: 0.6) && toSea.sails(at: 0.7) && toSea.sails(at: 1), "the way from the windmill walks first and then sails")
check(places.filter { $0.isVoyage && $0.landing == nil && $0.boarding == nil }.allSatisfy { $0.sails(at: 0) && $0.sails(at: 1) },
      "every other voyage sails all the way")
let fresh = old.forNextSession(segments: 2)
check(!Place.original.contains(fresh.placeID), "the first new destination on upgrade is an illustration")
var resumed = try JSONDecoder().decode(Journey.self, from: JSONEncoder().encode(fresh))
resumed.preparePlaces()
check(resumed == fresh, "the shuffled order survives a relaunch")

// Damaged journeys
func opened(_ json: String) -> Journey? {
    var journey = try? JSONDecoder().decode(Journey.self, from: Data(json.utf8))
    journey?.preparePlaces()
    return journey
}
let empty = opened(#"{"number":0,"segments":0,"steps":0}"#), wild = opened(#"{"number":-3,"segments":2,"steps":500}"#)
check(empty?.progress == 0 && empty?.segments == 1, "a journey without sessions opens as one session")
check(wild?.isFinished == true && wild?.progress == 1 && wild?.placeID != nil, "impossible numbers in a save do not stop the app")
let renamed = opened(#"{"number":2,"segments":2,"steps":5,"itinerary":{"past":["fuji","gone"],"remaining":["future","etna"]}}"#)
check(renamed?.placesReached == ["fuji"] && renamed?.placeID == "etna", "a place that no longer exists does not empty the collection")

// Light
check(old.dayCourse == .nightToDay && fresh.dayCourse == resumed.dayCourse, "a journey that has begun keeps its light, also after a relaunch")
check(DayCourse.nightToDay.light(at: 0) == 0 && DayCourse.nightToDay.light(at: 1) == 4, "older journeys still go from night to day")
var courses = [DayCourse.random(after: nil)]
for _ in 0..<3000 { courses.append(.random(after: courses.last)) }
check(courses.allSatisfy { c in (0...60).allSatisfy { (0...4).contains(c.light(at: Double($0) / 60)) } && c.light(at: 1) >= 1.3 },
      "the light always has pictures, and no journey arrives in the dark")
check(courses.allSatisfy { c in (0..<60).allSatisfy { abs(c.light(at: Double($0) / 60) - c.light(at: Double($0 + 1) / 60)) <= 0.11 } }, "the light never jumps")
check(zip(courses, courses.dropFirst()).allSatisfy { let d = abs($0.start - $1.start); return min(d, 8 - d) >= 1.5 }, "two journeys in a row start at different hours")
let startHours = Dictionary(grouping: courses) { Int($0.start) }
check(startHours.count == 8 && startHours.values.allSatisfy { $0.count > 100 }, "journeys start at every hour of the day")
var three = Journey(segments: 3)
three.advance(to: 59)
check(!three.isFinished && three.arrivals == 0, "two sessions and most of the third do not reach the goal")
three.advance(to: 60)
check(three.isFinished && three.arrivals == 1, "three full sessions do")

// Clock
var clock = StudyClock()
clock.startStudy(now: t0, length: 90 * minute)
check(clock.tick(now: t0 + 89 * minute, breakLength: 15 * minute) == nil, "nothing happens before the end")
check(abs(clock.fraction(now: t0 + 45 * minute) - 0.5) < 0.001, "halfway is half")
check(clock.tick(now: t0 + 90 * minute, breakLength: 15 * minute)
      == .studyEnded(StudySession(start: t0, seconds: 5400, completed: true)), "90 minutes are recorded in full")
check(clock.phase == .onBreak && clock.remaining(now: t0 + 90 * minute) == 900, "the break starts by itself")
check(clock.tick(now: t0 + 105 * minute, breakLength: 0) == .breakEnded && clock.phase == .breakOver,
      "after the break the app waits for a click")

clock = StudyClock()
clock.startStudy(now: t0, length: 90 * minute)
check(clock.stop(now: t0 + 40 * minute) == StudySession(start: t0, seconds: 2400, completed: false)
      && clock.phase == .idle, "finishing early keeps the 40 minutes")
clock.startStudy(now: t0, length: 90 * minute)
check(clock.stop(now: t0 + 20) == nil, "an accidental 20 second start is not recorded")

clock.startStudy(now: t0, length: 90 * minute)
check(clock.wake(now: t0 + 30 * minute, sleptAt: t0 + 20 * minute) == nil
      && clock.remaining(now: t0 + 30 * minute) == 70 * minute, "a 10 minute sleep is not study time")
check(clock.wake(now: t0 + 600 * minute, sleptAt: t0 + 50 * minute)?.seconds == 40 * minute
      && clock.phase == .idle, "a long sleep closes the session where it stopped")

clock.startStudy(now: t0, length: 90 * minute)
_ = clock.tick(now: t0 + 90 * minute, breakLength: 15 * minute)
check(clock.tick(now: t0 + 600 * minute, breakLength: 0) == .breakExpired && clock.phase == .idle,
      "a break that ended hours ago does not ring")

// Breaks
clock = StudyClock()
clock.startStudy(now: t0, length: 90 * minute)
check(clock.takeBreak(now: t0 + 40 * minute, length: 10 * minute)?.seconds == 40 * minute && clock.phase == .onBreak,
      "a break by choice keeps the 40 minutes")
_ = clock.tick(now: t0 + 50 * minute, breakLength: 0)
check(clock.phase == .breakOver && clock.late(now: t0 + 57 * minute) == 7 * minute, "being late is counted from the end of the break")
let own = clock.currentRest(now: t0 + 57 * minute, returning: true)
check(own == Rest(start: t0 + 40 * minute, planned: 600, taken: 17 * minute, byChoice: true, returned: true) && own?.late == 7 * minute,
      "a break by choice is recorded with its delay")
clock.startStudy(now: t0 + 57 * minute, length: 90 * minute)
check(clock.remaining(now: t0 + 57 * minute) == 50 * minute, "after it, the session goes on with the 50 minutes that were left")
check(clock.tick(now: t0 + 107 * minute, breakLength: 10 * minute) == .studyEnded(
    StudySession(start: t0 + 57 * minute, seconds: 50 * minute, completed: true)), "and then ends as usual")
let planned = clock.currentRest(now: t0 + 112 * minute, returning: true)
check(planned?.byChoice == false && planned?.late == 0, "a break at the end of a session is by the plan, and coming back early is not late")
check(clock.currentRest(now: t0 + 107 * minute + 20, returning: true) == nil, "a skipped break is not a break")
check(clock.currentRest(now: t0 + 400 * minute, returning: true)?.returned == false, "hours later nobody is just late")
check(clock.currentRest(now: t0 + 130 * minute, returning: false)?.late == 0, "finishing for the day is not late")
clock.startStudy(now: t0 + 200 * minute, length: 90 * minute)
check(clock.remaining(now: t0 + 200 * minute) == 90 * minute, "the next session is a full one")

var accident = StudyClock()
accident.startStudy(now: t0, length: 90 * minute)
check(accident.takeBreak(now: t0 + 20, length: 15 * minute) == nil && accident.currentRest(now: t0 + 10 * minute, returning: true) == nil, "a break after 20 seconds of study is not a break")

// Finishing early
clock = StudyClock()
clock.startStudy(now: t0, length: 90 * minute)
check(clock.finishEarly(now: t0 + 72 * minute, breakLength: 15 * minute)
      == StudySession(start: t0, seconds: 72 * minute, completed: false, early: 18 * minute), "finishing 18 minutes early records the 72 that were studied")
check(clock.phase == .onBreak && clock.leftOver == nil && clock.remaining(now: t0 + 72 * minute) == 15 * minute, "then the usual break starts")
clock.startStudy(now: t0 + 87 * minute, length: 90 * minute)
check(clock.remaining(now: t0 + 87 * minute) == 90 * minute, "and the next session is a full one")
check(clock.finishEarly(now: t0 + 90 * minute, breakLength: nil)?.seconds == 3 * minute && clock.phase == .idle, "after the last session no break starts")
check(clock.finishEarly(now: t0 + 91 * minute, breakLength: nil) == nil, "there is nothing to finish twice")
clock.startStudy(now: t0, length: 90 * minute)
_ = clock.takeBreak(now: t0 + 40 * minute, length: 10 * minute)
check(clock.studied(now: t0 + 45 * minute) == 40 * minute && clock.rested(now: t0 + 45 * minute) == 5 * minute, "a break knows how long it is and what came before it")
clock.startStudy(now: t0 + 50 * minute, length: 90 * minute)
check(clock.studied(now: t0 + 60 * minute) == 50 * minute, "minutes into a session include those before a break")

// Extra time
clock = StudyClock()
clock.startExtra(now: t0)
check(clock.isExtra && clock.studied(now: t0 + 23 * minute) == 23 * minute && clock.fraction(now: t0 + 23 * minute) == 0, "extra time counts up and does not move the picture")
check(clock.takeBreak(now: t0 + 23 * minute, length: 600) == nil && clock.finishEarly(now: t0 + 23 * minute, breakLength: 600) == nil && clock.phase == .studying, "it has no breaks and no end to finish before")
check(clock.wake(now: t0 + 33 * minute, sleptAt: t0 + 23 * minute) == nil, "a short sleep does not end it")
let more = clock.stop(now: t0 + 33 * minute)
check(more == StudySession(start: t0, seconds: 23 * minute, completed: false, extra: true) && !clock.isExtra && clock.phase == .idle, "and is not studied time")
clock.startExtra(now: t0)
check(clock.tick(now: t0 + 181 * minute, breakLength: 600) == .studyEnded(StudySession(start: t0, seconds: 180 * minute, completed: false, extra: true)) && clock.phase == .idle, "forgotten extra time ends after three hours, without a break")
clock.startStudy(now: t0, length: 60 * minute)
check(!clock.isExtra && clock.remaining(now: t0) == 60 * minute, "the next session is a usual one")
let longDay = History(sessions: [StudySession(start: t0, seconds: 60 * minute, completed: true, number: 1, of: 2), StudySession(start: t0 + 70 * minute, seconds: 60 * minute, completed: true, number: 2, of: 2),
                                 StudySession(start: t0 + 131 * minute, seconds: 23 * minute, completed: false, extra: true)],
                      breaks: [Rest(start: t0 + 60 * minute, planned: 300, taken: 600, byChoice: false, returned: true)],
                      notes: [Note(moment: Moment(at: t0 + 155 * minute, state: .idle, session: 2, sessions: 2), text: "Done")], calendar: calendar)
    .sittings(goals: [Goal(start: t0, seconds: 120 * minute, sessions: 2, reached: true)])
check(longDay.count == 1 && longDay[0].studied == 143 * minute && longDay[0].extra == 23 * minute && longDay[0].result == .full, "two hours and 23 minutes are one evening")
check(longDay[0].chapters.map(\.kind).last == .extra && longDay[0].chapters.count == 4 && longDay[0].chapters.last?.events.count == 1, "extra time has its own part, and the note after it is there")
check(Report(locale: Locale(identifier: "en_GB"), timeZone: calendar.timeZone).text(longDay[0]).contains("23m of it after the journey"), "the export says so too")
check(abs(longDay[0].parts.plan - 120.0 / 143) < 0.001 && longDay[0].parts.all == 1, "the line of the evening has its plan and then the extra")
let half = Sitting(start: t0, goal: Goal(start: t0, seconds: 120 * minute, sessions: 2), sessions: [StudySession(start: t0, seconds: 60 * minute, completed: true)])
check(half.parts.plan == 0.5 && half.parts.all == 0.5, "without extra time it ends where the study did")
let busy = History(sessions: longDay[0].sessions, breaks: longDay[0].breaks, calendar: calendar)
check(busy.spans(on: calendar.startOfDay(for: t0)).map(\.kind) == [.study, .planned, .late, .study, .extra] && busy.extra(on: t0) == 23 * minute && busy.total(on: t0) == 143 * minute, "extra time has its own colour in the week, and is part of the total")
check(History(sessions: [], breaks: longDay[0].breaks, calendar: calendar).late(on: t0) == 300, "the delays of a day are added up")

// Plan
let plan = Plan(start: t0, sessions: 1...3, study: 90 * minute, rest: 15 * minute)
check(plan.blocks.map(\.session) == [1, nil, 2, nil, 3] && plan.blocks[2].start == t0 + 105 * minute && plan.end == t0 + 300 * minute,
      "three sessions with two breaks, and none after the last")
check(plan.study == 270 * minute && plan.rest == 30 * minute, "the plan adds up study and breaks")
check(zip(plan.blocks, plan.blocks.dropFirst()).allSatisfy { $0.end == $1.start }, "the plan has no gaps")
let rest = Plan(start: t0, sessions: 3...3, first: 18 * minute, study: 90 * minute, rest: 15 * minute)
check(rest.blocks == [Plan.Block(start: t0, end: t0 + 18 * minute, session: 3)], "what is left of a session is planned as it is")

// Notes
check(Moment(at: t0, state: .studying, session: 2, sessions: 3, minutes: 34).summary == "Session 2 of 3, 34 min in"
      && Moment(at: t0, state: .late, session: 2, minutes: 7).summary == "Break after session 2, 7 min late"
      && Moment(at: t0, state: .onBreak, session: 1, minutes: 4, byChoice: true).summary == "Break in session 1, 4 min in"
      && Moment(at: t0, state: .idle).summary.isEmpty, "a note says when in the day it was written")

let restDay = History(sessions: [StudySession(start: t0, seconds: 40 * minute, completed: false)], breaks: [own!, planned!], calendar: calendar)
check(restDay.breakSummary(days: 7, now: t0 + 120 * minute)
      == History.BreakSummary(planned: 1, chosen: 1, returned: 2, onTime: 1, late: 7 * minute), "the week sums up breaks and delays")
check(restDay.spans(on: calendar.startOfDay(for: t0)).map(\.kind) == [.study, .chosen, .late, .planned], "a day is laid out in order")

// History. 27 December 2026 is a Sunday, the first day of the week here.
func history(_ days: [(Int, Double)]) -> History {
    History(sessions: days.map { StudySession(start: date($0.0), seconds: $0.1 * 60, completed: $0.1 >= 90) },
            calendar: calendar)
}
let sample = history([(26, 90), (27, 30), (28, 90), (28, 20)])
check(sample.today(now: t0) == 110 * minute, "today adds up its sessions")
check(sample.thisWeek(now: t0) == 140 * minute, "the week starts on Sunday")
check(sample.cubesSolved == 2, "only full segments solve a cube")
check(history([]).streak(now: t0) == 0, "no history, no streak")
check(history([(26, 90), (27, 90)]).streak(now: t0) == 2, "today does not break the streak before it is over")
check(history([(26, 90), (27, 90), (28, 10)]).streak(now: t0) == 2, "10 minutes are not a study day")
check(history([(27, 15), (27, 15), (28, 90)]).streak(now: t0) == 2, "short sessions in one day add up")
check(history([(21, 90), (22, 90), (24, 90), (25, 90)]).streak(now: date(25)) == 4, "one missed day is forgiven")
check(history([(20, 90), (21, 90), (24, 90), (25, 90)]).streak(now: date(25)) == 2, "two missed days in a week break it")
check(history([(24, 90), (25, 90), (28, 90)]).streak(now: t0) == 3, "each week forgives its own day")

// Planned and studied
let hour = 60 * minute
let twoHours = Goal(start: t0, seconds: 2 * hour, sessions: 2)
func at(_ minutes: Double) -> Date { t0 + minutes * minute }
func mark(_ minutes: Double, _ session: Int) -> Moment { Moment(at: at(minutes), state: .studying, session: session, sessions: 2, minutes: 5) }
let evening = History(
    sessions: [StudySession(start: t0, seconds: hour, completed: true), StudySession(start: at(75), seconds: 31 * minute, completed: false)],
    breaks: [Rest(start: at(60), planned: 15 * minute, taken: 15 * minute, byChoice: false, returned: true)],
    notes: [Note(moment: mark(80, 2), text: "עייף"), Note(moment: Moment(at: at(110), state: .idle), text: "bed")],
    phone: [mark(48, 1)], calendar: calendar)
var sat = evening.sittings(goals: [twoHours])
check(sat.count == 1 && sat[0].studied == 91 * minute && sat[0].result == .short, "an hour and a half of two hours is short of the plan")
check(sat[0].notes.count == 2 && sat[0].phone.count == 1 && sat[0].breaks.count == 1, "notes, breaks and the phone belong to the studying around them")
var reached = twoHours; reached.reached = true
check(evening.sittings(goals: [reached])[0].result == .finishedEarly, "finished with what was planned is not short")
check(evening.sittings()[0].goal?.seconds == 2 * hour && evening.sittings()[0].result == .short, "older data finds its plan through the notes")
check(History(sessions: evening.sessions, calendar: calendar).sittings()[0].result == .unknown, "without any trace of a plan nothing is claimed")
var full = evening; full.sessions[1].seconds = hour
check(full.sittings(goals: [twoHours])[0].result == .full, "all of the time is all of the plan")
var no = twoHours; no.reached = false
check(full.sittings(goals: [no])[0].result == .short, "one's own mark counts more than the minutes")
var later = evening; later.sessions.append(StudySession(start: at(300), seconds: hour, completed: true))
check(later.sittings().count == 2, "hours later is another time")
check(evening.sittings(goals: [twoHours, Goal(start: at(75), seconds: hour, sessions: 1)]).count == 2, "a new plan begins a new one")
let lone = History(sessions: [], notes: [Note(moment: Moment(at: t0, state: .idle), text: "hi")], calendar: calendar).sittings()
check(lone.count == 1 && lone[0].sessions.isEmpty && lone[0].result == .unknown, "a note without studying is not lost")
let report = Report(locale: Locale(identifier: "en_GB"), timeZone: calendar.timeZone).text(sat[0])
check(report.contains("Studied 1h 31m of 2h planned. Phone: 1.") && report.contains("Session 2 of 2, ") && report.contains("  עייף"), "the notes can be taken along")

// Dots on a day
var dots = DayStrip.marks([100, 103, 200], width: 300, dot: 5)
check(dots == [.init(from: 100, to: 103, items: [0, 1]), .init(from: 200, to: 200, items: [2])], "two touches a moment apart are one longer dot")
check(DayStrip.marks([0, 300], width: 300, dot: 5).map(\.from) == [2.5, 297.5], "dots stay inside the strip")
for width in [60.0, 150, 400] {
    dots = DayStrip.marks((0..<80).map { Double($0) / 79 * width }, width: width, dot: 5)
    check(dots.flatMap(\.items) == Array(0..<80) && zip(dots, dots.dropFirst()).allSatisfy { $1.from - $0.to >= 6 }, "80 touches in \(Int(width)) points: none is lost, and no two dots touch")
}

// Sessions and breaks of one evening
var parts = sat[0].chapters
check(parts.map(\.name) == ["Session 1 of 2", nil, "Session 2 of 2", nil], "two sessions, the break between them, and what came after")
check(parts[0].events.count == 1 && parts[1].events.isEmpty && parts[2].events.count == 1 && parts[3].kind == .outside, "everything is in the part where it happened")
let halfTime = Sitting(start: t0, goal: twoHours,
    sessions: [StudySession(start: t0, seconds: 20 * minute, completed: false), StudySession(start: at(30), seconds: 40 * minute, completed: true)],
    breaks: [Rest(start: at(20), planned: 10 * minute, taken: 10 * minute, byChoice: true, returned: true)])
parts = halfTime.chapters
check(parts.count == 1 && parts[0].studied == hour && parts[0].end == at(70) && parts[0].events.count == 1, "a break in the middle does not cut a session in two")
let again = Sitting(start: t0, sessions: [StudySession(start: t0, seconds: 20 * minute, completed: false, number: 2, of: 3), StudySession(start: at(40), seconds: hour, completed: true, number: 2, of: 3)])
check(again.chapters.map(\.name) == ["Session 2 of 3", "Session 2 of 3"], "a session that was stopped and done again keeps its number")

// Choosing days to export
let studyDays = [0, 5, 6, 13, 14, 29, 200].map { calendar.date(byAdding: .day, value: -$0, to: calendar.startOfDay(for: t0))! }
check(ExportRange.allCases.map { $0.days(from: studyDays, now: t0, calendar: calendar).count } == [3, 4, 6, 7], "a week, two weeks, a month and everything")
let notesOnly = Report(locale: Locale(identifier: "en_GB"), timeZone: calendar.timeZone, onlyNotes: true)
check(!notesOnly.text(sat).contains("Phone") && notesOnly.text(sat).contains("עייף") && notesOnly.text([halfTime]) == "\n", "only the notes")

// Store
let folder = FileManager.default.temporaryDirectory.appendingPathComponent("farpoint-tests-\(UUID())")
let store = Store(folder: folder)
check(store.load() == SavedData(), "the first launch starts empty")
var saved = SavedData(sessions: [StudySession(start: t0, seconds: 5400, completed: true)], puzzle: part)
try store.save(saved)
check(store.load() == saved, "what is saved is what is loaded")
saved.breaks = [own!]
try store.save(saved)
check(store.load() == saved, "breaks are saved too")
saved.notes = [Note(moment: Moment(at: t0, state: .studying, session: 1, sessions: 3, minutes: 80), text: "90 דקות זה יותר מדי 😴")]
saved.phone = [Moment(at: t0, state: .studying, session: 1, sessions: 3, minutes: 12)]
try store.save(saved)
check(store.load() == saved, "notes and phone touches are saved too")
let marked = History(sessions: [], notes: saved.notes!, phone: saved.phone!, calendar: calendar)
check(marked.phone(on: t0).count == 1 && marked.notes(on: t0).count == 1 && marked.phone(on: date(27)).isEmpty, "they belong to their day")
saved.goals = [reached]
try store.save(saved)
check(store.load() == saved, "plans are saved too")
saved.unfinished = StudySession(start: t0, seconds: 1200, completed: false)
try store.save(saved)
check(store.load().sessions.count == 2 && store.load().unfinished == nil, "a crash keeps the unfinished session")
try Data(#"{"sessions":[{"completed":true,"seconds":5400,"start":"2026-12-28T10:00:00Z"}],"puzzle":{"scramble":[],"done":0}}"#.utf8).write(to: store.file)
check(store.load().sessions.count == 1 && store.load().journey == nil && store.load().breaks == nil && store.load().notes == nil, "data from version 0.1 still loads")
try Data("not json".utf8).write(to: store.file)
check(store.load().sessions == [StudySession(start: t0, seconds: 5400, completed: true)], "an unreadable file does not stop the app, and the last copy is used")
let kept = try FileManager.default.contentsOfDirectory(atPath: folder.path)
check(kept.contains { $0.hasPrefix("data-unreadable") }, "an unreadable file is kept aside")

// Backups
let locked = folder.appendingPathComponent("locked")
try FileManager.default.createDirectory(at: locked, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o500])
check((try? Store(folder: locked).save(SavedData())) == nil, "a save that does not work is reported")
let safe = Store(folder: folder.appendingPathComponent("safe"))
var two = SavedData(sessions: [StudySession(start: t0, seconds: 5400, completed: true)])
try safe.save(two, today: t0)
two.sessions.append(StudySession(start: t0 + 6000, seconds: 5400, completed: true))
try safe.save(two, today: t0)
try FileManager.default.removeItem(at: safe.file)
check(safe.load() == two, "a deleted file comes back from today's copy")
try Data("{ damaged".utf8).write(to: safe.file)
check(safe.load() == two, "a damaged file comes back from today's copy")
try Data().write(to: safe.file)
check(safe.load() == two, "so does an empty one")
try Data("damaged".utf8).write(to: safe.backups.appendingPathComponent("data-2026-12-29.json"))
try? FileManager.default.removeItem(at: safe.file)
check(safe.load() == two, "a damaged copy is passed over for the one before it")
try Data("mine".utf8).write(to: safe.backups.appendingPathComponent("notes.txt"))
for day in 0..<40 { try safe.save(two, today: t0 + Double(day) * 86400) }
let copies = try FileManager.default.contentsOfDirectory(atPath: safe.backups.path)
check(copies.count == Store.backupsKept + 1 && copies.contains("notes.txt"), "30 days are kept, and other files are left alone")

// The former name
let former = folder.appendingPathComponent("Former"), current = folder.appendingPathComponent("Current")
check(FormerName.bring(from: former, to: current) == current && !FileManager.default.fileExists(atPath: current.path), "without old statistics there is nothing to bring")
try Store(folder: former).save(two, today: t0)
check(FormerName.bring(from: former, to: current) == current && Store(folder: current).load() == two, "statistics come over from the former name")
check(try FileManager.default.contentsOfDirectory(atPath: current.appendingPathComponent("Backups").path).count == 1, "and so do the backups")
check(Store(folder: former).load() == two, "the old folder stays as it was")
try Store(folder: current).save(SavedData(), today: t0)
_ = FormerName.bring(from: former, to: current)
check(Store(folder: current).load() == SavedData(), "they never replace statistics that are already there")
check(FormerName.bring(from: former, to: locked.appendingPathComponent("New")) == former, "if copying fails, the old folder is used")
try? FileManager.default.removeItem(at: folder)

print(failures == 0 ? "\nAll tests passed." : "\n\(failures) failed.")
exit(failures == 0 ? 0 : 1)
