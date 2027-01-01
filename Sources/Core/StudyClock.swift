import Foundation

struct StudySession: Codable, Equatable {
    var start: Date
    var seconds: TimeInterval
    /// True when the segment ran to its end, false when it was finished early.
    var completed: Bool
    /// The work was done this long before the end. Optional because files from before version 0.9 do not have it.
    var early: TimeInterval?
    /// Which session of the journey it was, and of how many. Optional because files from before version 0.12 do not have it.
    var number: Int?
    var of: Int?
    /// Studied after the journey was already over. Optional because files from before version 0.19 do not have it.
    var extra: Bool?

    var end: Date { start + seconds }
}

/// A break that is over, either because studying went on or because the day ended.
struct Rest: Codable, Equatable {
    var start: Date
    /// How long it was meant to be, and how long it really was.
    var planned: TimeInterval
    var taken: TimeInterval
    /// Taken by choice in the middle of a session, not at its end.
    var byChoice: Bool
    /// False when no study followed, so being late has no meaning.
    var returned: Bool

    var late: TimeInterval { returned ? max(0, taken - planned) : 0 }
}

/// The study / break cycle. It never reads the system clock: every call is given `now`.
struct StudyClock {
    enum Phase: Equatable { case idle, studying, onBreak, breakOver }
    enum Event: Equatable { case studyEnded(StudySession), breakEnded, breakExpired }

    /// Shorter sessions are accidental starts and are not recorded.
    static let shortestSession: TimeInterval = 60
    /// After a gap this long the person has left, so the session is closed.
    static let longGap: TimeInterval = 30 * 60
    /// This long after the end of a break, nobody is just late any more.
    static let longDelay: TimeInterval = 2 * 60 * 60
    /// Extra time has no end of its own. This long without a word, nobody is there any more.
    static let longestExtra: TimeInterval = 3 * 60 * 60

    private(set) var phase: Phase = .idle
    private(set) var length: TimeInterval = 0
    private(set) var endsAt = Date.distantPast
    private var sessionStart = Date.distantPast
    private var breakStart = Date.distantPast
    /// Study time that was left when a break was taken by choice. Studying goes on from there.
    private(set) var leftOver: TimeInterval?
    /// Study time in this session before such a break.
    private var beforeBreak: TimeInterval = 0
    /// Studying on after the journey is over. It counts up, and only a press ends it.
    private(set) var isExtra = false

    mutating func startStudy(now: Date, length: TimeInterval) {
        phase = .studying
        isExtra = false
        self.length = leftOver ?? length
        if leftOver == nil { beforeBreak = 0 }
        leftOver = nil
        endsAt = now + self.length
        sessionStart = now
    }

    mutating func startExtra(now: Date) {
        leftOver = nil
        startStudy(now: now, length: Self.longestExtra)
        isExtra = true
    }

    /// A break in the middle of a session. Returns the study so far, to record.
    mutating func takeBreak(now: Date, length: TimeInterval) -> StudySession? {
        guard phase == .studying, !isExtra else { return nil }
        let session = currentSession(now: now)
        beforeBreak = studied(now: now)
        leftOver = max(1, remaining(now: now))
        beginBreak(now: now, length: length)
        return session
    }

    private mutating func beginBreak(now: Date, length: TimeInterval) {
        phase = .onBreak
        self.length = length
        endsAt = now + length
        breakStart = now
    }

    /// The break that ends now. Call it before studying starts again or the day is finished.
    func currentRest(now: Date, returning: Bool) -> Rest? {
        guard phase == .onBreak || phase == .breakOver else { return nil }
        let taken = now.timeIntervalSince(breakStart), returned = returning && taken - length <= Self.longDelay
        // A break needs study before it, or it was only an accidental start.
        guard taken >= Self.shortestSession, leftOver == nil || beforeBreak >= Self.shortestSession else { return nil }
        return Rest(start: breakStart, planned: length, taken: returned ? taken : min(taken, length), byChoice: leftOver != nil, returned: returned)
    }

    /// Time since the break should have ended.
    func late(now: Date) -> TimeInterval { phase == .breakOver ? max(0, now.timeIntervalSince(endsAt)) : 0 }

    /// Study time in the whole session, also before a break in the middle of it.
    func studied(now: Date) -> TimeInterval { phase == .studying ? beforeBreak + length - remaining(now: now) : beforeBreak }

    /// Time since the break began.
    func rested(now: Date) -> TimeInterval { phase == .onBreak || phase == .breakOver ? max(0, now.timeIntervalSince(breakStart)) : 0 }

    func remaining(now: Date) -> TimeInterval {
        phase == .studying || phase == .onBreak ? max(0, endsAt.timeIntervalSince(now)) : 0
    }

    func fraction(now: Date) -> Double {
        guard phase == .studying, !isExtra, length > 0 else { return 0 }
        return min(1, max(0, 1 - remaining(now: now) / length))
    }

    /// The running study session so far, if it is long enough to count.
    func currentSession(now: Date) -> StudySession? {
        guard phase == .studying else { return nil }
        let seconds = length - remaining(now: now)
        guard seconds >= Self.shortestSession else { return nil }
        return StudySession(start: sessionStart, seconds: seconds, completed: false, extra: isExtra ? true : nil)
    }

    /// The work is done before the time is. Records only the time that was studied.
    /// A break follows, or nothing when there is no break length.
    mutating func finishEarly(now: Date, breakLength: TimeInterval?) -> StudySession? {
        guard phase == .studying, !isExtra else { return nil }
        var session = currentSession(now: now)
        session?.early = remaining(now: now)
        if let breakLength { beginBreak(now: now, length: breakLength) } else { phase = .idle }
        return session
    }

    /// Ends whatever is running. Returns the study session to record, if there is one.
    mutating func stop(now: Date) -> StudySession? {
        defer {
            phase = .idle
            leftOver = nil
            isExtra = false
        }
        return currentSession(now: now)
    }

    mutating func tick(now: Date, breakLength: TimeInterval) -> Event? {
        switch phase {
        case .studying where now >= endsAt && isExtra:
            return stop(now: now).map { .studyEnded($0) }
        case .studying where now >= endsAt:
            let session = StudySession(start: sessionStart, seconds: length, completed: true)
            beginBreak(now: now, length: breakLength)
            return .studyEnded(session)
        case .onBreak where now >= endsAt:
            let expired = now.timeIntervalSince(endsAt) > Self.longDelay
            if expired { leftOver = nil }
            phase = expired ? .idle : .breakOver
            return expired ? .breakExpired : .breakEnded
        default:
            return nil
        }
    }

    /// Time asleep is not study time. A short sleep moves the end of the session later;
    /// a long one closes the session at the moment the Mac went to sleep.
    /// Breaks need no correction because they run on real time.
    mutating func wake(now: Date, sleptAt: Date) -> StudySession? {
        guard phase == .studying else { return nil }
        let gap = now.timeIntervalSince(sleptAt)
        guard gap > 0 else { return nil }
        if gap > Self.longGap { return stop(now: sleptAt) }
        endsAt += gap
        return nil
    }
}
