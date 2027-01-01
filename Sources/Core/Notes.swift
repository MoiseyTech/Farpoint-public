import Foundation

/// When something happened, and where in the study day that was.
struct Moment: Codable, Equatable {
    enum State: String, Codable { case idle, studying, onBreak, late }

    var at: Date
    var state: State
    /// The session being studied, or the one the break belongs to, counted from 1.
    var session: Int?
    var sessions: Int?
    /// Minutes into the session or the break, or minutes late.
    var minutes: Int?
    /// The break was taken in the middle of the session.
    var byChoice: Bool?
    /// While studying on after the journey.
    var extra: Bool?

    /// "Session 2 of 3, 34 min in". Empty when nothing was running.
    var summary: String {
        let number = session ?? 1, minutes = minutes ?? 0
        let part = byChoice == true ? "Break in session \(number)" : "Break after session \(number)"
        switch state {
        // After the last session, a note is still about the journey.
        case .idle: return session == nil ? "" : "After session \(number) of \(max(number, sessions ?? number))"
        case .studying where extra == true: return "Extra time, \(minutes) min in"
        case .studying: return "Session \(number) of \(max(number, sessions ?? number)), \(minutes) min in"
        case .onBreak: return "\(part), \(minutes) min in"
        case .late: return "\(part), \(minutes) min late"
        }
    }
}

/// A few words to oneself.
struct Note: Codable, Equatable, Identifiable {
    var id = UUID()
    var moment: Moment
    var text: String
}
