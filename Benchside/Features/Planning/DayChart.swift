import SwiftUI

/// The day drawn as one bar for each protocol, all on the same clock. Filled is hands-on and open is
/// waiting, so color is not needed to tell them apart. The list under it says the same in words.
struct DayChart: View {
    let day: DayBook.Day
    let prep: PrepPlanner.Plan
    @ScaledMetric(relativeTo: .caption) private var labelHeight = 18
    private let laneHeight: CGFloat = 26

    var body: some View {
        let rows = day.rows.filter { !$0.placed.isEmpty }
        VStack(alignment: .leading, spacing: 12) {
            Canvas { context, size in draw(rows, in: size, &context) }
                .frame(height: labelHeight + 8 + CGFloat(rows.count) * (laneHeight + labelHeight + 10))
                .accessibilityElement()
                .accessibilityLabel(Copy.text("plan.chart"))
            Text(Copy.text("plan.legend")).font(.footnote).foregroundStyle(Look.faintInk)
            if hasMeetings { Text(Copy.text("calendar.plan.legend")).font(.footnote).foregroundStyle(Look.faintInk) }
            if !prep.groups.isEmpty { Text(Copy.text("prep.legend")).font(.footnote).foregroundStyle(Look.faintInk) }
        }
        .sketchCard()
        // Larger names would cover the bars. The list below grows with every size.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func draw(_ rows: [DayBook.Row], in size: CGSize, _ context: inout GraphicsContext) {
        let length = CGFloat(max(day.plan.end, 60))
        func x(_ seconds: Int) -> CGFloat { min(CGFloat(seconds) / length, 1) * size.width }

        if let lunch = day.plan.lunch, lunch.lowerBound < day.plan.end {
            let band = CGRect(x: x(lunch.lowerBound), y: labelHeight, width: x(lunch.upperBound) - x(lunch.lowerBound), height: size.height)
            context.fill(Path(band), with: .color(Look.highlighter.opacity(0.45)))
        }
        draw(day.shownMeetings, in: size, top: labelHeight, &context, x: x)
        for tick in hours(room: size.width) {
            let at = x(Int(tick.timeIntervalSince(day.start)))
            var line = Path()
            line.move(to: CGPoint(x: at, y: labelHeight))
            line.addLine(to: CGPoint(x: at, y: size.height))
            context.stroke(line, with: .color(Look.ink.opacity(0.18)), lineWidth: 1)
            let words = Text(tick.formatted(.dateTime.hour())).font(.caption).foregroundStyle(Look.faintInk)
            context.draw(words, at: CGPoint(x: at + 3, y: 0), anchor: .topLeading)
        }
        for (index, row) in rows.enumerated() {
            let top = labelHeight + 8 + CGFloat(index) * (laneHeight + labelHeight + 10)
            context.draw(
                Text(row.name).font(.caption.weight(.semibold)).foregroundStyle(Look.ink),
                in: CGRect(x: 0, y: top, width: size.width, height: labelHeight))
            let lane = top + labelHeight
            if let first = row.placed.first, let last = row.placed.last {
                let whole = CGRect(x: x(first.start), y: lane, width: max(3, x(last.end) - x(first.start)), height: laneHeight)
                context.fill(Path(whole), with: .color(Look.card))
                for step in row.placed where step.block.isHandsOn && step.block.seconds > 0 {
                    // Never too thin to see.
                    let bar = CGRect(x: x(step.start), y: lane, width: max(3, x(step.end) - x(step.start)), height: laneHeight)
                    context.fill(Path(bar), with: .color(Look.accent))
                }
                context.stroke(Path(whole), with: .color(Look.ink), lineWidth: 2)
            }
            for item in prep.groups.flatMap(\.self) where item.need.job == row.id {
                let at = min(max(x(item.at), 6), size.width - 6)
                var flag = Path()
                flag.addLines([CGPoint(x: at - 6, y: lane - 9), CGPoint(x: at + 6, y: lane - 9), CGPoint(x: at, y: lane + 1)])
                flag.closeSubpath()
                context.fill(flag, with: .color(Look.highlighter))
                context.stroke(flag, with: .color(Look.ink), lineWidth: 1.5)
            }
        }
    }

    /// Whole hours, with some left out on a long day so the labels do not touch.
    private func hours(room: CGFloat) -> [Date] {
        let end = day.date(day.plan.end)
        let total = Double(day.plan.end) / 3600
        let step = [1, 2, 3, 6, 12, 24].first { Double(room) / max(total / Double($0), 1) > 52 } ?? 24
        var dates: [Date] = []
        Calendar.current.enumerateDates(
            startingAfter: day.start.addingTimeInterval(-1), matching: DateComponents(minute: 0, second: 0), matchingPolicy: .nextTime
        ) { date, _, stop in
            guard let date, date < end, dates.count < 200 else { stop = true; return }
            dates.append(date)
        }
        return dates.filter { Calendar.current.component(.hour, from: $0) % step == 0 }
    }
}
