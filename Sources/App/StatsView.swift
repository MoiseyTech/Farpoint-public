import SwiftUI
import UniformTypeIdentifiers

/// What the statistics window remembers while it is open.
final class StatsState: ObservableObject {
    /// The start of the studying that is shown. Nil for the last seven days.
    @Published var selection: Date?
    /// The note whose delete button was pressed once.
    @Published var deleting: UUID?
    @Published var copied = false
    /// Choosing what to export takes the place of what is shown.
    @Published var isExporting = false
    /// The days that will be exported, and the shortcut that chose them, if one did.
    @Published var days: Set<Date> = []
    @Published var range: ExportRange?
    @Published var onlyNotes = false

    func show(_ id: Date?) {
        (selection, deleting, copied, isExporting, pointer.place) = (id, nil, false, false, nil)
    }

    let pointer = Pointer()
}

/// Where the mouse is on the days of the week. On its own, so that moving it redraws only them.
final class Pointer: ObservableObject {
    struct Place: Equatable { var day: Int, x: Double, y: Double }
    @Published var place: Place?
}

/// Everything that was recorded: a list of all the studying at the side, and what is chosen there beside it.
struct StatsView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var state: StatsState
    var export: ([Sitting], Report) -> Void = { _, _ in }

    enum Mark {
        static let study = color(0x257DE0, 0x338CED), planned = color(0x00B894, 0x00A888)
        static let chosen = color(0xE98BC6, 0xF29AD0), late = color(0xEC4647, 0xDC3C3D)
        static let phone = color(0xE8810C, 0xF0912B)
        /// A yellow green, far enough from the green of the breaks also for color blind eyes.
        static let extra = color(0x5F9A12, 0x93CF3B)

        static func color(_ light: Int, _ dark: Int) -> Color {
            Color(nsColor: NSColor(name: nil) { look in
                let hex = look.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
                return NSColor(srgbRed: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, alpha: 1)
            })
        }

        static func of(_ kind: History.Span.Kind) -> Color {
            switch kind {
            case .study: return study
            case .extra: return extra
            case .planned: return planned
            case .chosen: return chosen
            case .late: return late
            }
        }
    }

    static let smallest = NSSize(width: 640, height: 420)

    var body: some View {
        let sittings = model.sittings
        GeometryReader { space in
        let isNarrow = space.size.width < 800
        HStack(spacing: 0) {
            list(sittings).frame(width: isNarrow ? 212 : 250).background(.black.opacity(0.22))
            ScrollView {
                Group {
                    if state.isExporting {
                        ExportView(model: model, state: state, sittings: sittings, export: export)
                    } else if let chosen = sittings.first(where: { $0.id == state.selection }) {
                        SittingView(model: model, state: state, sitting: chosen, export: export)
                    } else {
                        WeekView(model: model, state: state, sittings: sittings)
                    }
                }
                .padding(isNarrow ? 14 : 20)
                .frame(maxWidth: 760, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        }
        .frame(minWidth: Self.smallest.width, minHeight: Self.smallest.height)
        .background(Look.graphite)
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
    }

    // MARK: The list

    private func list(_ sittings: [Sitting]) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    entry(nil) {
                        Label("Last 7 days", systemImage: "chart.bar").font(.system(size: 13, weight: .medium))
                    }
                    Text(sittings.isEmpty ? "Your study sessions will be listed here." : "All studying")
                        .font(.system(size: 11, weight: .medium)).foregroundStyle(Look.second)
                        .padding(.horizontal, 10).padding(.top, 12).padding(.bottom, 2)
                    ForEach(sittings.reversed()) { sitting in entry(sitting.id) { SittingRow(sitting: sitting) } }
                }
                .padding(10)
            }
            Button {
                state.show(state.selection)
                state.isExporting = true
                if state.days.isEmpty {
                    state.range = .week
                    state.days = ExportRange.week.days(from: ExportView.days(sittings), now: model.now)
                }
            } label: {
                Label("Export…", systemImage: "square.and.arrow.up").font(.system(size: 12, weight: state.isExporting ? .semibold : .regular))
                    .frame(maxWidth: .infinity).frame(height: 34)
                    .background(state.isExporting ? Look.chosen : Look.quiet, in: RoundedRectangle(cornerRadius: Look.inner))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(10)
            .disabled(sittings.isEmpty)
            .help("Choose days and save them as a text file")
        }
    }

    private func entry<Content: View>(_ id: Date?, @ViewBuilder content: () -> Content) -> some View {
        let isChosen = state.selection == id && !state.isExporting
        return Button {
            state.show(id)
        } label: {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(isChosen ? Look.chosen : .clear, in: RoundedRectangle(cornerRadius: Look.inner))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

extension Sitting {
    /// Planned and studied in words. The plan is only there when it is known.
    var amount: String { Report.duration(goal == nil ? studied : studied - extra) + (goal.map { " of \(Report.duration($0.seconds))" } ?? "") + (extra >= 60 ? ", \(Report.duration(extra)) extra" : "") }

    var verdict: (text: String, icon: String)? {
        switch result {
        case .full: return ("All of the plan", "checkmark.circle.fill")
        case .finishedEarly: return ("Finished early", "checkmark.circle.fill")
        case .short: return ("Stopped midway", "circle.lefthalf.filled")
        case .open: return ("Going on now", "timer")
        case .unknown: return nil
        }
    }

    var hours: String { sessions.isEmpty ? PlanView.time(start) : "\(PlanView.time(start)) – \(PlanView.time(studyEnd))" }
}

/// How much of the plan was studied.
struct PlanBar: View {
    let sitting: Sitting
    var height = 3.0

    var body: some View {
        if let goal = sitting.goal, goal.seconds > 0 {
            GeometryReader { space in
                ZStack(alignment: .leading) {
                    let parts = sitting.parts, width = space.size.width
                    Capsule().fill(.white.opacity(0.13))
                    Capsule().fill(StatsView.Mark.study).frame(width: max(height, width * parts.plan - (sitting.extra > 0 ? 1 : 0)))
                    if sitting.extra > 0 {
                        let from = width * parts.plan + 1
                        Capsule().fill(StatsView.Mark.extra).frame(width: max(height, width * parts.all - from)).offset(x: min(from, width - height))
                    }
                }
            }
            .frame(height: height)
            .accessibilityHidden(true)
        }
    }
}

private struct SittingRow: View {
    let sitting: Sitting

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(sitting.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))).font(.system(size: 13, weight: .medium)).lineLimit(1).fixedSize()
                Spacer(minLength: 4)
                Text(sitting.hours).font(.system(size: 11)).foregroundStyle(Look.second).lineLimit(1).minimumScaleFactor(0.85)
            }
            if !sitting.sessions.isEmpty { PlanBar(sitting: sitting) }
            HStack(spacing: 10) {
                Text(sitting.sessions.isEmpty ? "Only notes" : sitting.amount).lineLimit(1).minimumScaleFactor(0.85)
                Spacer()
                if !sitting.notes.isEmpty { Label("\(sitting.notes.count)", systemImage: "square.and.pencil").accessibilityLabel("\(sitting.notes.count) notes") }
                if !sitting.phone.isEmpty { Label { Text("\(sitting.phone.count)") } icon: { PhoneIcon(size: 11) }.foregroundStyle(StatsView.Mark.phone).accessibilityLabel("Phone, \(sitting.phone.count)") }
            }
            .labelStyle(Tight())
            .font(.system(size: 11)).foregroundStyle(Look.second)
        }
        .monospacedDigit()
    }
}

