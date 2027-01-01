import Combine
import SwiftUI

/// A postcard from the way, in the middle of the screen: a break begins, a break is over, the journey is done.
struct BreakCard: View {
    enum Kind: Equatable {
        /// These two tell something and leave by themselves.
        case pause, extraDone
        /// These two ask something and wait for an answer.
        case back, arrival

        @MainActor func waits(_ model: AppModel) -> Bool { self == .back || self == .arrival && model.offersExtra }
    }

    @ObservedObject var model: AppModel
    @ObservedObject var window: WindowState
    @FocusState private var writing: Bool
    let kind: Kind
    /// Continue, or keep studying.
    let goOn: () -> Void
    let close: () -> Void
    let finish: () -> Void
    let openLarge: () -> Void

    init(model: AppModel, window: WindowState, kind: Kind, goOn: @escaping () -> Void = {}, close: @escaping () -> Void = {},
         finish: @escaping () -> Void = {}, openLarge: @escaping () -> Void = {}) {
        (self.model, self.window, self.kind) = (model, window, kind)
        (self.goOn, self.close, self.finish, self.openLarge) = (goOn, close, finish, openLarge)
    }

    static let width = 400.0
    private static let lateColor = Color(red: 1, green: 0.55, blue: 0.40)

    var body: some View {
        let journey = model.journey
        VStack(alignment: .leading, spacing: 0) {
            if let place = model.place {
                PlaceView(place: place, pictures: model.pictures, segments: journey.segments, progress: journey.progress,
                          light: journey.light, isResting: model.isResting, width: .small)
                    .equatable()
                    .frame(width: Self.width, height: Self.width * 9 / 16)
                    .overlay(alignment: .topTrailing) {
                        CornerButton(icon: "arrow.up.left.and.arrow.down.right", name: "Large view", action: openLarge).padding(10)
                    }
                    // Closes only the card. The clock goes on, and the end of the break shows the next one.
                    .overlay(alignment: .topLeading) { CornerButton(icon: "xmark", name: "Close", action: close).padding(10) }
            }
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(title).font(.system(size: 21, weight: .semibold)).foregroundStyle(isLate ? Self.lateColor : .white)
                        if let beside { Text(beside).font(.system(size: 17)).foregroundStyle(Look.second) }
                        Spacer(minLength: 0)
                        // The quiet card has no row of buttons, so the note stands here.
                        if !kind.waits(model) && window.draftMoment == nil { noteButton }
                    }
                    Text(more).font(.system(size: 13)).foregroundStyle(Look.second).fixedSize(horizontal: false, vertical: true)
                }
                .monospacedDigit()
                if kind == .extraDone, let sitting = model.lastSitting { FineBar(done: sitting.parts.plan, more: sitting.parts.all, height: 12) }
                if let moment = window.draftMoment { note(moment) } else if kind.waits(model) { answers }
            }
            .padding(16)
        }
        .frame(width: Self.width)
        .foregroundStyle(.white)
        .background(Color(red: 0.09, green: 0.094, blue: 0.11))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(.white.opacity(0.12)))
        .environment(\.colorScheme, .dark)
    }

    // MARK: Words

    private var isLate: Bool { kind == .back && model.minutesLate >= 1 }

    private var title: String {
        switch kind {
        case .pause: return "Break"
        case .back: return isLate ? "You are \(model.minutesLate < 60 ? "\(model.minutesLate) min" : Report.duration(model.clock.late(now: model.now))) late" : "Break is over"
        case .arrival: return "You made it"
        case .extraDone: return "\(Report.duration(model.data.sessions.last?.seconds ?? 0)) extra"
        }
    }

    private var beside: String? { kind == .pause ? "\(model.breakLength) min, until \(model.breakEnds)" : nil }

    private var more: String {
        let journey = model.journey, sitting = model.lastSitting
        switch kind {
        case .pause, .back:
            var here = "\(journey.campsReached) of \(journey.segments) sessions done"
            if let place = model.place {
                if let stop = model.restingAt { here = "\(place.stopTitle(stop, of: journey.segments)), \(here)" } else { here = "\(place.name), \(here)" }
            }
            // The delay of this break is in the title. Together with earlier ones it is worth a line.
            let all = model.lateToday
            return isLate && all - model.clock.late(now: model.now) >= 60 ? "\(here)\nLate today: \(Report.duration(all)) in all" : here
        case .arrival:
            return [model.place?.name, sitting.map { "\(Report.duration($0.studied)) studied" }].compactMap { $0 }.joined(separator: ", ")
        case .extraDone:
            return sitting.map { "\(Report.duration($0.studied)) studied, \(Report.duration($0.extra)) of it after the journey" } ?? ""
        }
    }

    // MARK: Buttons

    @ViewBuilder private var answers: some View {
        HStack(spacing: 8) {
            if kind == .back {
                Button(model.minutesLate < 1 ? "Continue" : "Start now", action: goOn).buttonStyle(WideButton(prominent: true, accent: accent))
                Button("Not yet", action: close).buttonStyle(WideButton())
                Button("Finish", action: finish).buttonStyle(WideButton()).help("Stop studying for today")
            } else {
                Button("Keep studying", action: goOn).buttonStyle(WideButton(prominent: true, accent: accent))
                    .help("For a little more after the journey. It counts in the statistics")
                Button("I'm done", action: close).buttonStyle(WideButton())
            }
            noteButton
        }
    }

    private var noteButton: some View {
        LineIcon(window: window, id: "note", icon: "square.and.pencil", name: "Write a note") { window.startNote(model) }
            .help("Write a note")
    }

    private var accent: Color { Glow.of(model.place, model.pictures, light: model.journey.light).accent }

    private func note(_ moment: Moment) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField(kind == .arrival || kind == .extraDone ? "How was it?" : "What did you notice?", text: $window.draft, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .lineLimit(3, reservesSpace: true)
                .modifier(StartsWriting(writing: $writing, isEmpty: window.draft.isEmpty))
                .onSubmit { window.saveNote(model) }
                .onExitCommand(perform: window.cancelNote)
                .padding(10)
                .background(Look.card, in: RoundedRectangle(cornerRadius: Look.inner))
            HStack(spacing: 8) {
                Spacer()
                Button("Cancel", action: window.cancelNote).buttonStyle(SoftButton())
                Button("Save") { window.saveNote(model) }.buttonStyle(SoftButton(accent: accent))
                    .disabled(window.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}

@MainActor
final class BreakCardWindow {
    private let model: AppModel
    private let open: (Request) -> Void
    let state = WindowState()
    private(set) var panel: QuietPanel?
    private(set) var kind: BreakCard.Kind?
    private var watch: Set<AnyCancellable> = []
    private var leaving: Timer?
    private var reminder: Timer?

    /// How long a card that asks nothing stays.
    static let stay: TimeInterval = 7
    /// After "Not yet" the card comes back this often, without a sound.
    static let reminderEvery: TimeInterval = 10 * 60

    init(model: AppModel, open: @escaping (Request) -> Void) {
        self.model = model
        self.open = open
        // The answer can come from any window, or from the shortcut. Then the question is gone.
        model.$clock.map(\.phase).removeDuplicates().receive(on: DispatchQueue.main).sink { [weak self] _ in self?.check() }.store(in: &watch)
        // Being late can add a line to the card.
        model.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.fit() }.store(in: &watch)
        state.$draftMoment.map { $0 != nil }.removeDuplicates().sink { [weak self] isWriting in
            // After the change is drawn, so the text field is there to receive the keyboard.
            DispatchQueue.main.async {
                guard let self else { return }
                self.panel?.takesKeyboard = isWriting
                self.fit()
                if isWriting { self.leaving?.invalidate() } else { self.leaveLater() }
            }
        }.store(in: &watch)
    }

    func show(_ kind: BreakCard.Kind) {
        reminder?.invalidate()
        leaving?.invalidate()
        model.refresh()
        self.kind = kind
        let isNew = panel == nil
        let panel = panel ?? makePanel()
        self.panel = panel
        let view = BreakCard(model: model, window: state, kind: kind, goOn: { [weak self] in self?.goOn() }, close: { [weak self] in self?.close() },
                             finish: { [weak self] in self?.finish() }, openLarge: { [weak self] in
            self?.close()
            self?.open(.largeView)
        })
        let content = HoverView(rootView: view) { [weak self] inside in
            self?.state.hovers = inside
            if inside { self?.leaving?.invalidate() } else { self?.leaveLater() }
        }
        // Here the words set the height, so the card has to tell its size.
        content.sizingOptions = .intrinsicContentSize
        panel.contentView = content
        fit()
        if isNew {
            panel.alphaValue = 0
            center(panel)
            panel.orderFrontRegardless()
        }
        NSAnimationContext.runAnimationGroup { $0.duration = 0.5; panel.animator().alphaValue = 1 }
        leaveLater()
    }

    private func makePanel() -> QuietPanel {
        // It never takes the keyboard from the app below, except for a note.
        let panel = QuietPanel(contentRect: NSRect(x: 0, y: 0, width: BreakCard.width, height: 340),
                               styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = "Farpoint"
        panel.isReleasedWhenClosed = false
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        return panel
    }

    /// The screen where the mouse is, a little above its middle.
    private func center(_ panel: NSPanel) {
        let mouse = NSEvent.mouseLocation
        guard let screen = (NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main)?.visibleFrame else { return }
        panel.setFrameOrigin(NSPoint(x: (screen.midX - panel.frame.width / 2).rounded(), y: (screen.midY - panel.frame.height / 2 + screen.height * 0.04).rounded()))
    }

    /// The card grows downwards, so the picture does not move.
    private func fit() {
        panel?.contentView?.layoutSubtreeIfNeeded()
        guard let panel, let size = panel.contentView?.fittingSize, size.height > 0 else { return }
        let old = panel.frame
        guard old.size != size else { return }
        panel.setFrame(NSRect(x: old.minX, y: old.maxY - size.height, width: size.width, height: size.height), display: true)
        panel.invalidateShadow()
    }

    private func leaveLater() {
        leaving?.invalidate()
        guard let kind, !kind.waits(model), !state.hovers, state.draftMoment == nil else { return }
        leaving = Timer.scheduledTimer(withTimeInterval: Self.stay, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.close() } }
    }

    private func goOn() {
        let isArrival = kind == .arrival
        close()
        if isArrival { model.startExtra() } else { model.startStudy() }
    }

    private func finish() {
        close()
        model.stop()
    }

    /// Words that were already written are kept.
    func close() {
        guard let panel else { return }
        if state.draftMoment != nil { state.saveNote(model) }
        leaving?.invalidate()
        panel.takesKeyboard = false
        self.panel = nil
        kind = nil
        state.close()
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.35; panel.animator().alphaValue = 0 }, completionHandler: {
            MainActor.assumeIsolated {
                panel.orderOut(nil)
                panel.contentView = nil
            }
        })
        remindLater()
    }

    private func remindLater() {
        reminder?.invalidate()
        guard model.clock.phase == .breakOver else { return }
        reminder = Timer.scheduledTimer(withTimeInterval: Self.reminderEvery, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { if self?.model.clock.phase == .breakOver { self?.show(.back) } }
        }
    }

    private func check() {
        let phase = model.clock.phase
        if phase != .breakOver { reminder?.invalidate() }
        switch kind {
        case .pause where phase != .onBreak && phase != .breakOver, .back where phase != .breakOver,
             .arrival where phase != .idle, .extraDone where phase != .idle: close()
        default: break
        }
    }
}
