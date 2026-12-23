import SwiftUI

/// The meetings the plan goes around. One tap leaves one out, and another puts it back.
struct PlanMeetings: View {
    let day: DayBook.Day
    @Environment(CalendarBook.self) private var calendar
    private let text = PlanText()

    var body: some View {
        let meetings = day.shownMeetings
        if calendar.isBlocked {
            // Without this, an empty plan would look like a free day.
            Text(Copy.text("calendar.plan.blocked")).foregroundStyle(Look.faintInk).sketchCard()
        } else if !meetings.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Copy.text("calendar.plan.title")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
                    Text(Copy.text("calendar.plan.detail")).font(.footnote).foregroundStyle(Look.faintInk)
                }
                ForEach(meetings) { meeting in
                    VStack(alignment: .leading, spacing: 8) {
                        row(meeting)
                        ForEach(Array(day.clashes(with: meeting).enumerated()), id: \.offset) { ProblemLabel(text: words($1)) }
                    }
                }
            }
            .sketchCard()
        }
    }

    private func row(_ meeting: PlanMeeting) -> some View {
        Button { calendar.setLeftOut(meeting, !meeting.isLeftOut) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Image(systemName: meeting.isLeftOut ? "circle" : "checkmark.circle.fill")
                    .font(.title2).foregroundStyle(Look.accent).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.text("plan.row.range", text.time(meeting.start, on: day.start), text.time(meeting.end, on: day.start)))
                        .font(Look.number(.headline)).monospacedDigit()
                    Text(meeting.title.nilIfBlank ?? Copy.text("calendar.untitled"))
                        .foregroundStyle(meeting.isLeftOut ? Look.faintInk : Look.ink)
                }
                .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Copy.text(meeting.isLeftOut ? "calendar.plan.out" : "calendar.plan.in"))
        .accessibilityHint(Copy.text(meeting.isLeftOut ? "calendar.plan.putBack" : "calendar.plan.leaveOut"))
        .sensoryFeedback(.selection, trigger: meeting.isLeftOut)
    }

    private func words(_ clash: DayPlanner.Clash) -> String {
        let name = day.rows.first { $0.id == clash.job }?.name ?? ""
        let key = switch clash.kind {
        case .handsOn: "calendar.clash.hands"
        case .waitEnds: "calendar.clash.ends"
        case .begins: "calendar.clash.begins"
        }
        return Copy.text(key, name, clash.step)
    }
}

extension DayChart {
    var hasMeetings: Bool { day.shownMeetings.contains { !$0.isLeftOut && $0.range(from: day.start).lowerBound < day.plan.end } }

    /// Stripes, so a meeting is not told from lunch by color alone.
    func draw(
        _ meetings: [PlanMeeting], in size: CGSize, top: CGFloat, _ context: inout GraphicsContext, x: (Int) -> CGFloat
    ) {
        for meeting in meetings where !meeting.isLeftOut {
            let range = meeting.range(from: day.start)
            guard range.lowerBound < day.plan.end else { continue }
            let left = max(0, x(range.lowerBound))
            let band = CGRect(x: left, y: top, width: max(3, x(range.upperBound) - left), height: size.height - top)
            var stripes = Path()
            for y in stride(from: band.minY - band.width, through: band.maxY, by: 9) {
                stripes.move(to: CGPoint(x: band.minX, y: y + band.width))
                stripes.addLine(to: CGPoint(x: band.maxX, y: y))
            }
            context.drawLayer { layer in
                layer.clip(to: Path(band))
                layer.stroke(stripes, with: .color(Look.faintInk.opacity(0.55)), lineWidth: 1.5)
            }
            context.stroke(Path(band), with: .color(Look.faintInk), lineWidth: 1)
        }
    }
}
