import Foundation

struct History {
    /// A day with at least this much study counts towards the streak.
    static let dayMinimum: TimeInterval = 25 * 60
    /// Missed days in one calendar week that do not break the streak.
    static let missedDaysPerWeek = 1

    /// Coming back within this time after a break still counts as on time.
    static let tolerance: TimeInterval = 60

    var sessions: [StudySession]
    var breaks: [Rest] = []
    var notes: [Note] = []
    /// Every time the phone was picked up while studying.
    var phone: [Moment] = []
    var calendar = Calendar.current

    var cubesSolved: Int { sessions.filter(\.completed).count }

    func today(now: Date) -> TimeInterval {
        total(on: now)
    }

    func thisWeek(now: Date) -> TimeInterval {
        total { calendar.isDate($0, equalTo: now, toGranularity: .weekOfYear) }
    }

    /// Study days in a row, counting back from today. Forgiven days do not add to the number,
    /// and today cannot break the streak because it is not over yet.
    func streak(now: Date) -> Int {
        var totals: [Date: TimeInterval] = [:]
        for session in sessions {
            totals[calendar.startOfDay(for: session.start), default: 0] += session.seconds
        }
        guard let first = totals.keys.min() else { return 0 }

        let today = calendar.startOfDay(for: now)
        var streak = 0
        var missed: [DateComponents: Int] = [:]
        var day = today
        while day >= first {
            if totals[day, default: 0] >= Self.dayMinimum {
                streak += 1
            } else if day != today {
                let week = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: day)
                missed[week, default: 0] += 1
                if missed[week]! > Self.missedDaysPerWeek { break }
            }
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    // MARK: Days and breaks

    struct Span: Equatable {
        enum Kind { case study, extra, planned, chosen, late }
        var start: Date, end: Date
        var kind: Kind
        /// The session was finished this long before its end.
        var early: TimeInterval?
    }

    struct BreakSummary: Equatable {
        var planned = 0, chosen = 0
        /// Breaks that study followed, and how many of them ended on time.
        var returned = 0, onTime = 0
        var late: TimeInterval = 0
    }

    /// The starts of the last days, today last.
    func lastDays(_ count: Int, now: Date) -> [Date] {
        let today = calendar.startOfDay(for: now)
        return (0..<count).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
    }

    func total(on day: Date) -> TimeInterval { let hours = hours(of: day); return total { hours.contains($0) } }

    /// Comparing with two dates is much faster than asking the calendar about each one.
    private func hours(of day: Date) -> Range<Date> {
        let start = calendar.startOfDay(for: day)
        return start..<(calendar.date(byAdding: .day, value: 1, to: start) ?? start + 24 * 3600)
    }

    /// Everything that began on a day, in order.
    func spans(on day: Date) -> [Span] {
        let hours = hours(of: day)
        let study = sessions.map { Span(start: $0.start, end: $0.start + $0.seconds, kind: $0.extra == true ? .extra : .study, early: $0.early) }
        let rest = breaks.flatMap { rest -> [Span] in
            let due = rest.start + rest.planned, end = rest.start + rest.taken
            let break_ = Span(start: rest.start, end: min(due, end), kind: rest.byChoice ? .chosen : .planned)
            return rest.late > Self.tolerance ? [break_, Span(start: due, end: end, kind: .late)] : [break_]
        }
        return (study + rest).filter { hours.contains($0.start) }.sorted { $0.start < $1.start }
    }

    /// What was studied on a day after its journey was over. It is a part of the total.
    func extra(on day: Date) -> TimeInterval {
        let hours = hours(of: day)
        return sessions.filter { $0.extra == true && hours.contains($0.start) }.reduce(0) { $0 + $1.seconds }
    }

    /// How long studying waited after the breaks of a day.
    func late(on day: Date) -> TimeInterval {
        let hours = hours(of: day)
        return breaks.filter { hours.contains($0.start) && $0.late > Self.tolerance }.reduce(0) { $0 + $1.late }
    }

    func phone(on day: Date) -> [Moment] { let hours = hours(of: day); return phone.filter { hours.contains($0.at) } }
    func notes(on day: Date) -> [Note] { let hours = hours(of: day); return notes.filter { hours.contains($0.moment.at) } }

    func breakSummary(days: Int, now: Date) -> BreakSummary {
        guard let first = lastDays(days, now: now).first else { return BreakSummary() }
        var summary = BreakSummary()
        for rest in breaks where rest.start >= first {
            if rest.byChoice { summary.chosen += 1 } else { summary.planned += 1 }
            guard rest.returned else { continue }
            summary.returned += 1
            if rest.late <= Self.tolerance { summary.onTime += 1 } else { summary.late += rest.late }
        }
        return summary
    }

    private func total(where matches: (Date) -> Bool) -> TimeInterval {
        sessions.filter { matches($0.start) }.reduce(0) { $0 + $1.seconds }
    }
}
