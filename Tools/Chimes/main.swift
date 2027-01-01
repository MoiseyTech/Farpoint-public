import Foundation

// Makes the sounds of the app from nothing, so they belong to the project.
// Every sound grows out of silence: no hard beginning, no high tones, and a long soft end.
// swiftc -O Tools/Chimes/main.swift -o build/chimes && build/chimes <folder>

let rate = 44100.0
struct Note { let pitch: Double, at: Double, loud: Double }
struct Family {
    let name: String, attack: Double, decay: Double, length: Double
    /// Overtones: how many times the pitch, how loud, and how much faster they fade.
    let tones: [(Double, Double, Double)]
    let sounds: [(String, [Note])]
}

let d3 = 146.83, a3 = 220.0, d4 = 293.66, e4 = 329.63, fis4 = 369.99, a4 = 440.0
func run(_ pitches: [Double], _ gap: Double) -> [Note] {
    pitches.enumerated().map { Note(pitch: $1, at: Double($0) * gap, loud: $0 == 0 ? 0.8 : 1) }
}

let families = [
    // Two warm notes, like a soft electric piano. Down for a break, up for going on.
    Family(name: "warm", attack: 0.07, decay: 1.1, length: 4.2, tones: [(1, 1, 1), (2, 0.16, 1.8), (3, 0.04, 2.6)],
           sounds: [("break", run([a4, d4], 0.55)), ("back", run([d4, a4], 0.55)), ("arrival", run([d4, fis4, a4], 0.5))]),
    // One low bowl. Two tones close to each other make it sway.
    Family(name: "bowl", attack: 0.28, decay: 1.9, length: 6, tones: [(1, 1, 1), (1.006, 0.7, 1), (2.71, 0.10, 1.7), (2.72, 0.07, 1.7)],
           sounds: [("break", run([a3], 0)), ("back", run([d4], 0)), ("arrival", run([a3, d4], 1.1))]),
    // A chord that breathes in and out, with no strike at all.
    Family(name: "breath", attack: 1.1, decay: 1.3, length: 5.5, tones: [(1, 1, 1), (1.004, 0.8, 1), (2, 0.10, 1.3)],
           sounds: [("break", [Note(pitch: d3, at: 0, loud: 0.8), Note(pitch: a3, at: 0, loud: 0.8), Note(pitch: fis4, at: 0.35, loud: 0.45)]),
                    ("back", [Note(pitch: a3, at: 0, loud: 0.8), Note(pitch: e4, at: 0, loud: 0.6), Note(pitch: a4, at: 0.35, loud: 0.45)]),
                    ("arrival", [Note(pitch: d3, at: 0, loud: 0.8), Note(pitch: a3, at: 0.3, loud: 0.8), Note(pitch: d4, at: 0.6, loud: 0.6), Note(pitch: fis4, at: 0.9, loud: 0.5)])]),
]

func sound(_ family: Family, _ notes: [Note]) -> [Double] {
    var out = [Double](repeating: 0, count: Int(family.length * rate))
    for note in notes {
        let first = Int(note.at * rate)
        for i in first..<out.count {
            let t = Double(i - first) / rate
            // A cosine rise has no corner at either end.
            let rise = t < family.attack ? 0.5 - 0.5 * cos(.pi * t / family.attack) : 1
            let fall = max(0, t - family.attack) / family.decay
            for (times, loud, faster) in family.tones {
                out[i] += note.loud * loud * rise * exp(-fall * faster) * sin(2 * .pi * note.pitch * times * t)
            }
        }
    }
    // A small room around it.
    for (delay, loud) in [(0.031, 0.22), (0.047, 0.18), (0.071, 0.13), (0.113, 0.09)] {
        let d = Int(delay * rate)
        for i in d..<out.count { out[i] += out[i - d] * loud }
    }
    let peak = out.map(abs).max()!, end = Int(0.8 * rate)
    return out.enumerated().map { i, x in x / peak * 0.16 * min(1, Double(out.count - 1 - i) / Double(end)) }
}

func write(_ samples: [Double], to url: URL) throws {
    var data = Data()
    func add<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
    let bytes = UInt32(samples.count * 2)
    data.append(contentsOf: Array("RIFF".utf8)); add(36 + bytes); data.append(contentsOf: Array("WAVEfmt ".utf8))
    add(UInt32(16)); add(UInt16(1)); add(UInt16(1)); add(UInt32(rate)); add(UInt32(rate) * 2); add(UInt16(2)); add(UInt16(16))
    data.append(contentsOf: Array("data".utf8)); add(bytes)
    for x in samples { add(Int16(x * 32767)) }
    try data.write(to: url)
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for family in families {
    for (name, notes) in family.sounds { try write(sound(family, notes), to: folder.appendingPathComponent("\(family.name)-\(name).wav")) }
}
