import SwiftUI

/// The buttons that appear on the picture when the mouse is there, and the cards that open on it.
/// The large view and the small window in front use the same ones.
struct ControlBar: View {
    @ObservedObject var model: AppModel
    @ObservedObject var window: WindowState
    /// The diameter of a button.
    let size: Double

    struct Item: Identifiable {
        let icon: String, name: String
        var badge = 0
        var isMain = false
        let action: () -> Void
        var id: String { icon }
    }

    var body: some View {
        HStack(spacing: size * 0.12) {
            ForEach(items) { item in
                let pointed = window.pointed == item.id
                Button(action: item.action) {
                    Group {
                        if item.icon == PhoneIcon.name { PhoneIcon(size: size * 0.46) } else { Image(systemName: item.icon) }
                    }
                    .font(.system(size: size * 0.44, weight: .regular))
                    .foregroundStyle(.white.opacity(pointed ? 1 : 0.88))
                    .frame(width: size, height: size)
                    .background(.white.opacity(pointed ? 0.24 : item.isMain ? 0.16 : 0), in: RoundedRectangle(cornerRadius: size * 0.32))
                    .overlay(alignment: .topTrailing) {
                        if item.badge > 0 {
                            Text("\(item.badge)")
                                .font(.system(size: size * 0.27, weight: .bold)).monospacedDigit()
                                .foregroundStyle(.black)
                                .padding(.horizontal, size * 0.1)
                                .frame(minWidth: size * 0.4, minHeight: size * 0.4)
                                .background(Gold.color, in: Capsule())
                                .offset(x: size * 0.08, y: -size * 0.08)
                        }
                    }
                    // The gaps between the buttons belong to them, so there is nothing to miss.
                    .padding(size * 0.12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressDown())
                .padding(-size * 0.12)
                .onHover { inside in
                    if inside { window.pointed = item.id } else if window.pointed == item.id { window.pointed = nil }
                }
                .accessibilityLabel(item.name)
            }
        }
        .padding(size * 0.12)
        .background(.black.opacity(0.5), in: RoundedRectangle(cornerRadius: size * 0.44))
        .animation(.easeOut(duration: 0.12), value: window.pointed)
        .contextMenu {
            if model.phoneToday > 0 { Button("Take back the last phone touch", action: model.undoPhone) }
        }
    }

    /// The name of the button under the mouse. A tooltip would take a second to come.
    var pointedName: String? { items.first { $0.id == window.pointed }?.name }

    private var items: [Item] {
        let note = Item(icon: "square.and.pencil", name: "Write a note") { window.startNote(model) }
        guard model.clock.phase == .studying else {
            let start = Item(icon: "play.fill", name: model.startLabel, isMain: true) { window.pressStart(model) }
            let more = Item(icon: "plus", name: "Keep studying", action: model.startExtra)
            return model.clock.phase == .idle ? (model.canStudyExtra ? [more, start, note] : [start, note])
                : [start, note, Item(icon: "checkmark", name: "Finish") { window.pressDone(model) }]
        }
        let touched = model.phoneToday
        let pause = Item(icon: "pause.fill", name: "Break", action: model.takeBreak)
        let done = Item(icon: "checkmark", name: "Done") { window.pressDone(model) }
        let marks = [
            note,
            Item(icon: PhoneIcon.name, name: touched == 0 ? "I touched my phone" : "Phone, \(touched) today", badge: touched, action: model.touchPhone),
        ]
        return marks + (model.clock.isExtra ? [done] : [pause, done])
    }
}

/// A phone of any make, drawn here. The phone among the symbols of macOS may only stand for an iPhone.
struct PhoneIcon: View {
    static let name = "phone.own"
    let size: Double

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.17).strokeBorder(lineWidth: size * 0.1)
            .overlay(alignment: .bottom) { Capsule().frame(width: size * 0.2, height: size * 0.08).padding(.bottom, size * 0.18) }
            .frame(width: size * 0.62, height: size)
            .accessibilityHidden(true)
    }
}

enum Gold { static let color = Color(red: 1, green: 0.80, blue: 0.42) }

struct PressDown: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.92 : 1)
    }
}

/// A round button in the corner of a picture.
struct CornerButton: View {
    let icon: String, name: String
    var size = 28.0
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.43, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(.black.opacity(0.38), in: RoundedRectangle(cornerRadius: size * 0.32))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel(name)
    }
}

