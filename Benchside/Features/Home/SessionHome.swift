import SwiftUI

/// At the bench: how long it has been, what is running, and three things to reach for in gloves.
struct SessionHome: View {
    let board: TimerBoard
    let openTimers: () -> Void
    let write: () -> Void
    let wrapUp: (WrapUpView.Stage) -> Void
    let open: (Pin) -> Void
    let openTools: () -> Void
    @Environment(SessionLog.self) private var log
    @Environment(ItemKeeper<PlateSheet>.self) private var plates
    @Environment(ItemKeeper<MixSheet>.self) private var mixes
    @Environment(ProtocolDesk.self) private var desk
    @Environment(StepGuide.self) private var guide
    private let text = SessionText()

    var body: some View {
        let (runs, half) = (desk.leftOff(), HalfDone.latest(plates: plates.items, mixes: mixes.items))
        VStack(spacing: 20) {
            LogNotice()
            // Once a minute is enough for the time since the start.
            TimelineView(.everyMinute) { _ in
                VStack(spacing: 24) {
                    VStack(alignment: .leading, spacing: 0) {
                        status
                        NextTodayLine()
                    }
                    if log.looksForgotten(board.timers) { quiet }
                }
            }
            if !board.timers.runs.isEmpty { timers }
            PlanDoor()
            if half != nil || !runs.isEmpty { WhereWasI(runs: runs, half: half) }
            VStack(spacing: 12) {
                Button(action: openTimers) { large(Copy.text("home.timer"), "timer") }
                Button(action: write) { large(Copy.text("home.note"), "square.and.pencil") }
                ToolsDoor(open: open, openTools: openTools) { large($0, "flask", detail: $1) }
            }
            .buttonStyle(InkButtonStyle())
        }
    }

    private func large(_ title: String, _ symbol: String, detail: String? = nil) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).foregroundStyle(Look.accent).frame(minWidth: 32).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let detail {
                    Text(detail).font(.system(.subheadline, design: .rounded)).foregroundStyle(Look.faintInk).lineLimit(2)
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.leading)
        .font(.system(.title2, design: .rounded, weight: .bold))
        // All three fit over the bar with three timers going, and are still easy to hit in gloves.
        .frame(maxWidth: .infinity, minHeight: 60)
    }

    // MARK: Status

    @ViewBuilder private var status: some View {
        if let session = log.current {
            // One above the other once the words need the width.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    time(session)
                    Spacer(minLength: 12)
                    end
                }
                VStack(alignment: .leading, spacing: 4) {
                    time(session)
                    end
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func time(_ session: Session) -> some View {
        let duration = session.duration(at: .now)
        return NavigationLink(value: NotebookPage.session(session.id)) {
            HStack(spacing: 6) {
                Text(Copy.text("session.time", text.duration(duration))).monospacedDigit()
                Image(systemName: "chevron.forward").imageScale(.small).foregroundStyle(Look.faintInk)
            }
            .font(Look.title(.headline))
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Copy.text("session.time", text.duration(duration, spoken: true)))
        .accessibilityHint(Copy.text("session.record"))
    }

    private var end: some View {
        Button { wrapUp(.asking) } label: {
            Text(Copy.text("session.end"))
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .foregroundStyle(Look.accent)
                .frame(minHeight: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Forgotten

    @ViewBuilder private var quiet: some View {
        if let last = log.current?.lastActivity {
            VStack(alignment: .leading, spacing: 12) {
                Text(Copy.text("session.quiet", text.moment(last))).font(Look.title(.title3))
                Button { log.confirmStillOpen() } label: {
                    Text(Copy.text("session.quiet.stay")).frame(maxWidth: .infinity)
                }
                Button {
                    if let session = log.end(at: last) { wrapUp(.ended(session)) }
                } label: {
                    Text(Copy.text("session.quiet.end", text.moment(last))).frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(InkButtonStyle())
            .sketchCard()
        }
    }

    // MARK: Timers

    private var timers: some View {
        // Redraws once a second. The board keeps dates, so nothing has to count.
        TimelineView(.periodic(from: .now, by: 1)) { moment in
            VStack(spacing: 10) {
                ForEach(board.timers.inOrder(at: moment.date)) { run in
                    let item = desk.step(with: run.id)?.item
                    // To the protocol it was started for, or to all the timers.
                    Button { if let item { guide.opening = item.id } else { openTimers() } } label: {
                        TimerLine(run: run, date: moment.date).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Copy.text(item == nil ? "timers.all.hint" : "timers.step.hint"))
                }
            }
        }
    }
}

/// One timer in one line: what it is, and how long is left.
private struct TimerLine: View {
    let run: TimerRun
    let date: Date
    private let text = TimerText()

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                name
                Spacer(minLength: 16)
                state
                Image(systemName: "chevron.forward").imageScale(.small).foregroundStyle(Look.faintInk).accessibilityHidden(true)
            }
            VStack(alignment: .leading) {
                name
                state
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    private var name: some View { Text(text.name(run.name)).font(Look.title(.title3)) }

    @ViewBuilder private var state: some View {
        switch run.phase(at: date) {
        case .finished: Text(Copy.text("timers.done")).font(Look.number(.title2)).highlighted()
        case .holding: Text(Copy.text("timers.holding")).foregroundStyle(Look.faintInk)
        case .paused: Text(Copy.text("timers.paused")).foregroundStyle(Look.faintInk)
        case .running:
            if let left = run.timeLeftInStep(at: date) {
                Text(TimerClock.text(left))
                    .font(Look.number(.largeTitle))
                    .monospacedDigit()
                    .accessibilityLabel(Copy.text("timers.left", TimerClock.spoken(left)))
            }
        }
    }
}
