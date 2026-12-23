import SwiftUI

/// Where the person stopped, after a few days away. It shows nothing at all the rest of the time, so
/// it can stand at the top of a page. Works in a list and outside one.
struct CatchUpCard: View {
    @Environment(MyWeek.self) private var week
    @Environment(ProtocolDesk.self) private var desk
    @Environment(TimerBoard.self) private var board
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let catchUp = week.catchUp(runs: desk.everyRun, timers: board.timers) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    Text(Copy.text("week.catchUp.title")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    Button {
                        withAnimation(reduceMotion ? nil : .snappy) { week.putAway(catchUp) }
                    } label: {
                        Image(systemName: "xmark").font(.headline).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .tint(Look.accent)
                    .accessibilityLabel(Copy.text("week.catchUp.close"))
                }
                ForEach(CatchUpText(week: MyWeekText(mentor: week.mentor)).lines(catchUp), id: \.self) { Text($0) }
            }
            .monospacedDigit()
            .sketchCard()
            .foregroundStyle(Look.ink)
        }
    }
}

struct CatchUpText {
    var week = MyWeekText()

    func lines(_ catchUp: CatchUp) -> [String] {
        var lines: [String] = []
        if let session = catchUp.session {
            lines.append(Copy.text(session.isEnded ? "week.catchUp.session" : "week.catchUp.session.open", when(session)))
            if let last = session.entries.last { lines.append(Copy.text("week.catchUp.last", week.sessions.title(last.content))) }
        }
        lines += catchUp.runs.map { Copy.text("week.item.run", $0.name, RunText().place($0.run)) }
        lines += catchUp.timers.map { end in
            switch end {
            case .timer(_, let name, let ends?): Copy.text("week.catchUp.timer", TimerText().name(name), week.sessions.moment(ends))
            case .timer(_, let name, nil): "\(TimerText().name(name)): \(Copy.text("wrap.loose.waiting"))"
            }
        }
        if catchUp.toDos > 0 { lines.append(week.sessions.count("week.catchUp.toDos", catchUp.toDos)) }
        if catchUp.questions > 0 {
            lines.append(Copy.text(
                "week.catchUp.questions.\(catchUp.questions == 1 ? "one" : "other")", String(catchUp.questions), week.mentorName))
        }
        return lines
    }

    private func when(_ session: Session) -> String {
        let moment = week.sessions.moment(session.startedAt)
        return session.title.map { "\($0), \(moment)" } ?? moment
    }
}
