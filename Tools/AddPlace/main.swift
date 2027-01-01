import AppKit

// Turns five pictures from anywhere into a place for the app: crops them to 16:9, saves them as
// HEIC files up to 2560 x 1440, and writes the trail file. It never writes over an existing place.
func fail(_ message: String) -> Never { print("Error: " + message); exit(1) }

let a = Array(CommandLine.arguments.dropFirst())
guard a.count == 13 || a.count == 16 else {
    fail("""
    expected 13 values, optionally followed by three landmark names:
      add-place <output folder> <id> <name> <region> <climb|voyage|walk> "<x,y x,y ...>" <start value> <end value> <night> <late night> <dawn> <sunrise> <morning>
      The points go from the start to the goal, x and y from 0 to 1, y down.
      A "|" after a point ends a leg there. Every leg takes an equal share of the journey, so with two of
      them the stops of three sessions stand exactly on the landmarks.
      A "^" after a point marks the shore: a voyage goes on by foot from there, and a walk goes on by ship.
      The values are metres of height for a climb, or kilometres for a voyage and for a walk that does not lead up.
      Optional landmarks name the start, first third and second third.
    """)
}
let output = URL(fileURLWithPath: a[0]), id = a[1], pictures = Array(a[8...12])
guard id.range(of: "^[a-z0-9]+$", options: .regularExpression) != nil else { fail("the id may only have small English letters and digits") }
guard ["climb", "voyage", "walk"].contains(a[4]) else { fail("the kind is climb, voyage or walk") }
guard let first = Double(a[6]), let last = Double(a[7]), last > first else { fail("the end value must be higher than the start value") }
guard !FileManager.default.fileExists(atPath: output.appendingPathComponent("\(id).json").path) else { fail("\(id) already exists") }
let words = a[5].split(separator: " ")
let points = words.filter { $0 != "|" && $0 != "^" }.map { $0.split(separator: ",").compactMap { Double($0) } }
guard points.count >= 2, points.allSatisfy({ $0.count == 2 && $0.allSatisfy { (0.02...0.98).contains($0) } }) else {
    fail("the trail needs at least 2 points, each between 0.02 and 0.98")
}

// The points where a leg ends, the goal included.
var ends: [Int] = []
var seen = 0
var shore: Int?
for word in words {
    if word == "|" { ends.append(seen - 1) } else if word == "^" { shore = seen - 1 } else { seen += 1 }
}
ends.append(points.count - 1)
guard ends.first! > 0, zip(ends, ends.dropFirst()).allSatisfy({ $0 < $1 }) else { fail("every leg needs points of its own") }
guard shore == nil || (a[4] != "climb" && (1..<points.count - 1).contains(shore!)) else { fail("the shore is a point on the way of a voyage or a walk") }

// A smooth line through the points, then 241 points along it, evenly spaced within each leg.
var line: [[Double]] = []
for i in 0..<points.count - 1 {
    let p = [points[max(0, i - 1)], points[i], points[i + 1], points[min(points.count - 1, i + 2)]]
    for step in 0..<100 {
        let t = Double(step) / 100
        line.append((0..<2).map { k in
            let (b, c) = (p[1][k], p[2][k]), (m, n) = ((p[2][k] - p[0][k]) / 2, (p[3][k] - p[1][k]) / 2)
            return min(0.98, max(0.02, b + m * t + (3 * (c - b) - 2 * m - n) * t * t + (2 * (b - c) + m + n) * t * t * t))
        })
    }
}
line.append(points.last!)
var along = [0.0]
for i in 1..<line.count { along.append(along[i - 1] + hypot((line[i][0] - line[i - 1][0]) * 16, (line[i][1] - line[i - 1][1]) * 9)) }
guard along.last! > 0 else { fail("the trail has no length") }
var segment = 0
let trail: [[Double]] = (0...240).map { n in
    let part = Double(n) / 240, leg = min(ends.count - 1, n * ends.count / 240)
    let from = leg == 0 ? 0 : along[ends[leg - 1] * 100], to = along[ends[leg] * 100]
    let target = from + (to - from) * (part * Double(ends.count) - Double(leg))
    while segment < line.count - 2, along[segment + 1] < target { segment += 1 }
    let length = along[segment + 1] - along[segment], rest = length > 0 ? min(1, (target - along[segment]) / length) : 0
    let spot = (0..<2).map { line[segment][$0] + (line[segment + 1][$0] - line[segment][$0]) * rest }
    return spot.map { ($0 * 10000).rounded() / 10000 } + [n == 240 ? last : ((first + (last - first) * part) * 100).rounded() / 100]
}

// The part of the whole way that lies before the shore.
let shorePart: Double? = shore.map { point in
    let leg = ends.firstIndex { point <= $0 }!, from = leg == 0 ? 0 : along[ends[leg - 1] * 100]
    let part = (along[point * 100] - from) / (along[ends[leg] * 100] - from)
    return ((Double(leg) + part) / Double(ends.count) * 1000).rounded() / 1000
}

// Everything is prepared before the first file is written.
let ready: [Data] = pictures.map { path in
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { fail("cannot read \(path)") }
    // Upsampling a smaller painting wastes memory in the large window without adding detail.
    let factor = min(160, image.width / 16, image.height / 9)
    guard factor > 0 else { fail("picture too small: \(path)") }
    let w = Double(factor * 16), h = Double(factor * 9)
    let context = CGContext(data: nil, width: Int(w), height: Int(h), bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.interpolationQuality = .high
    let scale = max(w / Double(image.width), h / Double(image.height))
    let size = CGSize(width: Double(image.width) * scale, height: Double(image.height) * scale)
    context.draw(image, in: CGRect(x: (w - size.width) / 2, y: (h - size.height) / 2, width: size.width, height: size.height))
    let data = NSMutableData()
    guard let file = CGImageDestinationCreateWithData(data, "public.heic" as CFString, 1, nil) else { fail("cannot make a HEIC file") }
    CGImageDestinationAddImage(file, context.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.7] as CFDictionary)
    guard CGImageDestinationFinalize(file) else { fail("cannot make a HEIC file") }
    return data as Data
}
var place: [String: Any] = ["id": id, "name": a[2], "place": a[3], "isVoyage": a[4] != "climb", "trail": trail]
if a[4] == "voyage", let shorePart { place["landing"] = shorePart }
if a[4] == "walk" { place[shorePart == nil ? "landing" : "boarding"] = shorePart ?? 0 }
if a.count == 16 { place["landmarks"] = Array(a.suffix(3)) }
do {
    for (n, data) in ready.enumerated() { try data.write(to: output.appendingPathComponent("\(id)-\(n).heic")) }
    try JSONSerialization.data(withJSONObject: place, options: .sortedKeys).write(to: output.appendingPathComponent("\(id).json"))
} catch { fail("\(error.localizedDescription)") }
print("Added \(id). Now add \"\(id)\" to the end of Place.order in Sources/Core/Journey.swift.")
