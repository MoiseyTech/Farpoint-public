import SwiftUI

/// The clock times of every session and break ahead: a strip to see the day at a glance, and the hours under it.
struct PlanView: View {
    @ObservedObject var model: AppModel
    var accent = Color.white

    var body: some View {
        // The hours move along with the clock while the window stays open.
        TimelineView(.everyMinute) { _ in
            let plan = model.plan
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(title).foregroundStyle(Look.second)
                    Spacer()
                    Text("done at \(Self.time(plan.end))").fontWeight(.semibold)
                }
                .font(.system(size: 11))
                strip(plan)
                Grid(alignment: .leading, horizontalSpacing: 7, verticalSpacing: 4) {
                    ForEach(plan.blocks.indices, id: \.self) { row(plan.blocks[$0]) }
                }
                if plan.rest > 0 {
                    Text("\(MainView.duration(plan.study)) of study, \(MainView.duration(plan.rest)) of breaks")
                        .font(.system(size: 10)).foregroundStyle(Look.second)
                }
            }
            .monospacedDigit()
            .padding(10)
            .background(Look.card, in: RoundedRectangle(cornerRadius: Look.inner))
        }
    }

    private var title: String {
        switch model.clock.phase {
        case .onBreak: return "After this break"
        default: return "If you start now"
        }
    }

    private func strip(_ plan: Plan) -> some View {
        Canvas { context, size in
            let whole = plan.end.timeIntervalSince(plan.start)
            // Every thin bar is the same slice of the time ahead. Study is tall, a break is low.
            let count = Int(size.width / 4)
            for n in 0..<count {
                let at = plan.start + (Double(n) + 0.5) / Double(count) * whole
                let isBreak = plan.blocks.last { $0.start <= at }?.session == nil
                let height = isBreak ? size.height * 0.28 : size.height
                context.fill(Path(roundedRect: CGRect(x: Double(n) * 4, y: (size.height - height) / 2, width: 2, height: height), cornerRadius: 1),
                             with: .color(isBreak ? .white.opacity(0.45) : accent))
            }
        }
        .frame(height: 16)
        .accessibilityHidden(true)
    }

    private func row(_ block: Plan.Block) -> some View {
        let isBreak = block.session == nil
        return GridRow {
            RoundedRectangle(cornerRadius: 2)
                .fill(isBreak ? .white.opacity(0.45) : accent)
                .frame(width: 2, height: isBreak ? 5 : 11)
                .gridColumnAlignment(.center)
            Text(block.session.map { "Session \($0)" } ?? "Break")
            Text("\(Self.time(block.start)) – \(Self.time(block.end))")
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.system(size: isBreak ? 11 : 12, weight: isBreak ? .regular : .medium))
        .foregroundStyle(isBreak ? Look.second : .white)
        .accessibilityElement(children: .combine)
    }

    static func time(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }
}
