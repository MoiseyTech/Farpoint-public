import Foundation

typealias IntVector = SIMD3<Int>

/// One turn of an outer layer. `axis` is 0, 1 or 2 (x, y, z), `layer` is -1 or 1,
/// `turns` is the number of quarter turns: 1, -1 or 2.
struct Move: Codable, Equatable {
    var axis: Int
    var layer: Int
    var turns: Int

    var inverse: Move { Move(axis: axis, layer: layer, turns: turns == 2 ? 2 : -turns) }
}

struct Sticker: Equatable {
    var position: IntVector
    var normal: IntVector
    /// Index of the face this sticker belongs to on a solved cube (0...5).
    let color: Int
}

struct Cube: Equatable {
    private(set) var stickers: [Sticker]

    static let faces: [IntVector] = [
        IntVector(1, 0, 0), IntVector(-1, 0, 0),
        IntVector(0, 1, 0), IntVector(0, -1, 0),
        IntVector(0, 0, 1), IntVector(0, 0, -1),
    ]

    init() {
        stickers = Cube.faces.enumerated().flatMap { color, normal -> [Sticker] in
            let axis = (0..<3).first { normal[$0] != 0 }!
            let (u, v) = ((axis + 1) % 3, (axis + 2) % 3)
            return (-1...1).flatMap { a in
                (-1...1).map { b in
                    var position = normal
                    position[u] = a
                    position[v] = b
                    return Sticker(position: position, normal: normal, color: color)
                }
            }
        }
    }

    mutating func apply(_ move: Move) {
        for i in stickers.indices where stickers[i].position[move.axis] == move.layer {
            stickers[i].position = Cube.rotate(stickers[i].position, axis: move.axis, turns: move.turns)
            stickers[i].normal = Cube.rotate(stickers[i].normal, axis: move.axis, turns: move.turns)
        }
    }

    var isSolved: Bool {
        Cube.faces.allSatisfy { face in
            Set(stickers.filter { $0.normal == face }.map(\.color)).count == 1
        }
    }

    static func rotate(_ vector: IntVector, axis: Int, turns: Int) -> IntVector {
        let (u, v) = ((axis + 1) % 3, (axis + 2) % 3)
        var result = vector
        for _ in 0..<((turns % 4 + 4) % 4) {
            (result[u], result[v]) = (-result[v], result[u])
        }
        return result
    }
}

/// The cube being solved: a scramble, and how many moves of its solution are done.
struct CubePuzzle: Codable, Equatable {
    static let length = 20

    private(set) var scramble: [Move] = []
    private(set) var done = 0

    var isSolved: Bool { done >= scramble.count }
    var remaining: Int { scramble.count - done }

    static func scrambled<G: RandomNumberGenerator>(using generator: inout G) -> CubePuzzle {
        var puzzle = CubePuzzle()
        while puzzle.scramble.count < length {
            let move = Move(
                axis: Int.random(in: 0...2, using: &generator),
                layer: Bool.random(using: &generator) ? 1 : -1,
                turns: [1, -1, 2].randomElement(using: &generator)!)
            // Two turns in a row on the same axis can cancel each other out.
            if move.axis != puzzle.scramble.last?.axis { puzzle.scramble.append(move) }
        }
        return puzzle
    }

    func solutionMove(_ index: Int) -> Move { scramble[scramble.count - 1 - index].inverse }

    /// Moves the solution forward to `target` moves and returns the moves that were made.
    mutating func advance(to target: Int) -> [Move] {
        let target = min(target, scramble.count)
        guard target > done else { return [] }
        let moves = (done..<target).map(solutionMove)
        done = target
        return moves
    }

    var cube: Cube {
        var cube = Cube()
        scramble.forEach { cube.apply($0) }
        (0..<done).forEach { cube.apply(solutionMove($0)) }
        return cube
    }
}
