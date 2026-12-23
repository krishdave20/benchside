import SwiftUI

/// Whether a step's timer starts when the step opens. Off unless someone turns it on.
enum StepTimers {
    static let key = "protocol.timer.startsWithStep"
    static var startWithStep: Bool { UserDefaults.standard.bool(forKey: key) }
}

/// The switch for it, ready to put on a settings page.
struct StepTimerSwitch: View {
    @AppStorage(StepTimers.key) private var isOn = false

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.text("protocol.timer.auto"))
                Text(Copy.text("protocol.timer.auto.detail")).font(.subheadline).foregroundStyle(Look.faintInk)
            }
        }
        .tint(Look.accent)
    }
}

/// The timer of the step on screen: the largest thing there, and one tap to start. When it ends it says
/// what comes next, and waits.
struct StepTimer: View {
    let program: TimerProgram
    /// Nil until it is started, and after it is cleared.
    let run: TimerRun?
    let isSettled: Bool
    /// The step after this one. Nil on the last.
    let next: String?
    let start: () -> Void

    var body: some View {
        if let run {
            // Redraws once a second. The board keeps dates, so nothing has to count.
            TimelineView(.periodic(from: .now, by: 1)) { RunningStepTimer(run: run, date: $0.date, next: next) }
        } else if !isSettled {
            Button(action: start) {
                VStack(spacing: 6) {
                    if let first = program.waits?.first { BigClock(time: first.time) }
                    Label(Copy.text("protocol.run.timer"), systemImage: "play.fill").font(.system(.title2, design: .rounded, weight: .bold))
                        .foregroundStyle(Look.accent)
                }
                .frame(maxWidth: .infinity)
                .sketchCard()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(Copy.text("protocol.run.timer")), \(ProtocolText().timer(program).spoken)")
            .accessibilityAddTraits(.isButton)
            // `ignore` above also takes away the tap.
            .accessibilityAction(.default, start)
        }
    }
}

private struct RunningStepTimer: View {
    let run: TimerRun
    let date: Date
    let next: String?
    @Environment(TimerBoard.self) private var board
    @State private var isAskingToStop = false

    var body: some View {
        let phase = run.phase(at: date)
        VStack(alignment: .leading, spacing: 12) {
            if let place = run.waitPlace(at: date) {
                Text(Copy.text("protocol.timer.place", String(place.number), String(place.count)))
                    .font(Look.number(.title3)).monospacedDigit().foregroundStyle(Look.accent)
            }
            switch phase {
            case .running, .paused: clock(phase)
            case .holding: holding
            case .finished:
                timeIsUp
                Text(next.map { Copy.text("protocol.run.upNext", $0) } ?? Copy.text("protocol.timer.last")).font(Look.title(.title2))
            }
            buttons(phase)
        }
        .sketchCard()
        .onChange(of: phase) { old, new in if old == .running, new != .paused { announce(new) } }
        .sensoryFeedback(.success, trigger: phase) { old, new in old == .running && new != .paused }
        .confirmationDialog(
            Copy.text("timers.stop.title", TimerText().name(run.name)), isPresented: $isAskingToStop, titleVisibility: .visible
        ) {
            Button(Copy.text("timers.stop"), role: .destructive) { board.remove(run.id) }
            Button(Copy.text("timers.stop.keep"), role: .cancel) {}
        }
    }

    @ViewBuilder private func clock(_ phase: TimerRun.Phase) -> some View {
        if let left = run.timeLeftInStep(at: date) { BigClock(time: left) }
        if phase == .paused {
            Text(Copy.text("timers.paused")).foregroundStyle(Look.faintInk)
        } else if let left = run.timeLeftInStep(at: date) {
            let end = date.addingTimeInterval(left.value(in: .seconds))
            Text(Copy.text("timers.ends", end.formatted(date: .omitted, time: .shortened))).font(.title3).foregroundStyle(Look.faintInk)
        }
    }

    @ViewBuilder private var holding: some View {
        if let wait = run.nextWait(at: date) {
            timeIsUp
            Text(Copy.text("protocol.run.upNext", ProtocolText().fact(wait).screen)).font(Look.title(.title2))
        } else {
            Text(Copy.text("timers.holding")).font(Look.title(.title2))
        }
    }

    private var timeIsUp: some View {
        Label { Text(Copy.text("timers.done")).highlighted() } icon: { Image(systemName: "bell.fill").foregroundStyle(Look.accent) }
            .font(Look.number(.largeTitle))
    }

    private func buttons(_ phase: TimerRun.Phase) -> some View {
        // Side by side if they fit, and stacked if the text is large.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { controls(phase) }
            VStack(alignment: .leading, spacing: 12) { controls(phase) }
        }
        .buttonStyle(InkButtonStyle())
    }

    @ViewBuilder private func controls(_ phase: TimerRun.Phase) -> some View {
        switch phase {
        case .running: Button(Copy.text("timers.pause")) { board.pause(run.id) }
        case .paused: Button(Copy.text("timers.resume")) { board.resume(run.id) }
        case .holding:
            if run.nextWait(at: date) != nil {
                Button { board.skip(run.id) } label: { Label(Copy.text("timers.next"), systemImage: "play.fill") }
                    .buttonStyle(InkButtonStyle(isProminent: true))
            }
        case .finished: EmptyView()
        }
        Button(Copy.text(phase == .finished ? "timers.clear" : "timers.stop")) {
            if phase == .finished { board.remove(run.id) } else { isAskingToStop = true }
        }
    }

    private func announce(_ phase: TimerRun.Phase) {
        let after = phase == .finished ? next : run.nextWait(at: .now).map { ProtocolText().fact($0).spoken }
        let words = [Copy.text("timers.done"), after.map { Copy.text("protocol.run.upNext", $0) }].compactMap(\.self)
        AccessibilityNotification.Announcement(words.joined(separator: " ")).post()
    }
}

/// Large enough to read from across the bench. It shrinks before it wraps.
private struct BigClock: View {
    let time: TimeSpan
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 76

    var body: some View {
        Text(TimerClock.text(time))
            .font(.system(size: size, weight: .bold, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.3)
            .accessibilityLabel(Copy.text("timers.left", TimerClock.spoken(time)))
    }
}
