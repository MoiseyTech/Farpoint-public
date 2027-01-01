import Foundation

/// The hours a journey will take if nothing changes: its sessions, and the breaks between them.
struct Plan: Equatable {
    struct Block: Equatable {
        var start: Date, end: Date
        /// The number of the session, or nil for a break.
        var session: Int?
        var length: TimeInterval { end.timeIntervalSince(start) }
    }

    private(set) var blocks: [Block] = []

    /// `first` is the length of the first session, which is shorter when a break cut it in two.
    init(start: Date, sessions: ClosedRange<Int>, first: TimeInterval? = nil, study: TimeInterval, rest: TimeInterval) {
        var time = start
        for number in sessions {
            if number > sessions.lowerBound {
                blocks.append(Block(start: time, end: time + rest, session: nil))
                time += rest
            }
            let length = number == sessions.lowerBound ? first ?? study : study
            blocks.append(Block(start: time, end: time + length, session: number))
            time += length
        }
    }

    var start: Date { blocks[0].start }
    var end: Date { blocks[blocks.count - 1].end }
    var study: TimeInterval { blocks.filter { $0.session != nil }.reduce(0) { $0 + $1.length } }
    var rest: TimeInterval { blocks.filter { $0.session == nil }.reduce(0) { $0 + $1.length } }
}