// MARK: One stretch of studying

private struct SittingView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var state: StatsState
    let sitting: Sitting
    let export: ([Sitting], Report) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(sitting.start.formatted(.dateTime.weekday(.wide).day().month(.wide))).font(.system(size: 22, weight: .semibold))
                    Text(sitting.hours).font(.system(size: 13)).foregroundStyle(Look.second).monospacedDigit()
                }
                Spacer()
                Button(state.copied ? "Copied" : "Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(Report().text(sitting), forType: .string)
                    state.copied = true
                }
                Button("Export…") { export([sitting], Report()) }
            }
            .buttonStyle(SoftButton())
            if !sitting.sessions.isEmpty { summary }
            VStack(alignment: .leading, spacing: 8) {
                let chapters = sitting.chapters
                ForEach(chapters.indices, id: \.self) { i in ChapterView(model: model, state: state, chapter: chapters[i]) }
            }
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 10) {
            // In a narrow window the extra time goes under the plan.
            ViewThatFits(in: .horizontal) {
                headline(extraBeside: true)
                VStack(alignment: .leading, spacing: 6) {
                    headline(extraBeside: false)
                    extra
                }
            }
            .lineLimit(1)
            .monospacedDigit()
            if let goal = sitting.goal, goal.seconds > 0 { FineBar(done: sitting.parts.plan, more: sitting.parts.all) }
            if let goal = sitting.goal, !sitting.isRunning, sitting.studied < goal.seconds - 60 {
                HStack(spacing: 8) {
                    Text("Did you finish the plan?").foregroundStyle(Look.onPicture)
                    choice("Yes, early", sitting.result == .finishedEarly) { model.mark(sitting, reached: true) }
                    choice("Not this time", sitting.result == .short) { model.mark(sitting, reached: false) }
                }
                .font(.system(size: 12))
            }
        }
        .modifier(PlaceCard(model: model))
    }

    private func headline(extraBeside: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(Report.duration(sitting.studied)).font(.system(size: 26, weight: .semibold))
            if let goal = sitting.goal { Text("of \(Report.duration(goal.seconds)) planned").font(.system(size: 14)).foregroundStyle(Look.onPicture) }
            if extraBeside { extra.padding(.leading, 6) }
            Spacer(minLength: 8)
            if let verdict = sitting.verdict { Label(verdict.text, systemImage: verdict.icon).font(.system(size: 13, weight: .medium)) }
        }
    }

    @ViewBuilder private var extra: some View {
        if sitting.extra >= 60 {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Circle().fill(StatsView.Mark.extra).frame(width: 7, height: 7).alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1.5 }
                Text("\(Report.duration(sitting.extra)) extra").font(.system(size: 14)).foregroundStyle(Look.onPicture)
            }
        }
    }

    private func choice(_ name: String, _ isChosen: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(name).fontWeight(isChosen ? .semibold : .regular)
                .padding(.horizontal, 10).frame(height: 26)
                .background(.white.opacity(isChosen ? 0.24 : 0.09), in: RoundedRectangle(cornerRadius: Look.inner - 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// A session or a break, with what happened in it. The color at the side tells which it is.
private struct ChapterView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var state: StatsState
    let chapter: Chapter

    var body: some View {
        let isSession = chapter.studied > 0
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: isSession ? 13 : 11, weight: .semibold)).foregroundStyle(color).frame(width: 20)
                Text(title).font(.system(size: isSession ? 15 : 13, weight: isSession ? .semibold : .medium))
                Text(PlanView.time(chapter.start) + (chapter.end.timeIntervalSince(chapter.start) < 60 ? "" : " – " + PlanView.time(chapter.end)))
                    .font(.system(size: 12)).foregroundStyle(Look.second)
                Spacer(minLength: 0)
                if case .rest(let rest) = chapter.kind, rest.late > History.tolerance {
                    HStack(spacing: 5) {
                        Circle().fill(StatsView.Mark.late).frame(width: 7, height: 7)
                        Text("\(Report.duration(rest.late)) late")
                    }
                    .font(.system(size: 12)).foregroundStyle(Look.second)
                }
                if let length { Text(length).font(.system(size: isSession ? 15 : 13, weight: .medium)) }
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            ForEach(chapter.events.indices, id: \.self) { row(chapter.events[$0]) }
        }
        .monospacedDigit()
        .padding(.vertical, isSession ? 14 : 9).padding(.leading, 16).padding(.trailing, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isSession ? Color.white.opacity(0.07) : .clear, in: RoundedRectangle(cornerRadius: Look.inner))
        .overlay(alignment: .leading) { Capsule().fill(color).frame(width: 2).padding(.vertical, isSession ? 10 : 7).padding(.leading, 6) }
    }

    private var title: String {
        switch chapter.kind {
        case .session: return chapter.name ?? "Session"
        case .extra: return "Extra time"
        case .rest, .resting: return "Break"
        case .outside: return "Not studying"
        }
    }

    private var length: String? {
        switch chapter.kind {
        case .session, .extra: return Report.duration(chapter.studied)
        case .rest(let rest): return Report.duration(rest.taken)
        default: return nil
        }
    }

    private var icon: String {
        switch chapter.kind {
        case .session: return "book"
        case .extra: return "plus"
        case .rest, .resting: return "cup.and.saucer"
        case .outside: return "moon"
        }
    }

    private var color: Color {
        switch chapter.kind {
        case .session: return StatsView.Mark.study
        case .extra: return StatsView.Mark.extra
        case .rest, .resting: return StatsView.Mark.planned
        case .outside: return .gray
        }
    }

    private func row(_ event: Chapter.Event) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(PlanView.time(event.at)).font(.system(size: 12)).foregroundStyle(Look.second)
                .frame(width: 40, alignment: .trailing).padding(.top, 3.5)
            switch event.kind {
            case .phone:
                badge(PhoneIcon.name, StatsView.Mark.phone)
                line("Touched my phone")
            case .rest(let rest):
                badge("cup.and.saucer", StatsView.Mark.chosen)
                line("Break I chose, \(Report.duration(rest.taken))", rest.late > History.tolerance ? "\(Report.duration(rest.late)) late" : nil)
            case .note(let note):
                badge("pencil", .secondary)
                Text(note.text).font(.system(size: 14)).textSelection(.enabled)
                    // Lines of Hebrew begin at the right.
                    .multilineTextAlignment(note.text.isRightToLeft ? .trailing : .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
                Spacer(minLength: 0)
                delete(note)
            }
        }
        .padding(.leading, 28)
    }

    /// Soft, so that it says what it is without shouting.
    private func badge(_ icon: String, _ color: Color) -> some View {
        Group {
            if icon == PhoneIcon.name { PhoneIcon(size: 12.5) } else { Image(systemName: icon).font(.system(size: 11, weight: .semibold)) }
        }
        .foregroundStyle(color)
        .frame(width: 22, height: 22).background(color.opacity(0.17), in: RoundedRectangle(cornerRadius: 7))
        .accessibilityHidden(true)
    }

    private func line(_ text: String, _ more: String? = nil) -> some View {
        HStack(spacing: 8) {
            Text(text).font(.system(size: 13))
            if let more { Text(more).font(.system(size: 12)).foregroundStyle(Look.second) }
        }
        .padding(.top, 3)
    }

    private func delete(_ note: Note) -> some View {
        let asks = state.deleting == note.id
        return Button {
            if asks { model.delete(note) } else { state.deleting = note.id }
        } label: {
            Group {
                if asks { Text("Delete?").foregroundStyle(.red) } else { Image(systemName: "xmark").foregroundStyle(.tertiary) }
            }
            .padding(5).contentShape(Rectangle())
        }
        .buttonStyle(.plain).font(.system(size: 11))
        .accessibilityLabel(asks ? "Delete for good" : "Delete the note")
    }
}

