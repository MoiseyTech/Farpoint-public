import SwiftUI

/// What the window itself remembers. `@State` in the newest SDK needs full Xcode, so this
/// is a plain object, and the app still builds with the command line tools alone.
final class WindowState: ObservableObject {
    @Published var showsTime = false
    @Published var showsSettings = false
    @Published var showsPlaces = false
    @Published var showsPlan = false
    /// On screen now. While the window is closed nothing in it should move.
    @Published var isOpen = false
    /// The button under the mouse on a picture.
    @Published var pointed: String?
    /// Its name, where the window shows it in words.
    @Published var pointedName: String?
    /// The mouse is on the small window.
    @Published var hovers = false
    /// Something to answer before going on. It takes the place of the buttons.
    @Published var question: Question?
    /// A note being written, and the moment it is about. It survives closing the window.
    @Published var draft = ""
    @Published var draftMoment: Moment?
    /// The phone was just counted, so it can be taken back.
    @Published var canUndoPhone = false

    enum Question { case start, done }

    /// Start, Continue or Skip break. Only a new journey asks first.
    @MainActor func pressStart(_ model: AppModel) {
        guard model.startsNewJourney, question != .start else {
            question = nil
            return model.startStudy()
        }
        // After an arrival, show where the next journey goes.
        if model.journey.isFinished { model.previewPlace(afterArrival: true) }
        question = .start
    }

    /// Done or Finish. It only asks when there is a session that could count as done.
    @MainActor func pressDone(_ model: AppModel) {
        if model.canFinishEarly { question = .done } else { model.stop() }
    }

    @MainActor func startNote(_ model: AppModel) {
        if draftMoment == nil { draftMoment = model.moment }
    }

    @MainActor func saveNote(_ model: AppModel) {
        if let draftMoment { model.add(draft, at: draftMoment) }
        cancelNote()
    }

    func cancelNote() {
        draft = ""
        draftMoment = nil
    }

    func close() {
        (showsTime, showsSettings, showsPlaces, hovers) = (false, false, false, false)
        (showsPlan, canUndoPhone, isOpen) = (false, false, false)
        (question, pointed, pointedName) = (nil, nil, nil)
        if draft.isEmpty { draftMoment = nil }
    }
}

