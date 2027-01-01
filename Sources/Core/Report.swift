import Foundation

/// How far back the days to export go. Only days with something in them are ever offered.
enum ExportRange: CaseIterable {
    case week, twoWeeks, month, everything

    func days(from all: [Date], now: Date, calendar: Calendar = .current) -> Set<Date> {
        let today = calendar.startOfDay(for: now)
        let first: Date?
        switch self {
        case .week: first = calendar.date(byAdding: .day, value: -6, to: today)
        case .twoWeeks: first = calendar.date(byAdding: .day, value: -13, to: today)
        case .month: first = calendar.date(byAdding: .month, value: -1, to: today)
        case .everything: first = nil
        }
        return Set(all.filter { first == nil || $0 >= first! })
    }
}

/// Studying and notes as plain text, which every app can open.
struct Report {
    var locale = Locale.current
    var timeZone = TimeZone.current
    /// Leaves out the phone, the breaks and sessions without a note.
    var onlyNotes = false

    func text(_ sittings: [Sitting]) -> String {
        sittings.filter { !onlyNotes || !$0.notes.isEmpty }.map(text).joined(separator: "\n\n\n") + "\n"
    }

    func text(_ sitting: Sitting) -> String {
        var lines = ["\(day(sitting.start)), \(time(sitting.start)) – \(time(sitting.end))"]
        if !sitting.sessions.isEmpty {
            let plan = sitting.goal.map { " of \(Self.duration($0.seconds)) planned" } ?? ""
            let extra = sitting.extra >= 60 ? " \(Self.duration(sitting.extra)) of it after the journey." : ""
            lines.append("Studied \(Self.duration(sitting.studied))\(plan).\(extra)" + (onlyNotes ? "" : " Phone: \(sitting.phone.count)."))
        }
        for chapter in sitting.chapters {
            let events = chapter.events.filter { event in
                if case .note = event.kind { return true }
                return !onlyNotes
            }
            if onlyNotes && events.isEmpty { continue }
            lines += ["", title(chapter)]
            for event in events {
                switch event.kind {
                case .rest(let rest): lines.append("  \(time(event.at))  Break I chose, \(Self.duration(rest.taken))")
                case .phone: lines.append("  \(time(event.at))  Phone")
                case .note(let note):
                    let text = note.text.components(separatedBy: .newlines)
                    lines.append("  \(time(event.at))  \(text[0])")
                    lines += text.dropFirst().map { "         \($0)" }
                }
            }
        }
        return lines.joined(separator: "\n")
    }

    private func title(_ chapter: Chapter) -> String {
        let hours = "\(time(chapter.start)) – \(time(chapter.end))"
        switch chapter.kind {
        case .session: return "\(chapter.name!), \(hours), studied \(Self.duration(chapter.studied))"
        case .extra: return "Extra time, \(hours), studied \(Self.duration(chapter.studied))"
        case .rest(let rest):
            return "Break, \(hours), \(Self.duration(rest.taken))" + (rest.late > History.tolerance ? ", \(Self.duration(rest.late)) late" : "")
        case .resting: return "Break"
        case .outside: return "Not studying"
        }
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded(.down))
        if minutes < 60 { return "\(minutes)m" }
        return minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h \(minutes % 60)m"
    }

    private func day(_ date: Date) -> String { style(date, "EEEE d MMMM yyyy") }
    private func time(_ date: Date) -> String { style(date, "HH:mm") }
    private func style(_ date: Date, _ format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateFormat = format
        return formatter.string(from: date)
    }
}

extension Chapter {
    /// "Session 2 of 3". Nil for anything that is not a session.
    var name: String? {
        guard case .session(let number, let of) = kind else { return nil }
        return "Session \(number)" + (of.map { " of \($0)" } ?? "")
    }
}
