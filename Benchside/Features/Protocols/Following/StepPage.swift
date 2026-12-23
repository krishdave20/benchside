import SwiftUI

/// The step on screen: where it is, what to do, its numbers and its timer.
struct StepPage: View {
    let item: FollowedRun
    let step: RunStep
    let start: (TimerProgram) -> Void
    let reopen: () -> Void
    @Environment(TimerBoard.self) private var board
    @Environment(ProtocolDesk.self) private var desk
    private let text = RunText()

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text(text.place(item.run)).font(Look.number(.title3)).monospacedDigit().foregroundStyle(Look.accent)
                ProgressView(value: Double(item.run.number(of: step) - 1), total: Double(max(1, item.run.stepCount)))
                    .accessibilityHidden(true)
            }
            if let outcome = text.outcome(step.outcome) { settled(outcome) }
            VStack(alignment: .leading, spacing: 14) {
                Text(step.step.name).font(Look.title(.largeTitle)).accessibilityAddTraits(.isHeader)
                if !step.step.notes.isBlank { Text(step.step.notes).font(.title3) }
                let facts = ProtocolText().facts(step.step)
                if !facts.isEmpty { FactRow(facts: facts, style: .title2) }
                // Folded up again on the next step.
                if let why = step.step.why { WhyNote(why: why).id(step.id) }
            }
            .sketchCard()
            timer
            ForEach(item.workedOut?[step.id] ?? [], id: \.self) { made in
                let words = SessionText()
                Label("\(words.title(.calculation(made))). \(words.detail(.calculation(made)) ?? "")", systemImage: "function")
                    .accessibilityLabel("\(words.title(.calculation(made))). \(words.detail(.calculation(made), spoken: true) ?? "")")
            }
            if let earlier = desk.everyRun.note(on: step.step.id, before: item.run) {
                Label(RunCueText.lastTime(earlier), systemImage: "clock.arrow.circlepath")
            }
            ForEach(Array(item.run.notes(on: step.id).enumerated()), id: \.offset) { _, note in
                Label(note, systemImage: "pencil.line").foregroundStyle(Look.faintInk)
            }
        }
    }

    private func settled(_ outcome: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(outcome, systemImage: text.symbol(step.outcome)).font(.headline)
            if item.run.canReopen {
                Button(Copy.text("protocol.run.reopen"), action: reopen).buttonStyle(InkButtonStyle())
            }
        }
    }

    @ViewBuilder private var timer: some View {
        let run = item.timers[step.id].flatMap { board.timers[$0] }
        let help = StepHelps.of(step.step)
        let main = run?.program ?? step.step.timer ?? help.onlyTime
        if !step.isSettled {
            StepHelpRow(step: step.step, offers: help.offers.filter { $0 != main }, followsVoice: true, start: start) { [desk, id = item.id, step = step.id] in
                desk.keep($0, on: step, in: id)
            }
        }
        // Below the small buttons, or its size would push them off the screen.
        if let main {
            StepTimer(program: main, run: run, isSettled: step.isSettled, next: item.run.upNext?.step.name) { start(main) }
        }
    }
}

/// What a run looks like once every step is settled, or once it was finished early.
struct RunDonePage: View {
    let item: FollowedRun
    @Environment(ProtocolDesk.self) private var desk
    @State private var problem: String?
    private let text = RunText()

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Labware(kind: .clipboard, mood: .happy).frame(height: 150).frame(maxWidth: .infinity)
            Text(Copy.text(item.run.isEnded ? "protocol.run.finished" : "protocol.run.end"))
                .font(Look.title(.largeTitle)).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(text.tally(item.run.tally), id: \.self) { Text($0).font(Look.number(.title3)).monospacedDigit() }
            }
            if let line = text.doneLine(item.run) { Text(line).font(.title3).foregroundStyle(Look.faintInk) }
            RunNote(item: item)
            if item.run.isEnded { LowAfterRun(item: item) }
            if desk.hasUnsavedEdits(item.id) { edits }
        }
    }

    private var edits: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(Copy.text("protocol.run.edits.title")).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
            Text(Copy.text("protocol.run.edits.body")).foregroundStyle(Look.faintInk)
            if let problem { ProblemLabel(text: problem) }
            if desk.canSaveEdits(item.id) {
                Button { save { try desk.saveEdits(item.id) } } label: {
                    Text(Copy.text("protocol.run.edits.save")).frame(maxWidth: .infinity)
                }
            }
            Button { save { try desk.saveEditsAsCopy(item.id, name: ProtocolText().copyName(of: item.name)) } } label: {
                Text(Copy.text("protocol.run.edits.copy")).frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(InkButtonStyle())
        .sketchCard()
    }

    private func save(_ action: () throws -> Void) {
        do { try action() } catch { problem = Copy.text("protocol.problem.other") }
    }
}