struct MainView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var cube: CubeAnimator
    @ObservedObject var window: WindowState
    @FocusState private var writing: Bool

    private let openClimb: () -> Void
    private let openStats: () -> Void
    private let toggleMini: () -> Void

    init(model: AppModel, window: WindowState, openClimb: @escaping () -> Void, openStats: @escaping () -> Void = {}, toggleMini: @escaping () -> Void = {}) {
        self.toggleMini = toggleMini
        self.openClimb = openClimb
        self.openStats = openStats
        self.model = model
        self.window = window
        cube = model.cube
    }

    static let width = 272.0

    var body: some View {
        timer
            .frame(width: Self.width)
            .background { LitSurface(glow: glow).equatable().ignoresSafeArea() }
            .foregroundStyle(.white)
            .tint(glow.accent)
            .environment(\.colorScheme, .dark)
    }

    private var glow: Glow { Glow.of(model.place, model.pictures, light: model.journey.light) }

    private var timer: some View {
        VStack(spacing: 2) {
            picture
                .contentShape(Rectangle())
                .onHover {
                    model.timeIsShowing = $0
                    window.showsTime = $0
                }

            VStack(spacing: 12) {
                VStack(spacing: 3) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .monospacedDigit()
                    if model.scene == .journey {
                        SessionDots(model: model)
                    }
                    if let part {
                        HStack(spacing: 5) {
                            Text(part).font(.system(size: 12)).foregroundStyle(Look.second).multilineTextAlignment(.center)
                            if canShowPlan {
                                Button { window.showsPlan.toggle() } label: {
                                    Image(systemName: window.showsPlan ? "info.circle.fill" : "info.circle").font(.system(size: 12))
                                        .padding(6).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .padding(-6)
                                .foregroundStyle(window.showsPlan ? AnyShapeStyle(.white) : AnyShapeStyle(Look.icon))
                                .help("When the sessions and the breaks will be")
                                .accessibilityLabel("Show the hours")
                            }
                        }
                    }
                }
                if window.showsPlan && canShowPlan { PlanView(model: model, accent: glow.accent) }

                switch window.question {
                case .start where model.startsNewJourney: startQuestion
                case .done where model.canFinishEarly: doneQuestion
                default: buttons
                }
                if model.scene == .journey && window.draftMoment != nil { marks }

                if model.saveFailed {
                    Label("Not saved. Is the disk full?", systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 11)).foregroundStyle(.red)
                }

                // Numbers stay out of sight while studying.
                if model.clock.phase != .studying {
                    footer
                    if window.showsPlaces {
                        if model.placesReached.count > 20 {
                            ScrollView { places }.frame(height: 180)
                        } else {
                            places
                        }
                    }
                    if window.showsSettings { SettingsView(model: model) }
                }
            }
            .padding(.horizontal, Look.edge).padding(.bottom, 12)
        }
    }

    private var canShowPlan: Bool { model.scene == .journey && model.clock.phase != .studying }

    private var buttons: some View {
        HStack(spacing: 8) {
            if model.clock.phase == .studying {
                if !model.clock.isExtra { Button("Break", action: model.takeBreak).buttonStyle(WideButton()) }
                Button("Done") { window.pressDone(model) }.buttonStyle(WideButton())
                if window.draftMoment == nil && model.scene == .journey { icons }
            } else {
                Button(model.startLabel) { window.pressStart(model) }
                    .buttonStyle(WideButton(prominent: true, accent: glow.accent))
                    // While a note is being written, Return saves the note.
                    .keyboardShortcut(window.draftMoment == nil ? .defaultAction : nil)
                if model.canStudyExtra {
                    Button("Keep studying", action: model.startExtra).buttonStyle(WideButton())
                }
                if model.clock.phase != .idle {
                    Button("Finish") { window.pressDone(model) }.buttonStyle(WideButton())
                }
            }
        }
    }

    private var startQuestion: some View {
        let plan = model.plan, sessions = plan.blocks.filter { $0.session != nil }.count
        return VStack(spacing: 8) {
            VStack(spacing: 2) {
                Text("Start a new journey?").font(.system(size: 13, weight: .semibold))
                Text("\(sessions) session\(sessions == 1 ? "" : "s"), \(PlanView.time(plan.start)) to \(PlanView.time(plan.end))")
                    .font(.system(size: 11)).foregroundStyle(Look.second).monospacedDigit()
            }
            HStack(spacing: 8) {
                Button("Not yet") { window.question = nil }.buttonStyle(WideButton())
                Button("Start journey") { window.pressStart(model) }
                    .buttonStyle(WideButton(prominent: true, accent: glow.accent))
                    .keyboardShortcut(window.draftMoment == nil ? .defaultAction : nil)
            }
        }
        .modifier(Card())
    }

    private var doneQuestion: some View {
        VStack(spacing: 8) {
            VStack(spacing: 2) {
                Text("Done already?").font(.system(size: 13, weight: .semibold))
                Text(model.doneSummary).font(.system(size: 11)).foregroundStyle(Look.second).monospacedDigit()
            }
            Button(model.finishLabel) {
                window.question = nil
                model.finishEarly()
            }
            .buttonStyle(WideButton(prominent: true, accent: glow.accent))
            HStack(spacing: 8) {
                Button("Keep going") { window.question = nil }.buttonStyle(WideButton())
                Button("Stop here") {
                    window.question = nil
                    model.stop()
                }
                .buttonStyle(WideButton())
                .help("Saved as stopped before the end. The journey waits here for next time")
            }
        }
        .modifier(Card())
    }

    /// Quick marks on the session: a note, and one press for every time the phone was picked up.
    @ViewBuilder private var marks: some View {
        if let moment = window.draftMoment {
            VStack(alignment: .leading, spacing: 7) {
                Text([PlanView.time(moment.at), moment.summary].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.system(size: 10)).foregroundStyle(Look.second).monospacedDigit()
                TextField("What did you notice?", text: $window.draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .lineLimit(1...4)
                    .modifier(StartsWriting(writing: $writing, isEmpty: window.draft.isEmpty))
                    .onSubmit { window.saveNote(model) }
                HStack(spacing: 8) {
                    Button("I'm tired") {
                        if window.draft.isEmpty { window.draft = "Tired" }
                        window.saveNote(model)
                    }
                    .disabled(!window.draft.isEmpty)
                    Spacer()
                    Button("Cancel", action: window.cancelNote).foregroundStyle(Look.second)
                    Button("Save") { window.saveNote(model) }
                        .fontWeight(.semibold)
                        .disabled(window.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11))
            }
            .modifier(Card())
        }
    }

    /// Note and phone, as icons beside the buttons.
    @ViewBuilder private var icons: some View {
        icon("square.and.pencil", "Write a note") { window.startNote(model) }
        if model.clock.phase == .studying {
            icon(PhoneIcon.name, "Touched my phone", badge: model.phoneToday) {
                model.touchPhone()
                window.canUndoPhone = true
            }
            if window.canUndoPhone && model.phoneToday > 0 {
                icon("arrow.uturn.backward", "Take back the last one") {
                    model.undoPhone()
                    (window.canUndoPhone, window.pointed, window.pointedName) = (false, nil, nil)
                }
            }
        }
    }

    private func icon(_ icon: String, _ name: String, badge: Int = 0, chosen: Bool = false, action: @escaping () -> Void) -> some View {
        LineIcon(window: window, id: icon, icon: icon, name: name, badge: badge, chosen: chosen, action: action)
    }

    @ViewBuilder private var picture: some View {
        switch model.scene {
        case .journey:
            if let place = model.place {
                PlaceView(place: place, pictures: model.pictures, segments: model.journey.segments,
                             progress: model.journey.progress, light: model.journey.light, isResting: model.isResting, melts: true)
                    .equatable()
                    // Gliding in a closed window would only cost work that nobody sees.
                    .animation(window.isOpen ? .easeInOut(duration: 1.2) : nil, value: model.journey.progress)
                    // Only the climb is animated, not the picture's place when the window grows.
                    .geometryGroup()
                    // A new climb starts fresh instead of sliding down from the old summit.
                    .id(place.id)
                    .frame(width: Self.width, height: Self.width * 9 / 16)
                    .overlay(alignment: .topTrailing) {
                        HStack(spacing: 5) {
                            LineIcon(window: window, id: "front", icon: model.miniIsOpen ? "pip.exit" : "pip.enter",
                                     name: model.miniIsOpen ? "Close small window" : "Keep in front", onPicture: true, action: toggleMini)
                            LineIcon(window: window, id: "large", icon: "arrow.up.left.and.arrow.down.right", name: "Large view", onPicture: true, action: openClimb)
                        }
                        .padding(10)
                    }
            }
        case .cube:
            CubeView(cube: cube.cube, turning: cube.turning).frame(width: 150, height: 150)
        }
    }

    /// What stands under the dots. While studying, the name of the icon under the mouse takes its place.
    private var part: String? { model.clock.phase == .studying ? window.pointedName ?? state : state }

    private var state: String? {
        guard model.scene == .journey else { return nil }
        let journey = model.journey
        if model.clock.isExtra { return "Extra time, after the journey" }
        if journey.isFinished { return model.place.map { "\($0.name), \($0.place)" } }
        if let stop = model.restingAt, let place = model.place {
            let here = "\(place.stopTitle(stop, of: journey.segments)) · \(stop)/\(journey.segments), \(place.distance(at: journey.progress))"
            return model.clock.phase == .breakOver ? "Continue from \(here)" : "Your rest point: \(here)"
        }
        if model.isOnChosenBreak, let place = model.place, let left = model.clock.leftOver {
            return "Resting at \(place.distance(at: journey.progress)), \(Int((left / 60).rounded(.up))) min left in session \(journey.campsReached + 1)"
        }
        if model.clock.phase == .studying { return "Session \(journey.campsReached + 1) of \(journey.segments)" }
        return journey.steps == 0
            ? model.place.map { "\($0.name) in \(journey.segments) session\(journey.segments == 1 ? "" : "s"), \(Self.duration(Double(journey.segments * model.studyMinutes * 60)))" }
            : "\(journey.campsReached) of \(journey.segments) sessions done"
    }

    private var title: String {
        if model.isRunning && (window.showsTime || model.alwaysShowTime) { return model.minutesLeft }
        switch model.clock.phase {
        case .idle: return model.stoppedShortText ?? (model.scene == .journey && model.journey.isFinished ? "You made it" : "Ready")
        case .studying: return "Studying"
        case .onBreak: return model.scene == .journey && model.journey.isFinished ? "You made it" : "\(model.breakLength) min break, until \(model.breakEnds)"
        case .breakOver: return model.minutesLate < 1 ? "Break is over" : "Break is over, \(model.minutesLate) min late"
        }
    }

    private var footer: some View {
        let (count, name) = model.scene == .journey
            ? (model.placesReached.count, "place") : (model.history.cubesSolved, "cube")
        return HStack(spacing: 2) {
            // The name of the icon under the mouse, or how many places were reached.
            Button(window.pointedName ?? "\(count) \(name)\(count == 1 ? "" : "s")") { window.showsPlaces.toggle() }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundStyle(Look.second)
                .disabled(window.pointed == nil && (model.scene != .journey || count == 0))
            Spacer()
            if window.draftMoment == nil && model.scene == .journey { icons }
            icon("chart.bar", "Statistics, today \(Self.duration(model.history.today(now: model.now)))") { openStats() }
            icon("gearshape", "Settings", chosen: window.showsSettings) { window.showsSettings.toggle() }
        }
        .padding(.trailing, -6).padding(.vertical, -4)
    }

    /// The collection: a small picture of every place reached.
    private var places: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
            ForEach(model.placesReached, id: \.self) { id in
                if let image = model.pictures.thumbnail(id) {
                    Image(nsImage: image).resizable().aspectRatio(16 / 9, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                        .accessibilityLabel(id.capitalized)
                }
            }
        }
    }

    static func duration(_ seconds: TimeInterval) -> String {
        Report.duration(seconds)
    }
}

