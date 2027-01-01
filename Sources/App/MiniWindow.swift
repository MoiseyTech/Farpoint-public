import Combine
import SwiftUI

/// The small picture that stays in front of every other window.
struct MiniView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var window: WindowState
    let open: (Request) -> Void
    var resize: (Double) -> Void = { _ in }
    var close: () -> Void = {}
    /// Part of the large window, which has its own frame and its own buttons to close and grow.
    var isLarge = false

    var body: some View {
        let journey = model.journey
        let asks = PictureCard.isNeeded(model, window), shows = window.hovers && !asks
        GeometryReader { space in
            let unit = min(1.6, max(1, space.size.width / 320))
            ZStack {
                Color.black
                if let place = model.place {
                    PlaceView(place: place, pictures: model.pictures, segments: journey.segments, progress: journey.progress,
                              light: journey.light, isResting: model.isResting, width: isLarge ? .full : .small)
                        .equatable()
                        .animation(.easeInOut(duration: 1.2), value: journey.progress)
                        .id(place.id)
                }
                LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom)
                    .allowsHitTesting(false)
                DragArea()
                VStack(spacing: 6 * unit) {
                    if shows {
                        HStack(spacing: 6) {
                            // The large window has the buttons of the system there.
                            if !isLarge { CornerButton(icon: "xmark", name: "Close the small window", action: close) }
                            Spacer()
                            CornerButton(icon: "chart.bar", name: "Statistics") { open(.statistics) }
                            if !isLarge {
                                CornerButton(icon: "arrow.up.left.and.arrow.down.right", name: "Open the large view") { open(.largeView) }
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    Text(shows ? bar(space.size.width).pointedName ?? state : state)
                        .font(.system(size: 13 * unit, weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.7), radius: 2)
                        .frame(maxWidth: .infinity, alignment: shows ? .center : .leading)
                        .opacity(asks ? 0 : 1)
                        .allowsHitTesting(false)
                    if shows { bar(space.size.width) }
                }
                .padding(10 * unit)
                if asks { PictureCard(model: model, window: window, unit: min(1.5, max(0.86, space.size.width / 330))) }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: isLarge ? 0 : 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.white.opacity(isLarge ? 0 : 0.1)))
        .contextMenu {
            if !isLarge {
                Button("Small") { resize(256) }
                Button("Medium") { resize(384) }
                Button("Large") { resize(576) }
                Divider()
                Button("Close", action: close)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func bar(_ width: Double) -> ControlBar {
        ControlBar(model: model, window: window, size: min(48, max(30, width * 0.115)))
    }

    /// Short, and without a clock unless the mouse is here or the time is always on.
    private var state: String {
        let journey = model.journey
        if model.isRunning && (window.hovers || model.alwaysShowTime) { return model.minutesLeft }
        switch model.clock.phase {
        case .idle: return model.stoppedShortText ?? (journey.isFinished ? "You made it" : "Ready")
        case .studying where model.clock.isExtra: return "Extra time"
        case .studying: return "Session \(min(journey.segments, journey.campsReached + 1)) of \(journey.segments)"
        case .onBreak: return journey.isFinished ? "You made it" : "Break until \(model.breakEnds)"
        case .breakOver: return model.minutesLate < 1 ? "Break is over" : "\(model.minutesLate) min late"
        }
    }
}

/// What a window asks for that another window shows.
enum Request { case largeView, statistics }

@MainActor
final class MiniWindow: NSObject, NSWindowDelegate {
    private let model: AppModel
    private let open: (Request) -> Void
    private let state = WindowState()
    private var panel: QuietPanel?
    private var watch: AnyCancellable?
    static let shape = NSSize(width: 16, height: 9)

    init(model: AppModel, open: @escaping (Request) -> Void) {
        self.model = model
        self.open = open
    }

    /// A question that was left open does not wait for the next session.
    func dropQuestion() { state.question = nil }

    func toggle() { model.miniIsOpen ? close() : show() }

    /// The small window where a larger one was, with the same top and the same middle.
    func show(below frame: NSRect?) {
        show()
        guard let panel, let frame else { return }
        panel.setFrameOrigin(NSPoint(x: frame.midX - panel.frame.width / 2, y: frame.maxY - panel.frame.height))
    }

    func show() {
        model.miniIsOpen = true
        guard panel == nil else { return }
        // It only takes the keyboard for a note, so typing goes on in the app below it.
        let panel = QuietPanel(contentRect: NSRect(x: 0, y: 0, width: 320, height: 180),
                            styleMask: [.borderless, .resizable, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = "Farpoint"
        panel.delegate = self
        panel.isReleasedWhenClosed = false
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.contentAspectRatio = Self.shape
        panel.contentMinSize = NSSize(width: 224, height: 126)
        panel.contentMaxSize = NSSize(width: 800, height: 450)
        let view = MiniView(model: model, window: state, open: open, resize: { [weak self] in self?.resize(to: $0) },
                            close: { [weak self] in self?.close() })
        panel.contentView = HoverView(rootView: view) { [weak self] inside in
            self?.state.hovers = inside
            self?.model.timeIsShowing = inside
        }
        if let screen = NSScreen.main?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: screen.maxX - 340, y: screen.minY + 20))
        }
        let corner = panel.frame
        if let last = model.miniFrame { panel.setFrame(last, display: false) }
        // The screen it was on may be gone.
        if !NSScreen.screens.contains(where: { $0.visibleFrame.intersection(panel.frame).width > 60 && $0.visibleFrame.intersection(panel.frame).height > 40 }) {
            panel.setFrame(corner, display: false)
        }
        self.panel = panel
        model.refresh()
        panel.orderFrontRegardless()
        watch = state.$draftMoment.map { $0 != nil }.removeDuplicates().sink { [weak panel] writing in
            // After the change is drawn, so the text field is there to receive the keyboard.
            DispatchQueue.main.async { panel?.takesKeyboard = writing }
        }
    }

    func windowDidMove(_ notification: Notification) { if let panel { model.miniFrame = panel.frame } }
    func windowDidResize(_ notification: Notification) { if let panel { model.miniFrame = panel.frame } }

    func close() {
        model.miniIsOpen = false
        model.timeIsShowing = false
        state.hovers = false
        watch = nil
        panel?.orderOut(nil)
        // The button that was pressed is inside the view, so let it finish first.
        let old = panel
        DispatchQueue.main.async { old?.contentView = nil }
        panel = nil
        model.pictures.release(.small)
    }

    /// The corner nearest to the edge of the screen stays where it is.
    private func resize(to width: Double) {
        guard let panel, let screen = (panel.screen ?? NSScreen.main)?.visibleFrame else { return }
        let old = panel.frame, size = NSSize(width: width, height: width * Self.shape.height / Self.shape.width)
        let x = old.midX > screen.midX ? old.maxX - size.width : old.minX
        let y = old.midY > screen.midY ? old.maxY - size.height : old.minY
        panel.setFrame(NSRect(origin: NSPoint(x: x, y: y), size: size), display: true, animate: true)
    }
}

/// Moves the window with the mouse. The window can not do that by itself, because the picture takes the press.
struct DragArea: NSViewRepresentable {
    final class Handle: NSView {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    }
    func makeNSView(context: Context) -> Handle { Handle() }
    func updateNSView(_ view: Handle, context: Context) {}
}

/// Does not become the window one types in, except while a note is open. The app below stays the active one even then.
final class QuietPanel: NSPanel {
    var takesKeyboard = false {
        didSet {
            guard takesKeyboard != oldValue else { return }
            if takesKeyboard { return makeKey() }
            guard isKeyWindow, isVisible else { return }
            // Leaving the screen for an instant is what gives the keyboard back.
            orderOut(nil)
            orderFrontRegardless()
        }
    }
    override var canBecomeKey: Bool { takesKeyboard }
}

/// Notices the mouse and accepts the first click also while another app is in front.
final class HoverView<Content: View>: NSHostingView<Content> {
    private var hover: ((Bool) -> Void)?
    private var own: NSTrackingArea?

    convenience init(rootView: Content, hover: @escaping (Bool) -> Void) {
        self.init(rootView: rootView)
        self.hover = hover
        // The window sets the size, not the picture.
        sizingOptions = []
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area)
        own = area
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseEntered(with event: NSEvent) {
        if event.trackingArea === own { hover?(true) } else { super.mouseEntered(with: event) }
    }

    override func mouseExited(with event: NSEvent) {
        if event.trackingArea === own { hover?(false) } else { super.mouseExited(with: event) }
    }
}