extension String {
    /// Goes by the first letter, like the system does.
    var isRightToLeft: Bool {
        for letter in unicodeScalars where letter.properties.isAlphabetic {
            return (0x0590...0x08FF).contains(letter.value) || (0xFB1D...0xFEFC).contains(letter.value)
        }
        return false
    }
}

// MARK: Export

/// Which days to take along: a shortcut, and then any day can be added or left out.
struct ExportView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var state: StatsState
    let sittings: [Sitting]
    let export: ([Sitting], Report) -> Void

    static func days(_ sittings: [Sitting]) -> [Date] {
        Set(sittings.map { Calendar.current.startOfDay(for: $0.start) }).sorted()
    }

    var body: some View {
        let byDay = Dictionary(grouping: sittings) { Calendar.current.startOfDay(for: $0.start) }
        let days = byDay.keys.sorted()
        let chosen = sittings.filter { state.days.contains(Calendar.current.startOfDay(for: $0.start)) && (!state.onlyNotes || !$0.notes.isEmpty) }
        let report = Report(onlyNotes: state.onlyNotes)
        VStack(alignment: .leading, spacing: 14) {
            Text("Export").font(.system(size: 22, weight: .semibold))
            HStack(spacing: 8) {
                ForEach(ExportRange.allCases, id: \.self) { range in
                    chip(Self.name(range), state.range == range) {
                        (state.range, state.days, state.copied) = (range, range.days(from: days, now: model.now), false)
                    }
                }
            }
            // Over the list, so the buttons are there however long it gets.
            Toggle("Only the notes", isOn: Binding(get: { state.onlyNotes }, set: { (state.onlyNotes, state.copied) = ($0, false) }))
                .toggleStyle(SmallSwitch())
                .frame(maxWidth: 190)
            HStack(spacing: 10) {
                Text(Self.summary(chosen)).foregroundStyle(Look.second)
                Spacer()
                Button(state.copied ? "Copied" : "Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(report.text(chosen), forType: .string)
                    state.copied = true
                }
                Button("Save as a file…") { export(chosen, report) }.keyboardShortcut(.defaultAction)
                    .buttonStyle(SoftButton(accent: Glow.of(model.place, model.pictures, light: model.journey.light).accent))
            }
            .buttonStyle(SoftButton())
            .disabled(chosen.isEmpty)
            LazyVStack(spacing: 0) {
                ForEach(days.reversed(), id: \.self) { day in
                    row(day, byDay[day] ?? [])
                    if day != days.first { Rectangle().fill(.white.opacity(0.06)).frame(height: 1).padding(.leading, 40) }
                }
            }
            .background(Look.quiet, in: RoundedRectangle(cornerRadius: Look.inner))
        }
        .font(.system(size: 13))
        .monospacedDigit()
    }

    private static func name(_ range: ExportRange) -> String {
        switch range {
        case .week: return "Last week"
        case .twoWeeks: return "2 weeks"
        case .month: return "Month"
        case .everything: return "Everything"
        }
    }

    private static func summary(_ sittings: [Sitting]) -> String {
        guard !sittings.isEmpty else { return "Nothing chosen" }
        let days = days(sittings).count, notes = sittings.reduce(0) { $0 + $1.notes.count }
        return "\(days) day\(days == 1 ? "" : "s"), \(Report.duration(sittings.reduce(0) { $0 + $1.studied })), \(notes) note\(notes == 1 ? "" : "s")"
    }

    private func chip(_ name: String, _ isChosen: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(name).font(.system(size: 12, weight: isChosen ? .semibold : .regular)).lineLimit(1)
                .padding(.horizontal, 12).frame(height: 28)
                .background(.white.opacity(isChosen ? 0.24 : 0.09), in: RoundedRectangle(cornerRadius: Look.inner - 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func row(_ day: Date, _ sittings: [Sitting]) -> some View {
        let isChosen = state.days.contains(day)
        let notes = sittings.reduce(0) { $0 + $1.notes.count }, phone = sittings.reduce(0) { $0 + $1.phone.count }
        return Button {
            state.days.formSymmetricDifference([day])
            (state.range, state.copied) = (nil, false)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle").font(.system(size: 16))
                    .foregroundStyle(isChosen ? AnyShapeStyle(.white) : AnyShapeStyle(.tertiary))
                Text(day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year()))
                Spacer()
                if notes > 0 { Label("\(notes)", systemImage: "square.and.pencil").foregroundStyle(Look.second) }
                if phone > 0 { Label { Text("\(phone)") } icon: { PhoneIcon(size: 13) }.foregroundStyle(StatsView.Mark.phone) }
                Text(Report.duration(sittings.reduce(0) { $0 + $1.studied })).frame(width: 60, alignment: .trailing)
            }
            .labelStyle(Tight())
            .font(.system(size: 13))
            .padding(.horizontal, 12).padding(.vertical, 9)
            .opacity(state.onlyNotes && notes == 0 ? 0.4 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

/// An icon close to its number.
struct Tight: LabelStyle {
    func makeBody(configuration: Configuration) -> some View { HStack(spacing: 3) { configuration.icon; configuration.title } }
}

// MARK: The last seven days

private struct WeekView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var state: StatsState
    let sittings: [Sitting]

    var body: some View {
        let history = model.history
        let days = history.lastDays(7, now: model.now)
        let summary = history.breakSummary(days: 7, now: model.now), extra = days.reduce(0) { $0 + history.extra(on: $1) }
        let streak = history.streak(now: model.now)
        let week = sittings.filter { $0.start >= days[0] && $0.goal != nil && !$0.isRunning }
        let kept = week.filter { $0.result == .full || $0.result == .finishedEarly }.count
        let phone = days.reduce(0) { $0 + history.phone(on: $1).count }, notes = days.reduce(0) { $0 + history.notes(on: $1).count }
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 26) {
            Text("Last 7 days").font(.system(size: 20, weight: .semibold))
            HStack(spacing: 10) {
                tile("Studied", Report.duration(days.reduce(0) { $0 + history.total(on: $1) }))
                tile("Plans done", week.isEmpty ? "–" : "\(kept) of \(week.count)")
                tile("Phone", "\(phone)")
                tile("Streak", "\(streak) \(streak == 1 ? "day" : "days")")
            }
            }
            .modifier(PlaceCard(model: model))
            WeekStrips(pointer: state.pointer, state: state, history: history, days: days, sittings: sittings)
            let studied = HStack(spacing: 16) {
                key("Study") { swatch(StatsView.Mark.study, StripLook.bar) }
                if extra >= 60 { key("Extra time", Report.duration(extra)) { swatch(StatsView.Mark.extra, StripLook.bar) } }
            }
            let first = HStack(spacing: 16) {
                key("Breaks by the plan", summary.planned) { swatch(StatsView.Mark.planned, StripLook.rest) }
                key("Breaks I chose", summary.chosen) { swatch(StatsView.Mark.chosen, StripLook.rest) }
            }
            let second = HStack(spacing: 16) {
                key("Late", summary.returned - summary.onTime) { Circle().fill(StatsView.Mark.late).frame(width: StripLook.dot, height: StripLook.dot) }
                    .help(summary.late < 60 ? "Always back on time" : "\(Report.duration(summary.late)) together")
                key("Phone", phone) { Circle().fill(StatsView.Mark.phone).frame(width: StripLook.small, height: StripLook.small) }
                key("Notes", notes) { Circle().fill(.secondary).frame(width: StripLook.small, height: StripLook.small) }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { studied; first; second }
                VStack(alignment: .leading, spacing: 9) { HStack(spacing: 16) { studied; first }; second }
                VStack(alignment: .leading, spacing: 9) { studied; first; second }
            }
            .font(.system(size: 12))
        }
        .monospacedDigit()
    }

    private func tile(_ name: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value).font(.system(size: 20, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
            Text(name).font(.system(size: 11)).foregroundStyle(Look.onPicture)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func swatch(_ color: Color, _ height: Double) -> some View {
        HStack(spacing: 1) { ForEach(0..<4, id: \.self) { _ in Capsule().fill(color).frame(width: 2, height: height) } }
    }

    private func key<Sign: View>(_ name: String, _ count: Int, @ViewBuilder sign: () -> Sign) -> some View { key(name, "\(count)", sign: sign) }

    private func key<Sign: View>(_ name: String, _ count: String? = nil, @ViewBuilder sign: () -> Sign) -> some View {
        HStack(spacing: 6) {
            sign()
            Text(name)
            if let count { Text(count).fontWeight(.semibold) }
        }
        .lineLimit(1).fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// The sizes of the marks on a day, the same in the strips and in the key under them.
enum StripLook {
    static let bar = 12.0, rest = 5.0, dot = 7.0, small = 5.0, row = 34.0
    /// The phone has its line over the bars and the notes have theirs under them, so they never meet.
    static let lane = 8.0
    static let height = 2 * lane + bar, middle = lane + bar / 2
    static let phone = lane - 1.5 - small / 2, note = lane + bar + 1.5 + small / 2
}

/// One line for each day. The bars are the time and a red dot is a late return. Small dots over them are the phone, and under them the notes.
private struct WeekStrips: View {
    /// Only told where the mouse is. The words next to it follow it, and the days stay as they are drawn.
    let pointer: Pointer
    let state: StatsState
    let history: History
    let days: [Date]
    let sittings: [Sitting]

    private static let name = 50.0, total = 62.0

    var body: some View {
        let spans = days.map { history.spans(on: $0) }
        let phone = days.map { history.phone(on: $0) }, notes = days.map { history.notes(on: $0) }
        // The same hours for every day, just wide enough for what happened.
        // In small steps. As one long line it takes the compiler a second, and older ones may give up.
        let hours: [Double] = days.indices.flatMap { (i: Int) -> [Double] in
            var moments: [Date] = spans[i].flatMap { [$0.start, $0.end] }
            moments += phone[i].map(\.at)
            moments += notes[i].map(\.moment.at)
            return moments.map { $0.timeIntervalSince(days[i]) / 3600 }
        }
        let first = min(9, (hours.min() ?? 9).rounded(.down)), last = max(18, (hours.max() ?? 18).rounded(.up))
        func marks(_ i: Int, _ width: Double) -> DayMarks {
            DayMarks(day: days[i], spans: spans[i], phone: phone[i].sorted { $0.at < $1.at }, notes: notes[i].sorted { $0.moment.at < $1.moment.at },
                     first: first, last: last, width: width)
        }
        return VStack(spacing: 0) {
            ForEach(days.indices, id: \.self) { i in
                let there = sittings.last { history.calendar.isDate($0.start, inSameDayAs: days[i]) }
                Button { if let there { state.show(there.id) } } label: {
                    HStack(spacing: 0) {
                        Text(days[i].formatted(.dateTime.weekday(.abbreviated).day()))
                            .font(.system(size: 12)).foregroundStyle(there == nil ? .tertiary : .secondary)
                            .frame(width: Self.name, alignment: .leading)
                        GeometryReader { space in
                            strip(i, marks(i, space.size.width))
                        }
                        .frame(height: StripLook.height)
                        Text(spans[i].isEmpty ? "" : Report.duration(history.total(on: days[i])))
                            .font(.system(size: 12, weight: .medium)).lineLimit(1)
                            .frame(width: Self.total, alignment: .trailing)
                    }
                    .frame(height: StripLook.row, alignment: .center)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(there == nil)
                .accessibilityLabel(describe(days[i], spans[i], phone: phone[i].count, notes: notes[i].count))
            }
            HStack {
                Text(hour(first))
                Spacer()
                Text(hour(last))
            }
            .font(.system(size: 11)).foregroundStyle(Look.second)
            .padding(.leading, Self.name).padding(.trailing, Self.total)
        }
        // Over all the days. Inside one of them it would take the mouse away from it, and flicker.
        .overlay(alignment: .topLeading) {
            GeometryReader { space in
                let width = space.size.width - Self.name - Self.total
                if width > 0 {
                    let all = days.indices.map { marks($0, width) }
                    WeekTip(pointer: pointer, days: all, width: width).offset(x: Self.name)
                }
            }
            .allowsHitTesting(false)
        }
        .zIndex(1)
    }

    private func hour(_ hours: Double) -> String { PlanView.time(days[days.count - 1].addingTimeInterval(hours * 3600)) }

    private func strip(_ i: Int, _ marks: DayMarks) -> some View {
        let middle = StripLook.middle
        return Canvas { context, size in
            context.fill(Path(CGRect(x: 0, y: middle - 0.5, width: size.width, height: 1)), with: .color(.white.opacity(0.09)))
            for bar in marks.bars {
                let height = bar.kind == .study || bar.kind == .extra ? StripLook.bar : StripLook.rest
                // Fine lines on one grid for all the days, so equal hours look equal. Something very short still gets one.
                var lines = stride(from: (bar.x / 3).rounded(.up) * 3, through: bar.x + bar.width - 1.5, by: 3).map { $0 }
                if lines.count < 2 { lines = bar.width < 4 ? [bar.x] : [bar.x, bar.x + 3] }
                var path = Path()
                for x in lines { path.addRoundedRect(in: CGRect(x: x, y: middle - height / 2, width: 2, height: height), cornerSize: CGSize(width: 1, height: 1)) }
                context.fill(path, with: .color(StatsView.Mark.of(bar.kind)))
            }
            // Always the same size: that it was late is what counts. The minutes appear under the mouse.
            for late in marks.late {
                func dot(_ r: Double) -> Path { Path(ellipseIn: CGRect(x: late.x - r, y: middle - r, width: 2 * r, height: 2 * r)) }
                context.fill(dot(StripLook.dot / 2 + 1.5), with: .color(Color(nsColor: Look.graphiteTop)))
                context.fill(dot(StripLook.dot / 2), with: .color(StatsView.Mark.late))
            }
            for (dots, y, color) in [(marks.phoneDots, StripLook.phone, StatsView.Mark.phone), (marks.noteDots, StripLook.note, Color.secondary)] {
                for dot in dots {
                    let r = StripLook.small / 2
                    context.fill(Path(roundedRect: CGRect(x: dot.from - r, y: y - r, width: dot.to - dot.from + 2 * r, height: 2 * r), cornerRadius: r), with: .color(color))
                }
            }
        }
        // A little more than what is drawn, so the mouse does not have to be exact.
        .contentShape(Rectangle().inset(by: -5))
        .onContinuousHover { phase in
            switch phase {
            case .active(let point): pointer.place = .init(day: i, x: point.x, y: point.y)
            case .ended: if pointer.place?.day == i { pointer.place = nil }
            }
        }
    }

    private func describe(_ day: Date, _ spans: [History.Span], phone: Int, notes: Int) -> String {
        let name = day.formatted(.dateTime.weekday(.wide))
        if spans.isEmpty && notes == 0 { return "\(name): nothing" }
        return ([name] + spans.map(DayMarks.words) + (phone > 0 ? ["Phone: \(phone)"] : []) + (notes > 0 ? ["Notes: \(notes)"] : [])).joined(separator: "\n")
    }
}

/// Where everything of one day is drawn, and what it says when the mouse is there.
struct DayMarks {
    struct Bar { var x: Double, width: Double, kind: History.Span.Kind, text: String }
    struct Late { var x: Double, text: String }

    let width: Double
    private(set) var bars: [Bar] = []
    private(set) var late: [Late] = []
    let phoneDots: [DayStrip.Mark], noteDots: [DayStrip.Mark]
    private let phone: [Moment], notes: [Note]

    init(day: Date, spans: [History.Span], phone: [Moment], notes: [Note], first: Double, last: Double, width: Double) {
        func x(_ date: Date) -> Double { (date.timeIntervalSince(day) / 3600 - first) / (last - first) * width }
        self.width = width
        (self.phone, self.notes) = (phone, notes)
        for span in spans {
            let from = x(span.start), to = x(span.end)
            if span.kind == .late {
                // The break simply went on. The dot says that it was too long.
                if let i = bars.indices.last { bars[i].width = max(bars[i].width, to - bars[i].x - 1) }
                late.append(Late(x: to, text: Self.words(span)))
            } else {
                bars.append(Bar(x: from, width: max(2, to - from - 1), kind: span.kind, text: Self.words(span)))
            }
        }
        phoneDots = DayStrip.marks(phone.map { x($0.at) }, width: width, dot: StripLook.small)
        noteDots = DayStrip.marks(notes.map { x($0.moment.at) }, width: width, dot: StripLook.small)
    }

    static func words(_ span: History.Span) -> String {
        let length = Report.duration(span.end.timeIntervalSince(span.start))
        switch span.kind {
        case .late: return "\(length) late, back at \(PlanView.time(span.end))"
        case .study: return "\(PlanView.time(span.start)) – \(PlanView.time(span.end))  Studied \(length)\(span.early.map { ", finished \(Report.duration($0)) early" } ?? "")"
        case .extra: return "\(PlanView.time(span.start)) – \(PlanView.time(span.end))  Extra time, \(length)"
        case .planned: return "\(PlanView.time(span.start))  Break, \(length)"
        case .chosen: return "\(PlanView.time(span.start))  Break I chose, \(length)"
        }
    }

    /// The nearest dot wins when the mouse is close to it, and else the bar.
    func text(at x: Double, _ y: Double) -> String? {
        func nearest(_ dots: [DayStrip.Mark], _ line: Double) -> (mark: DayStrip.Mark, away: Double)? {
            dots.map { ($0, hypot(max(0, $0.from - x, x - $0.to), y - line)) }.min { $0.1 < $1.1 }.flatMap { $0.1 <= 7 ? $0 : nil }
        }
        let touch = nearest(phoneDots, StripLook.phone), note = nearest(noteDots, StripLook.note)
        if let touch, y < StripLook.middle - 1, touch.away <= note?.away ?? .infinity {
            return "Phone  " + touch.mark.items.map { PlanView.time(phone[$0].at) }.joined(separator: ", ")
        }
        if let note, y > StripLook.middle + 1 {
            return note.mark.items.map { "\(PlanView.time(notes[$0].moment.at))  \(notes[$0].text)" }.joined(separator: "\n")
        }
        // The dot is small, so it gives way to nothing.
        if let near = late.min(by: { abs($0.x - x) < abs($1.x - x) }), abs(near.x - x) <= 7 { return near.text }
        return bars.first { $0.x - 1 <= x && x <= $0.x + $0.width + 1 }?.text
    }
}

/// The words of what the mouse is on, over all the days.
private struct WeekTip: View {
    @ObservedObject var pointer: Pointer
    let days: [DayMarks]
    let width: Double

    var body: some View {
        if let place = pointer.place, days.indices.contains(place.day), let text = days[place.day].text(at: place.x, place.y) {
            Tip(text: text, x: place.x, width: width)
                .offset(y: Double(place.day) * StripLook.row + (StripLook.row + StripLook.height) / 2 + 3)
        }
    }
}

/// Words next to the mouse, at once and inside the strip.
private struct Tip: View {
    let text: String
    let x: Double, width: Double

    var body: some View {
        let size = Self.size(text, within: min(300, width))
        Text(text)
            .font(.system(size: 11.5)).lineLimit(5).multilineTextAlignment(.leading)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .padding(.horizontal, 9).padding(.vertical, 6)
            .background(.black.opacity(0.92), in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.white.opacity(0.1)))
            .shadow(color: .black.opacity(0.25), radius: 5, y: 2)
            .offset(x: min(max(0, x - size.width / 2 - 9), max(0, width - size.width - 18)))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private static func size(_ text: String, within width: Double) -> CGSize {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        let box = (text as NSString).boundingRect(with: NSSize(width: width - 18, height: 1000), options: [.usesLineFragmentOrigin], attributes: [.font: font])
        return CGSize(width: ceil(box.width) + 6, height: min(ceil(box.height), 5 * 15) + 1)
    }
}

// MARK: The window

@MainActor
final class StatsWindow: NSObject, NSWindowDelegate {
    private let model: AppModel
    private let state = StatsState()
    private var window: NSWindow?

    init(model: AppModel) { self.model = model }

    func show() {
        if window == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 980, height: 660),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            window.title = "Statistics"
            window.appearance = NSAppearance(named: .darkAqua)
            window.titlebarAppearsTransparent = true
            window.backgroundColor = Look.graphiteTop
            window.delegate = self
            window.isReleasedWhenClosed = false
            window.contentMinSize = StatsView.smallest
            window.collectionBehavior = [.fullScreenPrimary, .moveToActiveSpace]
            let view = NSHostingView(rootView: StatsView(model: model, state: state) { [weak self] in self?.export($0, $1) })
            view.sizingOptions = []
            window.contentView = view
            window.center()
            window.setFrameAutosaveName("Statistics")
            self.window = window
        }
        model.refresh()
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    // The large view may be pinned in front of everything. While this window is used, it is there too.
    func windowDidBecomeKey(_ notification: Notification) { window?.level = .floating }
    func windowDidResignKey(_ notification: Notification) { if window?.attachedSheet == nil { window?.level = .normal } }

    func windowWillClose(_ notification: Notification) {
        window?.contentView = nil
        window = nil
        state.show(nil)
        (state.days, state.range, state.onlyNotes) = ([], nil, false)
    }

    private func export(_ sittings: [Sitting], _ report: Report) {
        guard let window, let first = sittings.first, let last = sittings.last else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        let days = [first.start, last.start].map { date -> String in
            let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
            return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
        }
        panel.nameFieldStringValue = "\(report.onlyNotes ? "Study notes" : "Study") \(days[0] == days[1] ? days[0] : days[0] + " to " + days[1]).txt"
        panel.beginSheetModal(for: window) { answer in
            guard answer == .OK, let file = panel.url else { return }
            do { try report.text(sittings).write(to: file, atomically: true, encoding: .utf8) } catch { NSAlert(error: error).runModal() }
        }
    }
}