/// One dot for each session of the journey. Before the start, a click on a dot sets how many there are.
/// After that they fill up, and only a full row reaches the goal.
struct SessionDots: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let journey = model.journey
        let choosing = model.clock.phase != .studying && journey.steps == 0
        let chosen = choosing ? model.segmentsPerClimb : journey.segments
        HStack(spacing: 0) {
            ForEach(1...(choosing ? AppModel.segmentsRange.upperBound : chosen), id: \.self) { n in
                let filled = choosing ? 0 : min(1, max(0, Double(journey.steps) / Double(Journey.stepsPerSegment) - Double(n - 1)))
                ZStack {
                    Circle().fill(.white.opacity(n <= chosen ? 0.12 : 0.34)).frame(width: n <= chosen ? 13 : 5, height: n <= chosen ? 13 : 5)
                    if n <= chosen { Circle().strokeBorder(Gold.color, lineWidth: 1.5) }
                    Circle().trim(from: 0, to: filled).rotation(.degrees(-90)).fill(Gold.color)
                    if filled >= 1 { Image(systemName: "checkmark").font(.system(size: 7, weight: .bold)).foregroundStyle(.black) }
                }
                .frame(width: 13, height: 13)
                .padding(5)
                .contentShape(Rectangle())
                .onTapGesture { if choosing { model.segmentsPerClimb = n } }
                .accessibilityElement()
                .accessibilityLabel("\(n) session\(n == 1 ? "" : "s")")
                .accessibilityAddTraits(choosing ? .isButton : [])
                .accessibilityAction { if choosing { model.segmentsPerClimb = n } }
            }
        }
    }
}