/// Puts the cursor in a field as soon as it is there. The field can not have it while it is still being made,
/// or before its window has the keyboard, so both moments ask again.
struct StartsWriting: ViewModifier {
    let writing: FocusState<Bool>.Binding
    /// Asking again selects what is there, and the next letter would erase it.
    let isEmpty: Bool

    func body(content: Content) -> some View {
        content
            .focused(writing)
            .onAppear(perform: start)
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in if isEmpty { start() } }
    }

    private func start() {
        writing.wrappedValue = false
        DispatchQueue.main.async { writing.wrappedValue = true }
    }
}

/// A note or a question, in the middle of the window it was asked for in.
struct PictureCard: View {
    @ObservedObject var model: AppModel
    @ObservedObject var window: WindowState
    @FocusState private var writing: Bool
    let unit: Double

    init(model: AppModel, window: WindowState, unit: Double) {
        self.model = model
        self.window = window
        self.unit = unit
    }

    static func isNeeded(_ model: AppModel, _ window: WindowState) -> Bool {
        window.draftMoment != nil || window.question == .start && model.startsNewJourney || window.question == .done && model.canFinishEarly
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.35)
            Group {
                if let moment = window.draftMoment { note(moment) }
                else if window.question == .start { start }
                else { done }
            }
            .padding(12 * unit)
            .frame(maxWidth: 330 * unit)
            .background(.black.opacity(0.86), in: RoundedRectangle(cornerRadius: 16 * unit))
            .overlay(RoundedRectangle(cornerRadius: 16 * unit).strokeBorder(.white.opacity(0.08)))
            .padding(8 * unit)
        }
        .foregroundStyle(.white)
    }

    private func note(_ moment: Moment) -> some View {
        VStack(alignment: .leading, spacing: 8 * unit) {
            Text([PlanView.time(moment.at), moment.summary].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.system(size: 10.5 * unit)).foregroundStyle(.white.opacity(0.6)).monospacedDigit().lineLimit(1)
            // Room for three lines from the start, so nothing moves while writing.
            TextField("What did you notice?", text: $window.draft, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 13.5 * unit))
                .lineLimit(3, reservesSpace: true)
                .modifier(StartsWriting(writing: $writing, isEmpty: window.draft.isEmpty))
                .onSubmit { window.saveNote(model) }
                .onExitCommand(perform: window.cancelNote)
            HStack(spacing: 7 * unit) {
                small("I'm tired") {
                    window.draft = "Tired"
                    window.saveNote(model)
                }
                .opacity(window.draft.isEmpty ? 1 : 0)
                .disabled(!window.draft.isEmpty)
                Spacer(minLength: 0)
                small("Cancel", action: window.cancelNote)
                small("Save", main: true) { window.saveNote(model) }
                    .disabled(window.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private var start: some View {
        let plan = model.plan, count = plan.blocks.filter { $0.session != nil }.count
        return VStack(spacing: 9 * unit) {
            title("Start a new journey?", "\(count) session\(count == 1 ? "" : "s"), \(PlanView.time(plan.start)) to \(PlanView.time(plan.end))")
            HStack(spacing: 7 * unit) {
                small("Not yet") { window.question = nil }
                small("Start journey", main: true) { window.pressStart(model) }.keyboardShortcut(.defaultAction)
            }
        }
    }

    private var done: some View {
        VStack(spacing: 9 * unit) {
            title("Done already?", model.doneSummary)
            HStack(spacing: 7 * unit) {
                small(model.finishLabel, main: true) {
                    window.question = nil
                    model.finishEarly()
                }
                small("Stop here") {
                    window.question = nil
                    model.stop()
                }
            }
            small("Keep going") { window.question = nil }
        }
    }

    private func title(_ text: String, _ more: String) -> some View {
        VStack(spacing: 2 * unit) {
            Text(text).font(.system(size: 13.5 * unit, weight: .semibold))
            Text(more).font(.system(size: 11 * unit)).foregroundStyle(.white.opacity(0.65)).monospacedDigit()
                .multilineTextAlignment(.center)
        }
    }

    private func small(_ name: String, main: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(name)
                .font(.system(size: 11.5 * unit, weight: main ? .semibold : .medium)).lineLimit(1)
                .foregroundStyle(main ? .black : .white)
                .padding(.horizontal, 11 * unit).padding(.vertical, 6 * unit)
                .background(main ? Glow.of(model.place, model.pictures, light: model.journey.light).accent : .white.opacity(0.12), in: RoundedRectangle(cornerRadius: 9 * unit))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressDown())
    }
}
