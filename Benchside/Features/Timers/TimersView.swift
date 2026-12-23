import SwiftUI

/// Timers by touch. One tap on a common time starts one.
struct TimersView: View {
    let board: TimerBoard
    @State private var name = ""
    @State private var isSettingTime = false
    @State private var samples = 1
    @State private var staggering: StaggerRequest?
    @State private var afterPicker: StaggerRequest?
    @FocusState private var isNaming: Bool

    @Environment(ProtocolDesk.self) private var desk
    @Environment(StepGuide.self) private var guide

    private static let quickMinutes = [1, 5, 10, 15, 30, 60]
    private let text = TimerText()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    notices
                    // Redraws once a second. The board keeps dates, so nothing has to count.
                    TimelineView(.periodic(from: .now, by: 1)) { moment in
                        VStack(spacing: 14) {
                            ForEach(board.timers.inOrder(at: moment.date)) { run in
                                let found = desk.step(with: run.id)
                                TimerCard(
                                    run: run, date: moment.date, board: board,
                                    leadsTo: found.map { RunText().leads(to: $0.step, of: $0.item) }
                                ) { guide.opening = found?.item.id }
                            }
                            ForEach(board.timers.clashes(at: moment.date), id: \.self) { clash in
                                ProblemLabel(text: text.clash(board.timers[clash.first]?.name, board.timers[clash.second]?.name))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    BreakButton(board: board)
                    newTimer
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("tab.timers"))
            .toolbar { ToolbarItem(placement: .topBarTrailing) { TalkButton() } }
            .sheet(isPresented: $isSettingTime, onDismiss: { (staggering, afterPicker) = (afterPicker, nil) }) {
                TimePicker(isStaggering: samples > 1) { start($0) }
            }
            .sheet(item: $staggering) { request in
                StaggerSheet(request) { program in
                    // It always has steps, and each is at least a second long.
                    _ = try? board.start(name: request.name, program: program)
                    clear()
                }
            }
        }
    }

    @ViewBuilder private var notices: some View {
        if let notice = board.notice { Text(text.notice(notice)).font(.callout).sketchCard() }
        if let notice = board.storageNotice { Text(text.notice(notice)).font(.callout).sketchCard() }
    }

    private var newTimer: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(Copy.text("timers.new")).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
            TextField("", text: $name, prompt: Text(Copy.text("timers.name")).foregroundStyle(Look.faintInk))
                .submitLabel(.done)
                .focused($isNaming)
                .inkField(isFocused: isNaming)
                .accessibilityLabel(Copy.text("timers.name.label"))
            SampleStepper(samples: $samples)
            Text(Copy.text(samples > 1 ? "stagger.pick" : "timers.quick")).foregroundStyle(Look.faintInk)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 12)], spacing: 12) {
                ForEach(Self.quickMinutes, id: \.self) { minutes in
                    Button { start(TimeSpan(Double(minutes), .minutes)) } label: {
                        Text(Copy.text("timers.quick.item", String(minutes))).frame(maxWidth: .infinity)
                    }
                    .accessibilityLabel(Copy.text(samples > 1 ? "stagger.pick.label" : "timers.quick.label", String(minutes)))
                }
            }
            .buttonStyle(InkButtonStyle())
            Button { isSettingTime = true } label: {
                Text(Copy.text("timers.custom")).frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
        }
        .sketchCard()
    }

    private func start(_ duration: TimeSpan) {
        guard samples == 1 else {
            let request = StaggerRequest(name: name.nilIfBlank, samples: samples, each: duration)
            // The time picker has to be gone before another sheet can open.
            if isSettingTime { afterPicker = request } else { staggering = request }
            return
        }
        // Every time offered here is above zero, which is all that `start` can refuse.
        _ = try? board.start(name: name.nilIfBlank, duration: duration)
        clear()
    }

    private func clear() {
        name = ""
        samples = 1
        isNaming = false
    }
}

struct TimerCard: View {
    let run: TimerRun
    let date: Date
    let board: TimerBoard
    /// The step it was started for, in words. Nil on the page of that run, and for a timer of its own.
    var leadsTo: String?
    var open: () -> Void = {}
    @State private var isAskingToStop = false
    @Environment(\.dynamicTypeSize) private var typeSize
    private let text = TimerText()

    var body: some View {
        let phase = run.phase(at: date)
        // The clock goes next to the name, or under it once the words are large.
        let top = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        VStack(alignment: .leading, spacing: 10) {
            top {
                VStack(alignment: .leading, spacing: 4) {
                    Text(text.name(run.name)).font(Look.title(.title3))
                    status(phase)
                    steps(phase)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                clock(phase)
            }
            if let leadsTo {
                Button(action: open) {
                    HStack(spacing: 6) {
                        Text(leadsTo).multilineTextAlignment(.leading)
                        Image(systemName: "chevron.forward").imageScale(.small).accessibilityHidden(true)
                    }
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Look.accent)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(Copy.text("timers.step.hint"))
            }
            HStack(alignment: .bottom, spacing: 12) {
                // One under the other once the words need the width.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { buttons(phase) }
                    VStack(alignment: .leading, spacing: 12) { buttons(phase) }
                }
                .buttonStyle(InkButtonStyle())
                Spacer(minLength: 0)
                ShareTimerButton(run: run, date: date)
            }
        }
        .sketchCard()
        .confirmationDialog(
            Copy.text("timers.stop.title", text.name(run.name)), isPresented: $isAskingToStop, titleVisibility: .visible
        ) {
            Button(Copy.text("timers.stop"), role: .destructive) { board.remove(run.id) }
            Button(Copy.text("timers.stop.keep"), role: .cancel) {}
        }
    }