struct SettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            number("Study", value: $model.studyMinutes, range: AppModel.studyRange, unit: "min", step: 5)
            number("Break", value: $model.breakMinutes, range: AppModel.breakRange, unit: "min", step: 5)
            Toggle("Always show the time", isOn: $model.alwaysShowTime)
                .toggleStyle(SmallSwitch())
            Toggle("Ask to keep studying", isOn: $model.offersExtra)
                .toggleStyle(SmallSwitch())
                .help("At the end of a journey, offer extra time")
            LoginToggle(login: model.login)
            HStack {
                Text("Start from anywhere: ⌃⌥T").foregroundStyle(Look.second)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.buttonStyle(.plain).foregroundStyle(Look.second)
            }
            .font(.system(size: 11))
            .padding(.top, 2)
        }
        .font(.system(size: 13))
        .modifier(Card())
    }

    private func number(
        _ label: String, value: Binding<Int>, range: ClosedRange<Int>, unit: String = "", step: Int
    ) -> some View {
        let limited = Binding(get: { value.wrappedValue }, set: { value.wrappedValue = $0.clamped(to: range) })
        return HStack {
            Text(label)
            Spacer()
            HStack(spacing: 0) {
                change("minus", "Less \(label.lowercased())") { limited.wrappedValue = value.wrappedValue - step }
                    .disabled(value.wrappedValue <= range.lowerBound)
                TextField(label, value: limited, format: .number)
                    .textFieldStyle(.plain).labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .fontWeight(.semibold).monospacedDigit()
                    .frame(width: 28)
                Text(unit).font(.system(size: 11)).foregroundStyle(Look.second).padding(.leading, 4)
                change("plus", "More \(label.lowercased())") { limited.wrappedValue = value.wrappedValue + step }
                    .disabled(value.wrappedValue >= range.upperBound)
            }
            .background(Look.card, in: RoundedRectangle(cornerRadius: Look.inner - 2))
        }
    }

    /// Goes on while it is held down.
    private func change(_ icon: String, _ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 11, weight: .medium)).foregroundStyle(Look.icon)
                .frame(width: 28, height: 26).contentShape(Rectangle())
        }
        .buttonStyle(PressDown())
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(name)
    }
}

/// The background of anything that opens inside the window.
struct Card: ViewModifier {
    func body(content: Content) -> some View {
        content.frame(maxWidth: .infinity).padding(10)
            .background(Look.card, in: RoundedRectangle(cornerRadius: Look.inner))
    }
}

struct WideButton: ButtonStyle {
    var prominent = false
    var accent = Color.white

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .frame(maxWidth: .infinity)
            .frame(height: 34)
            .foregroundStyle(prominent ? .black : .white)
            .background(prominent ? accent : Look.card,
                        in: RoundedRectangle(cornerRadius: Look.inner))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Rectangle())
    }
}

/// The words first and a small switch at the end of the line.
struct SmallSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack {
                configuration.label
                Spacer(minLength: 8)
                Capsule().fill(configuration.isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.white.opacity(0.16)))
                    .frame(width: 28, height: 17)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(configuration.isOn ? .black.opacity(0.8) : .white.opacity(0.8)).frame(width: 13, height: 13).padding(2)
                    }
                    .animation(.spring(response: 0.22, dampingFraction: 1), value: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}
