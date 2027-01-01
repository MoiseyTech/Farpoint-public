import Foundation

/// What was meant to be studied when studying started from rest.
struct Goal: Codable, Equatable {
    var start: Date
    /// Study time without the breaks.
    var seconds: TimeInterval
    var sessions: Int
    /// The answer to "did you finish what you planned?". Nil when it was not asked.
    var reached: Bool?
}

/// One stretch of studying, from sitting down to getting up, with everything that happened in it.
struct Sitting: Equatable, Identifiable {
    enum Result: Equatable {
        /// All of the planned time, or finished with what was planned before the time was up.
        case full, finishedEarly
        /// Less than planned.
        case short
        /// Still going on, or from a version that did not keep the plan.
        case open, unknown
    }

    var start: Date
    var goal: Goal?
    var sessions: [StudySession] = []
    var breaks: [Rest] = []
    var notes: [Note] = []
    var phone: [Moment] = []
    var isRunning = false

    var id: Date { start }
    var studied: TimeInterval { sessions.reduce(0) { $0 + $1.seconds } }

    /// The parts of a line of everything that was planned and studied: where the plan ends, and where the extra time does.
    var parts: (plan: Double, all: Double) {
        let whole = max(goal?.seconds ?? 0, studied)
        return whole > 0 ? ((studied - extra) / whole, studied / whole) : (0, 0)
    }

    /// What was studied on top, after the journey was over.
    var extra: TimeInterval { sessions.filter { $0.extra == true }.reduce(0) { $0 + $1.seconds } }
    var end: Date { max(sessions.map { $0.start + $0.seconds }.max() ?? start, notes.last?.moment.at ?? start) }
    /// When the studying itself ended.
    var studyEnd: Date { sessions.map { $0.start + $0.seconds }.max() ?? end }

    var result: Result {
        if isRunning { return .open }
        guard let goal, !sessions.isEmpty else { return .unknown }
        // The mark that was given counts more than the minutes.
        if goal.reached == false { return .short }
        if studied >= goal.seconds - 60 { return .full }
        return goal.reached == true ? .finishedEarly : .short
    }

}

/// A part of the studying: one session, or the break after it, with what happened in it.
struct Chapter: Equatable {
    enum Kind: Equatable {
        case session(number: Int, of: Int?)
        /// Studying on after the journey was over.
        case extra
        case rest(Rest)
        /// A break that is not over yet, or time before and after studying.
        case resting, outside
    }
    struct Event: Equatable {
        enum Kind: Equatable { case rest(Rest), phone(Moment), note(Note) }
        var at: Date
        var kind: Kind
    }

    var kind: Kind
    var start: Date, end: Date
    /// Study time, without a break in the middle.
    var studied: TimeInterval = 0
    /// The session reached its end, or was finished before it.
    var isDone = false
    var events: [Event] = []
}

