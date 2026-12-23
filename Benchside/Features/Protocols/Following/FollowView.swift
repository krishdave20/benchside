import SwiftUI

/// Names the run to show, because a sheet or a cover opens for something with an identity.
struct RunLink: Identifiable, Hashable { let id: UUID }

/// One step at a time, large enough to read from the bench. The place is saved with every tap, so
/// the phone can lock or the app can close.
struct FollowView: View {
    let id: UUID
    @Environment(ProtocolDesk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: Sheet?
    @State private var isAskingToFinish = false
    private let text = RunText()

    private enum Sheet: Identifiable {
        case trouble, steps, last, before, change(StepForm, RunStep.ID)
        var id: String {
            switch self {
            case .trouble: "trouble"
            case .steps: "steps"
            case .last: "last"
            case .before: "before"
            case .change(_, let step): step.uuidString
            }
        }
    }

    var body: some View {
        // Gone for a moment while the screen closes.
        if let item = desk[id] { screen(item) }
    }

    private func screen(_ item: FollowedRun) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if desk.isNotSaved { Text(Copy.text("protocol.notice.notSaved")).font(.callout).sketchCard() }
                    if let step = item.run.current, !item.run.isEnded {
                        if !item.run.steps.contains(where: \.isSettled) { BeforeStartOffer(run: item.run) { sheet = .before } }
                        StepPage(item: item, step: step, start: { act { try desk.startTimer(id) } }, reopen: { act { try desk.reopenLast(id) } })
                        Button { sheet = .trouble } label: {
                            Label(Copy.text("protocol.run.trouble"), systemImage: "exclamationmark.bubble").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(InkButtonStyle())
                        if let last = item.last, !last.isEmpty {
                            Button { sheet = .last } label: {
                                Label(Copy.text("again.numbers"), systemImage: "clock.arrow.circlepath").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(InkButtonStyle())
                        }
                        ReadyCard(item: item)
                        if let next = item.run.upNext {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(Copy.text("protocol.run.upNext", next.step.name))
                                if !next.step.notes.isBlank { Text(next.step.notes).font(.subheadline) }
                            }
                            .foregroundStyle(Look.faintInk)
                        }
                    } else {
                        RunDonePage(item: item)
                    }
                    OtherTimers(item: item)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
            }
            // A new step starts at its top, wherever the last one was scrolled to.
            .id(item.run.current?.id)
            .safeAreaInset(edge: .bottom) { controls(item.run) }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(item.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar(item.run) }
        }
        .tint(Look.accent)
        .stepsByVoice(id)
        // The same large buttons as in a bench session, because this is used in gloves.
        .environment(\.atBench, true)
        .onChange(of: item.run.current?.id) { announce() }
        .sensoryFeedback(.impact, trigger: item.run.position)
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .trouble: TroubleSheet(id: id)
            case .steps: RunStepsView(id: id)
            case .last: if let last = item.last { LastTimeSheet(last: last) }
            case .before: BeforeStartSheet(id: id)
            case .change(let form, let step):
                StepEditor(form: form, isNew: false) { new in act { try desk.changeStep(id, step, to: new) } }
            }
        }
        .confirmationDialog(Copy.text("protocol.run.finish.title"), isPresented: $isAskingToFinish, titleVisibility: .visible) {
            Button(Copy.text("protocol.run.finish")) { act { try desk.finish(id) } }
            Button(Copy.text("protocol.run.finish.keep"), role: .cancel) {}
        } message: {
            Text(Copy.text("protocol.run.finish.body"))
        }
    }

    @ToolbarContentBuilder private func toolbar(_ run: ProtocolRun) -> some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button(Copy.text("protocol.run.close")) { dismiss() } }
        if !run.isEnded {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    if let step = run.current {
                        Button { act { try desk.redo(id) } } label: {
                            Label(Copy.text("protocol.run.redo"), systemImage: "arrow.counterclockwise")
                        }
                        if !step.isSettled {
                            Button { sheet = .change(StepForm(step.step), step.id) } label: {
                                Label(Copy.text("protocol.run.change"), systemImage: "pencil")
                            }
                        }
                    }
                    Button { sheet = .steps } label: { Label(Copy.text("protocol.run.steps"), systemImage: "list.number") }
                    if run.current != nil {
                        Button { isAskingToFinish = true } label: {
                            Label(Copy.text("protocol.run.finish.early"), systemImage: "flag.checkered")
                        }
                    }
                } label: {
                    Label(Copy.text("protocol.more"), systemImage: "ellipsis.circle")
                }
            }
        }
    }

    // MARK: Buttons at the bottom

    private func controls(_ run: ProtocolRun) -> some View {
        VStack(spacing: 10) {
            Button { forward(run) } label: { Text(Copy.text(forwardWords(run))).frame(maxWidth: .infinity) }
                .buttonStyle(InkButtonStyle(isProminent: true))
            if !run.isEnded {
                HStack(spacing: 10) {
                    Button { act { try desk.back(id) } } label: {
                        Label(Copy.text("protocol.run.back"), systemImage: "arrow.backward").frame(maxWidth: .infinity)
                    }
                    .disabled(run.position == 0)
                    .opacity(run.position == 0 ? 0.5 : 1)
                    if let step = run.current, !step.isSettled {
                        Button { act { try desk.skip(id) } } label: {
                            Label(Copy.text("protocol.run.skip"), systemImage: "forward").frame(maxWidth: .infinity)
                        }
                    }
                }
                .buttonStyle(InkButtonStyle())
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Look.page)
        // Past this size the buttons would leave no room for the step.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private func forwardWords(_ run: ProtocolRun) -> String {
        if run.isEnded { return "protocol.run.close" }
        guard run.current != nil else { return "protocol.run.finish" }
        if run.isLookingBack { return "protocol.run.forward" }
        return run.upNext == nil ? "protocol.run.next.last" : "protocol.run.next"
    }

    private func forward(_ run: ProtocolRun) {
        if run.isEnded { return dismiss() }
        guard run.current != nil else { return act { try desk.finish(id) } }
        act { try desk.next(id) }
    }

    /// Buttons are only shown while their move is allowed. If the run refuses one anyway, nothing
    /// changes. A step marked by mistake can be reopened after going back.
    private func act(_ move: () throws -> Void) { try? move() }

    private func announce() {
        guard let run = desk[id]?.run else { return }
        let step = run.current.map { ProtocolText().spoken($0.step, number: run.number(of: $0)) }
        AccessibilityNotification.Announcement(step ?? text.place(run)).post()
    }
}

/// Timers started for other steps of this run that are still on the board.
private struct OtherTimers: View {
    let item: FollowedRun
    @Environment(TimerBoard.self) private var board

    var body: some View {
        let current = item.run.isEnded ? nil : item.run.current.flatMap { item.timers[$0.id] }
        let mine = Set(item.timers.values)
        let others = board.timers.runs.filter { mine.contains($0.id) && $0.id != current }
        if !others.isEmpty {
            Text(Copy.text("protocol.run.timers")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
            TimelineView(.periodic(from: .now, by: 1)) { moment in
                VStack(spacing: 14) {
                    ForEach(others) { TimerCard(run: $0, date: moment.date, board: board) }
                }
            }
        }
    }
}
