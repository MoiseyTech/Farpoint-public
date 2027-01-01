import AppKit
import SwiftUI

/// The picture that moves forward during a session. The cube from version 0.1 is kept:
/// `defaults write local.farpoint.app scene cube` brings it back.
enum Scene: String { case journey, cube }

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var clock = StudyClock()
    @Published private(set) var data: SavedData
    /// Moves every second, but windows are only redrawn for it while the time is showing.
    private(set) var now: Date
    /// The last save did not work, for example because the disk is full.
    @Published private(set) var saveFailed = false
    var timeIsShowing = false
    @Published var studyMinutes: Int { didSet { defaults.set(studyMinutes, forKey: "studyMinutes") } }
    @Published var breakMinutes: Int { didSet { defaults.set(breakMinutes, forKey: "breakMinutes") } }
    /// Study sessions from the start to the goal.
    @Published var segmentsPerClimb: Int {
        didSet {
            defaults.set(segmentsPerClimb, forKey: "segmentsPerClimb")
            // Show the new camps right away, unless the climb has already begun.
            if clock.phase != .studying, journey.steps == 0 { data.journey = journey.forNextSession(segments: segmentsPerClimb) }
        }
    }
    /// The small window in front of all others. It comes back when the app opens again.
    @Published var miniIsOpen: Bool { didSet { defaults.set(miniIsOpen, forKey: "miniIsOpen") } }
    /// The large view stays in front of other windows too.
    @Published var keepsInFront: Bool { didSet { defaults.set(keepsInFront, forKey: "keepsInFront") } }
    /// Where the small window was last, and how large.
    var miniFrame: NSRect? {
        get { defaults.string(forKey: "miniFrame").map(NSRectFromString).flatMap { $0.width >= 100 ? $0 : nil } }
        set { defaults.set(newValue.map(NSStringFromRect), forKey: "miniFrame") }
    }
    @Published var alwaysShowTime: Bool {
        didSet {
            defaults.set(alwaysShowTime, forKey: "alwaysShowTime")
            onChange?()
        }
    }

    static let studyRange = 1...240
    static let breakRange = 1...120
    static let segmentsRange = 1...8

    let scene: Scene

    let cube = CubeAnimator()
    let pictures: PlacePictures
    /// Called when the menu bar item needs redrawing.
    var onChange: (() -> Void)?
    /// Called when a study segment or a break has just ended.
    var onSegmentEnd: (() -> Void)?
    /// Called when the last session of a journey has just been completed.
    var onArrival: (() -> Void)?

    private let store: Store
    private let defaults: UserDefaults
    private let currentDate: () -> Date
    private var ticker: Timer?
    private var activity: NSObjectProtocol?
    /// Where the picture stood when the session began, and where a full session takes it.
    private var stepsAtStart = 0
    private var stepsAtEnd = 0
    private let placeFolder: URL
    private var cachedPlace: Place?
    private var previewShown = false
    private var sleptAt: Date?
    private var lastCheckpoint = Date.distantPast

    let login: LoginItem

    init(store: Store, places: URL, defaults: UserDefaults = .standard,
         login: LoginItem? = nil, currentDate: @escaping () -> Date = Date.init) {
        self.login = login ?? LoginItem()
        placeFolder = places
        pictures = PlacePictures(folder: places)
        self.store = store
        self.defaults = defaults
        self.currentDate = currentDate
        defaults.register(defaults: ["studyMinutes": 90, "breakMinutes": 15, "segmentsPerClimb": 3, "keepsInFront": false])
        studyMinutes = defaults.integer(forKey: "studyMinutes").clamped(to: Self.studyRange)
        breakMinutes = defaults.integer(forKey: "breakMinutes").clamped(to: Self.breakRange)
        segmentsPerClimb = defaults.integer(forKey: "segmentsPerClimb").clamped(to: Self.segmentsRange)
        scene = defaults.string(forKey: "scene").flatMap(Scene.init) ?? .journey
        alwaysShowTime = defaults.bool(forKey: "alwaysShowTime")
        miniIsOpen = defaults.bool(forKey: "miniIsOpen")
        keepsInFront = defaults.bool(forKey: "keepsInFront")
        data = store.load()
        now = currentDate()
        if scene == .journey {
            previewShown = data.journey?.steps == 0
            var saved = data.journey ?? Journey(segments: segmentsPerClimb)
            saved.preparePlaces()
            if saved.steps == 0 { saved = saved.forNextSession(segments: segmentsPerClimb) }
            data.journey = saved
        }
        cube.show(data.puzzle.cube)
    }

    // MARK: What the window shows

    /// Everything recorded, together with the session that is running now.
    var sittings: [Sitting] {
        var history = history
        if let running = clock.currentSession(now: now) { history.sessions.append(numbered(running)) }
        var all = history.sittings(goals: data.goals ?? [])
        if clock.phase != .idle, let i = all.lastIndex(where: { !$0.sessions.isEmpty }) { all[i].isRunning = true }
        return all
    }

    /// The last stretch of studying, when it was today and ended before the plan did.
    var stoppedShort: Sitting? {
        guard clock.phase == .idle, let last = sittings.last(where: { !$0.sessions.isEmpty }),
              last.result == .short, Calendar.current.isDate(last.start, inSameDayAs: now) else { return nil }
        return last
    }

    /// "1h 31m of 2h planned"
    var stoppedShortText: String? { stoppedShort.map { "\(Report.duration($0.studied)) of \(Report.duration($0.goal?.seconds ?? 0)) planned" } }

    var finishLabel: String { isLastSession ? "Plan finished" : "Session finished" }

    /// What is asked about when a session is ended before its time.
    var doneSummary: String {
        guard let sitting = sittings.last(where: \.isRunning), let goal = sitting.goal else { return "Only the time you studied is kept" }
        return "\(Report.duration(sitting.studied)) of \(Report.duration(goal.seconds)) planned"
    }

    var history: History { History(sessions: data.sessions, breaks: data.breaks ?? [], notes: data.notes ?? [], phone: data.phone ?? []) }
    var journey: Journey { data.journey ?? Journey(segments: segmentsPerClimb) }

    var place: Place? {
        if let cachedPlace, cachedPlace.id == journey.placeID { return cachedPlace }
        do {
            let place = try Place.load(id: journey.placeID, from: placeFolder)
            cachedPlace = place
            return place
        } catch {
            NSLog("Farpoint could not load a place: \(error)")
            return nil
        }
    }

    /// The places reached so far, newest first, each one once.
    var placesReached: [String] { journey.placesReached }

    /// Only an explicit menu click while idle may change the preview.
    func previewPlace() {
        guard scene == .journey, clock.phase == .idle else { return }
        if journey.isFinished {
            data.journey = journey.forNextSession(segments: segmentsPerClimb)
        } else if previewShown && journey.steps == 0 {
            data.journey?.previewNextPlace()
        }
        previewShown = true
    }

    /// Pressing Start now would set out on a new journey, not go on with one.
    var startsNewJourney: Bool {
        scene == .journey && clock.phase != .studying && clock.leftOver == nil && (journey.steps == 0 || journey.isFinished)
    }

    /// The hours ahead, as if studying starts now, or at the end of a break that is still running.
    var plan: Plan {
        let now = currentDate(), journey = journey
        let sessions = startsNewJourney ? 1...segmentsPerClimb : min(journey.campsReached + 1, journey.segments)...journey.segments
        return Plan(start: now + (clock.phase == .onBreak ? clock.remaining(now: now) : 0), sessions: sessions,
                    first: clock.leftOver, study: TimeInterval(studyMinutes * 60), rest: TimeInterval(breakMinutes * 60))
    }

    /// There is a session that can be called done before its time.
    var canFinishEarly: Bool {
        guard scene == .journey, !journey.isFinished else { return false }
        return clock.phase == .studying
            ? clock.studied(now: currentDate()) >= StudyClock.shortestSession
            : isOnChosenBreak && clock.studied(now: currentDate()) >= StudyClock.shortestSession
    }

    /// The session being studied, or interrupted, is the last one of the journey.
    var isLastSession: Bool { journey.nextCamp == journey.totalSteps }

    var moment: Moment {
        let now = currentDate()
        var moment = Moment(at: now, state: .idle)
        guard clock.phase != .idle else { return moment }
        let between = clock.phase != .studying && clock.leftOver == nil
        moment.session = min(journey.segments, max(1, journey.campsReached + (between ? 0 : 1)))
        moment.sessions = journey.segments
        if clock.phase != .studying { moment.byChoice = !between }
        switch clock.phase {
        case .studying: (moment.state, moment.minutes) = (.studying, Int(clock.studied(now: now) / 60))
        case .onBreak: (moment.state, moment.minutes) = (.onBreak, Int(clock.rested(now: now) / 60))
        default: (moment.state, moment.minutes) = (.late, Int(clock.late(now: now) / 60))
        }
        return moment
    }

    var phoneToday: Int { history.phone(on: now).count }

    var isRunning: Bool { clock.phase == .studying || clock.phase == .onBreak }

    var minutesLeft: String {
        "\(Int((clock.remaining(now: now) / 60).rounded(.up))) min left"
    }

    /// Nothing ticks while idle, so the numbers are brought up to date when the window opens.
    func refresh() {
        objectWillChange.send()
        now = currentDate()
    }

    /// The stop where the traveller is resting now, counted from 1. Nil when not on a break at a stop.
    var restingAt: Int? {
        let atStop = clock.leftOver == nil && journey.steps > 0 && journey.steps % Journey.stepsPerSegment == 0 && !journey.isFinished
        return scene == .journey && atStop && (clock.phase == .onBreak || clock.phase == .breakOver) ? journey.campsReached : nil
    }

    /// A break taken by choice, somewhere along the way.
    var isOnChosenBreak: Bool { clock.leftOver != nil && (clock.phase == .onBreak || clock.phase == .breakOver) }

    /// Resting anywhere: the picture shows a camp there.
    var isResting: Bool { restingAt != nil || isOnChosenBreak && !journey.isFinished }

    var breakLength: Int { Int((clock.length / 60).rounded()) }

    /// "until 17:25"
    var breakEnds: String { now.addingTimeInterval(clock.remaining(now: now)).formatted(date: .omitted, time: .shortened) }

    var minutesLate: Int { Int(clock.late(now: now) / 60) }

    var clockText: String {
        let seconds = Int(clock.remaining(now: now).rounded(.up))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    var startLabel: String {
        switch clock.phase {
        case .onBreak: return clock.leftOver == nil ? "Skip break" : "Continue"
        case .breakOver: return "Continue"
        default: return "Start"
        }
    }

    // MARK: Actions

    func startStudy() {
        guard clock.phase != .studying else { return }
        now = currentDate()
        rememberGoal()
        record(clock.currentRest(now: now, returning: true))
        switch scene {
        case .journey:
            let next = journey.forNextSession(segments: segmentsPerClimb)
            data.journey = next
            (stepsAtStart, stepsAtEnd) = (next.steps, next.nextCamp)
        case .cube:
            if data.puzzle.isSolved {
                var generator = SystemRandomNumberGenerator()
                data.puzzle = .scrambled(using: &generator)
                cube.play(data.puzzle.scramble, secondsPerMove: 0.07)
            }
            (stepsAtStart, stepsAtEnd) = (data.puzzle.done, CubePuzzle.length)
        }
        clock.startStudy(now: now, length: TimeInterval(studyMinutes * 60))
        begin()
        save()
    }

    /// Studying that starts from rest begins with a plan. Going on soon after a stop belongs to the plan that was there.
    private func rememberGoal() {
        guard scene == .journey else { return }
        let isNew = startsNewJourney
        guard clock.phase == .idle || isNew else { return }
        if !isNew, let last = data.goals?.last,
           now.timeIntervalSince(data.sessions.last.map { $0.start + $0.seconds } ?? last.start) <= StudyClock.longDelay {
            data.goals?[data.goals!.count - 1].reached = nil
            return
        }
        // A plan nobody studied for, not even for a minute, is not kept.
        let last = data.sessions.last?.start ?? .distantPast
        data.goals = (data.goals ?? []).filter { $0.start <= last }
            + [Goal(start: now, seconds: plan.study, sessions: plan.blocks.filter { $0.session != nil }.count)]
    }

    /// Changes only what the statistics say about it. The journey stays as it is.
    func mark(_ sitting: Sitting, reached: Bool) {
        guard var goal = sitting.goal else { return }
        goal.reached = reached
        var goals = data.goals ?? []
        if let i = goals.firstIndex(where: { $0.start == goal.start }) { goals[i] = goal } else { goals.append(goal) }
        data.goals = goals.sorted { $0.start < $1.start }
        save()
    }

    private func answerGoal(_ reached: Bool) {
        if let count = data.goals?.count, count > 0 { data.goals?[count - 1].reached = reached }
    }

    /// A break in the middle of a session. The rest of the session waits.
    func takeBreak() {
        guard clock.phase == .studying else { return }
        now = currentDate()
        record(clock.takeBreak(now: now, length: TimeInterval(breakMinutes * 60)))
        save()
        onChange?()
    }

    /// "Done" while studying, or "Finish" during a break.
    func stop() {
        now = currentDate()
        record(clock.currentRest(now: now, returning: false))
        record(clock.stop(now: now))
        if scene == .journey, !journey.isFinished { answerGoal(false) }
        end()
    }

    /// The work of this session is done before its time. The session counts, and only the time studied is recorded.
    /// After the last one the journey is over and nothing runs any more.
    func finishEarly() {
        guard canFinishEarly else { return }
        now = currentDate()
        let last = isLastSession, wasStudying = clock.phase == .studying
        if last { answerGoal(true) }
        advancePicture(fraction: 1)
        record(clock.currentRest(now: now, returning: false))
        record(clock.finishEarly(now: now, breakLength: last ? nil : TimeInterval(breakMinutes * 60)))
        if wasStudying && !last {
            save()
            onChange?()
        } else {
            _ = clock.stop(now: now)
            end()
        }
        if last {
            play("Hero")
            onArrival?()
        }
    }

    // MARK: Notes

    func add(_ text: String, at moment: Moment) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        data.notes = (data.notes ?? []) + [Note(moment: moment, text: text)]
        save()
    }

    func delete(_ note: Note) {
        data.notes?.removeAll { $0.id == note.id }
        save()
    }

    func touchPhone() {
        guard clock.phase == .studying else { return }
        now = currentDate()
        data.phone = (data.phone ?? []) + [moment]
        save()
    }

    /// Takes back the last touch, if it was from today.
    func undoPhone() {
        guard phoneToday > 0 else { return }
        data.phone?.removeLast()
        save()
    }

    func willSleep() { sleptAt = currentDate() }

    func didWake() {
        guard let sleptAt else { return }
        self.sleptAt = nil
        now = currentDate()
        let session = clock.wake(now: now, sleptAt: sleptAt)
        record(session)
        if isRunning { tick() } else {
            end()
            if clock.phase == .breakOver { waitForReturn() }
        }
    }

    func willQuit() {
        now = currentDate()
        record(clock.currentRest(now: now, returning: false))
        record(clock.stop(now: now))
        save()
    }

    // MARK: Internals

    private func begin() {
        ticker?.invalidate()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        // A little freedom lets the Mac wake up for several things at once.
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
        if activity == nil {
            // Studying from paper leaves the Mac untouched, so keep it from falling asleep.
            // The screen may still turn off.
            activity = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiated, .idleSystemSleepDisabled], reason: "Study timer is running")
        }
        lastCheckpoint = now
        onChange?()
    }

    private func end() {
        ticker?.invalidate()
        ticker = nil
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        save()
        onChange?()
    }

    /// After a break only the delay changes, so once in a while is enough. Hours later the day is over.
    private func waitForReturn() {
        let timer = Timer(timeInterval: 20, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 5
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
        checkReturn()
    }

    private func checkReturn() {
        let before = minutesLate
        now = currentDate()
        if clock.late(now: now) > StudyClock.longDelay { return stop() }
        guard minutesLate != before else { return }
        objectWillChange.send()
        onChange?()
    }

    func tick() {
        // Between the sleep and wake notifications the gap is not known yet.
        guard sleptAt == nil else { return }
        if clock.phase == .breakOver { return checkReturn() }
        let minutes = minutesLeft
        now = currentDate()
        let fraction = clock.fraction(now: now)
        // Work on a copy: touching the published clock redraws the windows.
        var next = clock
        let event = next.tick(now: now, breakLength: TimeInterval(breakMinutes * 60))
        if event == .breakExpired { record(clock.currentRest(now: now, returning: false)) }
        if event != nil { clock = next }
        switch event {
        case .studyEnded(let session):
            advancePicture(fraction: 1)
            record(session)
            save()
            if scene == .journey, journey.isFinished {
                answerGoal(true)
                save()
                ring("Hero")
                onArrival?()
            } else {
                ring("Glass")
            }
        case .breakEnded:
            end()
            waitForReturn()
            ring("Blow")
        case .breakExpired:
            end()
        case nil:
            if clock.phase == .studying {
                advancePicture(fraction: fraction)
                if now.timeIntervalSince(lastCheckpoint) >= 60 {
                    lastCheckpoint = now
                    save()
                }
            }
        }
        if isRunning && (timeIsShowing || alwaysShowTime) { objectWillChange.send() }
        if event != nil || minutesLeft != minutes { onChange?() }
    }

    /// The steps that were left when the session began are spread evenly over it,
    /// so a full session always ends at a camp (or with a solved cube).
    private func advancePicture(fraction: Double) {
        let step = stepsAtStart + Int(fraction * Double(stepsAtEnd - stepsAtStart))
        switch scene {
        case .journey:
            if step > journey.steps { data.journey?.advance(to: step) }
        case .cube:
            let moves = data.puzzle.advance(to: step)
            if !moves.isEmpty { cube.play(moves, secondsPerMove: 0.6) }
        }
    }

    private func record(_ session: StudySession?) {
        if let session { data.sessions.append(numbered(session)) }
    }

    /// The picture may already stand at the end of the session, so this goes by where it began.
    private func numbered(_ session: StudySession) -> StudySession {
        guard scene == .journey else { return session }
        var session = session
        (session.number, session.of) = (min(journey.segments, stepsAtStart / Journey.stepsPerSegment + 1), journey.segments)
        return session
    }

    private func record(_ rest: Rest?) {
        if let rest { data.breaks = (data.breaks ?? []) + [rest] }
    }

    private func save() {
        data.unfinished = clock.currentSession(now: now).map(numbered)
        var failed = false
        do { try store.save(data, today: now) } catch {
            NSLog("Farpoint could not save: \(error)")
            failed = true
        }
        if failed != saveFailed { saveFailed = failed }
    }

    private func ring(_ name: String) {
        play(name)
        onSegmentEnd?()
    }

    private func play(_ name: String) {
        if let sound = NSSound(named: name) {
            sound.volume = 0.5
            sound.play()
        }
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self { min(max(self, range.lowerBound), range.upperBound) }
}
