import Combine
import SwiftUI

/// The large view: the whole picture, with the state of the session in the corner.
struct ClimbView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var window: WindowState
    var open: (Request) -> Void = { _ in }

    var body: some View {
        let journey = model.journey
        GeometryReader { space in
            let unit = space.size.width / 1300
            // The words would be too small to read here, so a small window looks like the one that stays in front.
            if space.size.width < Self.smallest {
                MiniView(model: model, window: window, open: open, isLarge: true)
                    // Behind the title bar there is room for the buttons too.
                    .ignoresSafeArea()
            } else { ZStack(alignment: .topLeading) {
                Color.black
                if let place = model.place {
                    PlaceView(place: place, pictures: model.pictures, segments: journey.segments,
                                 progress: journey.progress, light: journey.light, isResting: model.isResting, labels: true)
                        .equatable()
                        .animation(.easeInOut(duration: 3), value: journey.progress)
                        .id(place.id)
                    RadialGradient(colors: [.black.opacity(0.42), .clear], center: place.hasGoalInCorner ? .topTrailing : .topLeading,
                                   startRadius: 0, endRadius: 720 * unit)
                        .allowsHitTesting(false)
                    DragArea()
                    status(place, journey, unit)
                        .padding(.horizontal, 64 * unit)
                        .padding(.top, 58 * unit)
                        .frame(maxWidth: .infinity, alignment: place.hasGoalInCorner ? .trailing : .leading)
                }
                if window.hovers && !PictureCard.isNeeded(model, window) {
                    HStack(spacing: 8) {
                        CornerButton(icon: "chart.bar", name: "Statistics", size: 32) { open(.statistics) }
                        CornerButton(icon: model.keepsInFront ? "pin" : "pin.slash",
                                     name: model.keepsInFront ? "Stays in front of other windows. Press to let it go behind them" : "Keep in front of other windows",
                                     size: 32) { model.keepsInFront.toggle() }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    let bar = ControlBar(model: model, window: window, size: min(60, max(46, 52 * unit)))
                    VStack(spacing: 8) {
                        Text(bar.pointedName ?? " ").font(.system(size: 14, weight: .medium)).foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.8), radius: 3)
                        bar
                    }
                    .padding(.bottom, 26 * unit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
                if PictureCard.isNeeded(model, window) { PictureCard(model: model, window: window, unit: max(1.15, 1.35 * unit)) }
            }
            }
        }
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
    }

    static let smallest = 760.0

    private func status(_ place: Place, _ journey: Journey, _ unit: Double) -> some View {
        VStack(alignment: place.hasGoalInCorner ? .trailing : .leading, spacing: 0) {
            // The words let the mouse through to what moves the window.
            Group {
                Text(state)
                    .font(.system(size: 19 * unit, weight: .bold))
                    .tracking(6 * unit)
                    .foregroundStyle(Color(red: 1, green: 0.80, blue: 0.42))
                // The distance takes the place of a clock, unless the time was asked for.
                Text(showsTime ? model.clockText : headline(place, journey))
                    .font(.system(size: (!showsTime && (journey.isFinished || model.restingAt != nil) ? 72 : 92) * unit, weight: .thin))
                    .monospacedDigit()
                    .padding(.vertical, 2 * unit)
                HStack(spacing: 6 * unit) {
                    ForEach(0..<journey.segments, id: \.self) { part in
                        let done = min(1, max(0, Double(journey.steps) / Double(Journey.stepsPerSegment) - Double(part)))
                        // Every line is a step on the trail, or a few of them in a long journey.
                        let width = 390 * unit / Double(journey.segments), lines = min(Journey.stepsPerSegment, Int(width / (5 * unit)))
                        HStack(spacing: 0) {
                            ForEach(0..<lines, id: \.self) { n in
                                Capsule().fill((Double(n) + 0.5) / Double(lines) <= done ? Gold.color : .white.opacity(0.55))
                                    .frame(width: 2 * unit).frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .frame(width: width, height: 14 * unit)
                    }
                }
                .padding(.bottom, 14 * unit)
                Text(next(place, journey))
                    .font(.system(size: 14 * unit, design: .monospaced))
                    .tracking(1.8 * unit)
                    .foregroundStyle(.white.opacity(0.85))
            }
            .allowsHitTesting(false)
            actions(unit).padding(.top, 22 * unit)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.35), radius: 4 * unit)
        .background(DragArea())
        .onHover {
            model.timeIsShowing = $0
            window.showsTime = $0
        }
    }

    /// Going on is always one press away. Everything else waits for the mouse.
    @ViewBuilder private func actions(_ unit: Double) -> some View {
        if model.clock.phase != .studying {
            button(model.startLabel, unit) { window.pressStart(model) }
                .keyboardShortcut(PictureCard.isNeeded(model, window) ? nil : .defaultAction)
        }
    }

    private var showsTime: Bool { model.isRunning && (window.showsTime || model.alwaysShowTime) }

    private func headline(_ place: Place, _ journey: Journey) -> String {
        if journey.isFinished { return place.name }
        if let stop = model.restingAt { return place.stopTitle(stop, of: journey.segments) }
        return place.distance(at: journey.progress)
    }

    private var state: String {
        switch model.clock.phase {
        case .idle: return model.stoppedShortText?.uppercased() ?? (model.journey.isFinished ? "YOU MADE IT" : "READY")
        case .studying: return model.clock.isExtra ? "EXTRA TIME" : "FOCUS"
        case .onBreak: return model.journey.isFinished ? "YOU MADE IT" : "BREAK UNTIL \(model.breakEnds)"
        case .breakOver: return model.journey.isFinished ? "YOU MADE IT" : model.minutesLate < 1 ? "BREAK IS OVER" : "\(model.minutesLate) MIN LATE"
        }
    }

    private func next(_ place: Place, _ journey: Journey) -> String {
        if journey.isFinished {
            let sessions = "\(journey.segments) session\(journey.segments == 1 ? "" : "s")"
            return "\(place.place)  \(place.distance(at: 1))  \(sessions)".uppercased()
        }
        if let stop = model.restingAt {
            return "YOUR REST POINT  \(place.distance(at: journey.progress))  \(stop) OF \(journey.segments) DONE".uppercased()
        }
        if model.isOnChosenBreak, let left = model.clock.leftOver {
            return "YOUR REST POINT  \(Int((left / 60).rounded(.up))) MIN LEFT IN SESSION \(journey.campsReached + 1)"
        }
        let camp = journey.nextCamp / Journey.stepsPerSegment
        let distance = place.distance(at: Double(journey.nextCamp) / Double(journey.totalSteps)).uppercased()
        let goal = camp == journey.segments && !place.isVoyage && place.landmarks == nil
            ? "THE SUMMIT" : place.stopTitle(camp, of: journey.segments).uppercased()
        return "NEXT  \(goal)  \(distance)"
    }

    private func button(_ title: String, _ unit: Double, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15 * unit, weight: .semibold))
                .foregroundStyle(.black)
                .padding(.horizontal, 24 * unit)
                .frame(height: 38 * unit)
                .background(Glow.of(model.place, model.pictures, light: model.journey.light).accent, in: RoundedRectangle(cornerRadius: 12 * unit))
                // The shadow belongs to the button, not to its letters.
                .compositingGroup()
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

@MainActor
final class ClimbWindow: NSObject, NSWindowDelegate {
    private let model: AppModel
    private let open: (Request) -> Void
    private let state = WindowState()
    private var window: NSWindow?
    private var watch: AnyCancellable?
    private var isFullScreen = false

    init(model: AppModel, open: @escaping (Request) -> Void) {
        self.model = model
        self.open = open
    }

    /// A question that was left open does not wait for the next session.
    func dropQuestion() { state.question = nil }

    func windowWillClose(_ notification: Notification) {
        watch = nil
        window?.contentView = nil
        window = nil
        state.close()
        model.pictures.release(.full)
    }

    // A screen has its own shape, and the picture fills it.
    func windowWillEnterFullScreen(_ notification: Notification) {
        isFullScreen = true
        keepInFront()
        window?.contentResizeIncrements = NSSize(width: 1, height: 1)
    }

    func windowDidExitFullScreen(_ notification: Notification) {
        isFullScreen = false
        window?.contentAspectRatio = MiniWindow.shape
        keepShape()
        keepInFront()
    }

    /// In front of the windows of all apps and on every desktop. A small one always, a large one unless the pin is out.
    private func keepInFront() {
        guard let window else { return }
        let inFront = !isFullScreen && (model.keepsInFront || window.frame.width < ClimbView.smallest)
        window.level = inFront ? .floating : .normal
        window.collectionBehavior = inFront ? [.fullScreenPrimary, .canJoinAllSpaces] : [.fullScreenPrimary]
    }

    func windowDidResize(_ notification: Notification) { if window?.inLiveResize == false { windowDidEndLiveResize(notification) } }
    func windowDidEndLiveResize(_ notification: Notification) {
        keepShape()
        keepInFront()
    }

    /// Dragging keeps the shape by itself. This is for windows that were placed by the system or saved by an older version.
    private func keepShape() {
        guard let window, !isFullScreen else { return }
        let old = window.frame, shape = MiniWindow.shape
        let width = min(old.width, old.height * shape.width / shape.height)
        // A tall narrow window gets lower, a wide one narrower. Neither gets smaller than the smallest size.
        let size = NSSize(width: max(288, width).rounded(), height: (max(288, width) * shape.height / shape.width).rounded())
        guard abs(size.width - old.width) > 2 || abs(size.height - old.height) > 2 else { return }
        window.setFrame(NSRect(x: old.minX, y: old.maxY - size.height, width: size.width, height: size.height), display: true)
    }

    /// On arrival the window comes to the front by itself, without taking the keyboard from another app.
    func show(takingFocus: Bool = true) {
        if window == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1120, height: 630),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                                  backing: .buffered, defer: false)
            window.title = "Farpoint"
            window.delegate = self
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.isReleasedWhenClosed = false
            window.isMovableByWindowBackground = true
            window.backgroundColor = .black
            window.contentMinSize = NSSize(width: 288, height: 162)
            window.contentAspectRatio = MiniWindow.shape
            window.contentView = HoverView(rootView: ClimbView(model: model, window: state, open: open)) { [weak self] inside in
                self?.state.hovers = inside
                if !inside || window.frame.width < ClimbView.smallest { self?.model.timeIsShowing = inside }
            }
            window.center()
            window.setFrameAutosaveName("Climb")
            self.window = window
            keepShape()
            watch = model.$keepsInFront.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.keepInFront() }
            keepInFront()
        }
        model.refresh()
        if takingFocus {
            NSApp.activate()
            window?.makeKeyAndOrderFront(nil)
        } else {
            window?.orderFrontRegardless()
        }
    }
}
