import Foundation

/// Dots along one day of the statistics. Every dot stands where it happened. Things that happened
/// so close together that their dots would touch become one longer dot.
struct DayStrip {
    struct Mark: Equatable {
        /// The middle of the first and of the last thing it stands for.
        var from: Double, to: Double
        /// Which of them it stands for, in order of time.
        var items: [Int]
    }

    /// - Parameter all: where each of them happened, from the left edge, in order.
    static func marks(_ all: [Double], width: Double, dot: Double) -> [Mark] {
        var marks: [Mark] = []
        for (i, x) in all.enumerated() {
            let x = min(max(x, dot / 2), max(dot / 2, width - dot / 2))
            if let last = marks.last, x - last.to < dot + 1 {
                marks[marks.count - 1].to = max(last.to, x)
                marks[marks.count - 1].items.append(i)
            } else {
                marks.append(Mark(from: x, to: x, items: [i]))
            }
        }
        return marks
    }
}