    @ViewBuilder private func clock(_ phase: TimerRun.Phase) -> some View {
        if phase == .finished {
            Text(Copy.text("timers.done")).font(Look.number(.title)).highlighted().fixedSize()
        } else if let left = run.timeLeftInStep(at: date) {
            Text(TimerClock.text(left))
                .font(Look.number(.largeTitle))
                .monospacedDigit()
                .fixedSize()
                .accessibilityLabel(Copy.text("timers.left", TimerClock.spoken(left)))
        }
    }

    /// What to do now and next, for a timer with named steps.
    @ViewBuilder private func steps(_ phase: TimerRun.Phase) -> some View {
        if phase != .finished, run.program.stages.contains(where: { $0.steps.count > 1 }) {
            if let now = run.place(at: date)?.step.name { Text(text.name(now)).font(.headline) }
            if let next = run.nextStepName(at: date) {
                Text(Copy.text("timers.then", text.name(next))).foregroundStyle(Look.faintInk)
            }
        }
    }

    @ViewBuilder private func buttons(_ phase: TimerRun.Phase) -> some View {
        if phase == .running {
            Button(Copy.text("timers.pause")) { board.pause(run.id) }
        } else if phase == .paused {
            Button(Copy.text("timers.resume")) { board.resume(run.id) }
        } else if run.nextWait(at: date) != nil {
            Button(Copy.text("timers.next")) { board.skip(run.id) }
        }
        let isDone = phase == .finished || run.isOnlyWaitingToBeCleared(at: date)
        Button(Copy.text(isDone ? "timers.clear" : "timers.stop")) {
            if isDone { board.remove(run.id) } else { isAskingToStop = true }
        }
    }

    @ViewBuilder private func status(_ phase: TimerRun.Phase) -> some View {
        switch phase {
        // Said where the clock was.
        case .finished: EmptyView()
        case .paused: Text(Copy.text("timers.paused")).foregroundStyle(Look.faintInk)
        case .holding: Text(Copy.text("timers.holding")).foregroundStyle(Look.faintInk)
        case .running:
            if let end = run.estimatedFinish(at: date) {
                Text(Copy.text("timers.ends", end.formatted(date: .omitted, time: .shortened)))
                    .foregroundStyle(Look.faintInk)
            }
        }
    }
}

/// Time left as a clock face shows it.
enum TimerClock {
    /// Rounded up, so it reads 0:01 until the moment it ends.
    static func text(_ left: TimeSpan) -> String {
        let total = seconds(left)
        let (hours, minutes, seconds) = (total / 3600, total / 60 % 60, total % 60)
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds) : String(format: "%d:%02d", minutes, seconds)
    }

    static func spoken(_ left: TimeSpan) -> String {
        Duration.seconds(seconds(left)).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
    }

    private static func seconds(_ left: TimeSpan) -> Int {
        // The small amount keeps floating point noise from adding a second.
        Int((left.value(in: .seconds) - 0.01).rounded(.up))
    }
}

private struct TimePicker: View {
    var isStaggering = false
    let start: (TimeSpan) -> Void
    @State private var hours = 0
    @State private var minutes = 20
    @State private var seconds = 0
    @Environment(\.dismiss) private var dismiss

    private var total: Int { hours * 3600 + minutes * 60 + seconds }

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 0) {
                wheel("timers.hours", $hours, 0..<100)
                wheel("timers.minutes", $minutes, 0..<60)
                wheel("timers.seconds", $seconds, 0..<60)
            }
            HStack(spacing: 12) {
                Button(Copy.text("timers.cancel")) { dismiss() }.buttonStyle(InkButtonStyle())
                Button(Copy.text(isStaggering ? "stagger.next" : "timers.start")) {
                    start(TimeSpan(Double(total), .seconds))
                    dismiss()
                }
                .buttonStyle(InkButtonStyle(isProminent: true))
                .disabled(total == 0)
                .opacity(total == 0 ? 0.5 : 1)
            }
        }
        .padding(20)
        .foregroundStyle(Look.ink)
        // Taller for the largest text, where the wheels and buttons need more than half the screen.
        .presentationDetents([.medium, .large])
        .presentationBackground(Look.page)
    }

    private func wheel(_ key: String, _ value: Binding<Int>, _ range: Range<Int>) -> some View {
        VStack {
            Text(Copy.text(key)).font(.headline).accessibilityHidden(true)
            Picker(Copy.text(key), selection: value) {
                ForEach(range, id: \.self) { Text(String($0)).tag($0) }
            }
            .pickerStyle(.wheel)
        }
    }
}