extension Sitting {
    var chapters: [Chapter] {
        var all: [Chapter] = []
        // A break taken in the middle of a session belongs inside it.
        let inside = breaks.filter(\.byChoice), between = breaks.filter { !$0.byChoice }
        for part in sessions.sorted(by: { $0.start < $1.start }) {
            let end = part.start + part.seconds, done = part.completed || part.early != nil
            if part.extra == true {
                all.append(Chapter(kind: .extra, start: part.start, end: end, studied: part.seconds, isDone: true))
                continue
            }
            if let last = all.last, !last.isDone, inside.contains(where: { $0.start >= last.end - 2 && $0.start <= part.start }),
               case .session(let number, _) = last.kind, part.number == nil || part.number == number {
                all[all.count - 1].end = end
                all[all.count - 1].studied += part.seconds
                all[all.count - 1].isDone = done
                continue
            }
            // Older data does not know the number, but a note or a touch of the phone from that time does.
            let moment = (phone + notes.map(\.moment)).first { $0.state == .studying && $0.at >= part.start && $0.at <= end + 1 }
            let next = all.last.map { last -> Int in
                guard case .session(let number, _) = last.kind else { return 1 }
                return last.isDone ? number + 1 : number
            } ?? 1
            let number = part.number ?? moment?.session ?? next
            let of = part.of ?? moment?.sessions ?? goal?.sessions
            all.append(Chapter(kind: .session(number: number, of: of.flatMap { $0 >= number ? $0 : nil }),
                               start: part.start, end: end, studied: part.seconds, isDone: done))
        }
        all += between.map { Chapter(kind: .rest($0), start: $0.start, end: $0.start + $0.taken) }
        all.sort { $0.start < $1.start }

        let events = inside.map { Chapter.Event(at: $0.start, kind: .rest($0)) } + phone.map { Chapter.Event(at: $0.at, kind: .phone($0)) }
            + notes.map { Chapter.Event(at: $0.moment.at, kind: .note($0)) }
        for event in events.enumerated().sorted(by: { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }).map(\.element) {
            var kind = Chapter.Kind.outside
            if case .rest(let rest) = event.kind, let i = all.lastIndex(where: { $0.start <= event.at && $0.studied > 0 }) {
                all[i].end = max(all[i].end, event.at + rest.taken)
                all[i].events.append(event)
                continue
            }
            // Written after the last session, about all of it.
            if case .note(let note) = event.kind, note.moment.state == .idle, note.moment.session != nil,
               let i = all.lastIndex(where: { $0.start <= event.at && $0.studied > 0 }) {
                all[i].events.append(event)
                continue
            }
            if case .note(let note) = event.kind, note.moment.state == .onBreak || note.moment.state == .late { kind = .resting }
            let i = all.lastIndex { $0.start <= event.at }
            // Sessions and breaks follow each other within moments. Anything later is not in them.
            if let i, event.at <= all[i].end + 60 || all[i].kind == kind {
                all[i].events.append(event)
                all[i].end = max(all[i].end, event.at)
            } else {
                all.insert(Chapter(kind: kind, start: event.at, end: event.at, events: [event]), at: (i ?? -1) + 1)
            }
        }
        return all
    }
}

extension History {
    /// Every stretch of studying, the oldest first. A goal begins a new one. Before version 0.10 goals were
    /// not kept, so there two hours without studying do.
    func sittings(goals: [Goal] = []) -> [Sitting] {
        let goals = goals.sorted { $0.start < $1.start }
        var all: [Sitting] = []
        for session in sessions.sorted(by: { $0.start < $1.start }) {
            let goal = goals.last { $0.start <= session.start }
            // The longest break and the longest delay after it still belong to the same plan.
            let longest = goal == nil ? StudyClock.longDelay : 2 * StudyClock.longDelay + 600
            if let last = all.last, last.goal?.start == goal?.start, session.start.timeIntervalSince(last.studyEnd) <= longest {
                all[all.count - 1].sessions.append(session)
            } else {
                let isUsed = goal != nil && all.last?.goal?.start == goal?.start
                all.append(Sitting(start: session.start, goal: isUsed ? nil : goal, sessions: [session]))
            }
        }
        /// The one that was going on, or the last before it on the same day, or the next.
        func home(_ date: Date) -> Int? {
            if let i = all.lastIndex(where: { $0.start <= date }),
               calendar.isDate(all[i].studyEnd, inSameDayAs: date) || date.timeIntervalSince(all[i].studyEnd) <= StudyClock.longDelay { return i }
            return all.firstIndex { $0.start > date && calendar.isDate($0.start, inSameDayAs: date) }
        }
        for rest in breaks { if let i = home(rest.start) { all[i].breaks.append(rest) } }
        for touch in phone { if let i = home(touch.at) { all[i].phone.append(touch) } }
        var loose: [Date: [Note]] = [:]
        for note in notes.sorted(by: { $0.moment.at < $1.moment.at }) {
            if let i = home(note.moment.at) { all[i].notes.append(note) } else { loose[calendar.startOfDay(for: note.moment.at), default: []].append(note) }
        }
        for i in all.indices where all[i].goal == nil { all[i].goal = all[i].impliedGoal }
        all += loose.values.map { Sitting(start: $0[0].moment.at, notes: $0) }
        return all.sorted { $0.start < $1.start }
    }
}

extension Sitting {
    /// Older data has no plan, but a note or a touch of the phone remembers how many sessions there were.
    fileprivate var impliedGoal: Goal? {
        let moments = notes.map(\.moment) + phone
        guard let count = moments.compactMap(\.sessions).max(), moments.contains(where: { $0.session == 1 }) || sessions.count >= count,
              let length = sessions.filter(\.completed).map(\.seconds).max() else { return nil }
        return Goal(start: start, seconds: Double(count) * length, sessions: count)
    }
}
