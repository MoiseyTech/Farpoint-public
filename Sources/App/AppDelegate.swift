import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let model: AppModel
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private let window = WindowState()
    private lazy var climb = ClimbWindow(model: model) { [weak self] in self?.open($0) }
    private lazy var mini = MiniWindow(model: model) { [weak self] in self?.open($0) }
    private lazy var card = BreakCardWindow(model: model) { [weak self] in self?.open($0) }
    private lazy var stats = StatsWindow(model: model)
    private var hotkey: Hotkey?
    private var clickMonitor: Any?
    private var autoClose: Timer?

    init(model: AppModel) { self.model = model }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = EditMenu.make()
        let controller = NSHostingController(rootView: MainView(model: model, window: window, openClimb: { [weak self] in self?.open(.largeView) },
                                                                  openStats: { [weak self] in self?.open(.statistics) },
                                                                  toggleMini: { [weak self] in self?.mini.toggle() }))
        controller.sizingOptions = .preferredContentSize
        popover.contentViewController = controller
        // The light of the picture fills the whole window, up to its edges and its arrow.
        popover.hasFullSizeContent = true
        popover.appearance = NSAppearance(named: .darkAqua)
        popover.behavior = .transient
        popover.delegate = self

        item.button?.target = self
        item.button?.action = #selector(togglePopover)
        model.onChange = { [weak self] in self?.updateItem() }
        model.onCard = { [weak self] kind in
            self?.window.question = nil
            self?.climb.dropQuestion()
            self?.mini.dropQuestion()
            self?.card.show(kind)
        }
        hotkey = Hotkey { [weak self] in MainActor.assumeIsolated { self?.hotkeyPressed() } }

        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(willSleep), name: NSWorkspace.willSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(didWake), name: NSWorkspace.didWakeNotification, object: nil)
        // A window that stays open overnight must not show yesterday as today.
        NotificationCenter.default.addObserver(self, selector: #selector(dayChanged), name: .NSCalendarDayChanged, object: nil)
        updateItem()
        if model.miniIsOpen { mini.show() }
    }

    func applicationWillTerminate(_ notification: Notification) { model.willQuit() }

    @objc private nonisolated func dayChanged() { DispatchQueue.main.async { [weak self] in self?.model.refresh() } }
    @objc private func willSleep() { model.willSleep() }
    @objc private func didWake() { model.didWake() }

    @objc private func togglePopover() {
        // Back from a break: one press on the timer and studying goes on.
        if model.clock.phase == .breakOver && !model.startsNewJourney { return hotkeyPressed() }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            model.previewPlace()
            showPopover()
            takeFocus()
        }
    }

    private func takeFocus() {
        NSApp.activate()
        popover.contentViewController?.view.window?.makeKey()
    }

    private func open(_ request: Request) {
        popover.performClose(nil)
        switch request {
        case .largeView: climb.show()
        case .statistics: stats.show()
        }
    }

    /// Starts studying from any app, or goes on after a break. The window shows for a moment to confirm it.
    private func hotkeyPressed() {
        let wasStudying = model.clock.phase == .studying
        showPopover()
        if !wasStudying { window.pressStart(model) }
        // A new journey asks first. Pressing the shortcut again answers yes.
        if !wasStudying && model.clock.phase == .studying {
            autoClose = Timer.scheduledTimer(withTimeInterval: 3, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.popover.performClose(nil) }
            }
        }
    }

    private func showPopover() {
        autoClose?.invalidate()
        guard !popover.isShown, let button = item.button else { return }
        model.refresh()
        model.cube.isVisible = true
        window.isOpen = true
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        // A popover that opened by itself does not notice clicks in other apps.
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.popover.performClose(nil) }
        }
    }

    // Dragging the window away from the menu bar turns it into the small window that stays where it is put.
    func popoverShouldDetach(_ popover: NSPopover) -> Bool { true }

    func popoverDidDetach(_ popover: NSPopover) {
        let frame = popover.contentViewController?.view.window?.frame
        popover.close()
        mini.show(below: frame)
    }

    func popoverDidClose(_ notification: Notification) {
        autoClose?.invalidate()
        model.cube.isVisible = false
        model.timeIsShowing = false
        window.close()
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
    }

    private func updateItem() {
        guard let button = item.button else { return }
        let phase = model.clock.phase
        // During a break a tent stands in the place of the mountain, with the minutes that are left.
        button.image = phase == .onBreak || phase == .breakOver ? MenuIcon.tent : MenuIcon.image(filled: phase == .studying)
        button.imagePosition = .imageLeading
        button.title = phase == .onBreak || phase == .studying && model.alwaysShowTime && !model.clock.isExtra
            ? " \(Int((model.clock.remaining(now: model.now) / 60).rounded(.up)))m"
            : model.clock.isExtra && model.alwaysShowTime ? " +\(Int(model.clock.studied(now: model.now) / 60))m" : model.minutesLate > 0 ? " +\(model.minutesLate)m" : ""
        switch phase {
        case .idle: button.toolTip = "Farpoint"
        case .studying: button.toolTip = "Studying, \(model.minutesLeft)"
        case .onBreak: button.toolTip = "Break, \(model.minutesLeft)"
        case .breakOver: button.toolTip = "Break is over. Press to continue"
        }
        button.setAccessibilityLabel(button.toolTip)
    }
}

/// A mountain with the trail to its top. While studying, the mountain is full.
enum MenuIcon {
    static let tent: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let tent = NSBezierPath()
            tent.move(to: NSPoint(x: 7.8, y: 16.2))
            tent.line(to: NSPoint(x: 16.6, y: 2.6))
            tent.line(to: NSPoint(x: 1.4, y: 2.6))
            tent.line(to: NSPoint(x: 10.2, y: 16.2))
            tent.lineWidth = 1.4
            tent.lineJoinStyle = .round
            tent.lineCapStyle = .round
            let door = NSBezierPath()
            door.move(to: NSPoint(x: 9, y: 9))
            door.line(to: NSPoint(x: 12.2, y: 2.6))
            door.line(to: NSPoint(x: 5.8, y: 2.6))
            door.close()
            NSColor.black.set()
            tent.stroke()
            door.fill()
            return true
        }
        image.isTemplate = true
        return image
    }()

    static func image(filled: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let mountain = NSBezierPath()
            mountain.move(to: NSPoint(x: 1.6, y: 2.2))
            mountain.line(to: NSPoint(x: 9, y: 15.6))
            mountain.line(to: NSPoint(x: 16.4, y: 2.2))
            // Open at the foot, or it looks like a warning sign.
            if filled { mountain.close() }
            mountain.lineWidth = 1.4
            mountain.lineJoinStyle = .round
            mountain.lineCapStyle = .round
            let trail = NSBezierPath()
            trail.move(to: NSPoint(x: 7, y: 2.4))
            trail.curve(to: NSPoint(x: 9, y: 6.6), controlPoint1: NSPoint(x: 12.6, y: 3.6), controlPoint2: NSPoint(x: 11.8, y: 5.6))
            trail.curve(to: NSPoint(x: 9, y: 11.4), controlPoint1: NSPoint(x: 6.4, y: 7.6), controlPoint2: NSPoint(x: 9.8, y: 8.8))
            trail.lineWidth = filled ? 1.6 : 1.3
            trail.lineCapStyle = .round
            NSColor.black.set()
            mountain.stroke()
            if filled {
                mountain.fill()
                NSGraphicsContext.current?.compositingOperation = .destinationOut
            }
            trail.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }
}
