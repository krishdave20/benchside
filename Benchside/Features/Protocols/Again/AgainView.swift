import SwiftUI

/// Everything that would be copied from an earlier run, and what is different about the protocol
/// now. Nothing starts until the person says so.
struct AgainView: View {
    let id: UUID
    let start: (UUID) -> Void
    @Environment(ProtocolDesk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    @State private var asSavedNow = false
    private let text = ProtocolText()

    var body: some View {
        // Read once more on every change, so an edit made elsewhere is never missed.
        if let again = desk.again(id) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) { content(again) }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(20)
                }
                .safeAreaInset(edge: .bottom) { button(again) }
                .background { PageBackground() }
                .foregroundStyle(Look.ink)
                .navigationTitle(Copy.text("again.title"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(Copy.text("protocol.cancel")) { dismiss() } }
                }
            }
            .tint(Look.accent)
        }
    }

    @ViewBuilder private func content(_ again: ProtocolDesk.Again) -> some View {
        let shown = asSavedNow ? again.saved?.content ?? again.content : again.content
        VStack(alignment: .leading, spacing: 4) {
            Text(shown.name).font(Look.title(.largeTitle)).accessibilityAddTraits(.isHeader)
            Text(Copy.text("again.from", SessionText().moment(again.last.startedAt))).foregroundStyle(Look.faintInk)
        }
        if again.underWay != nil { Text(Copy.text("again.underway")).font(.headline) }
        if again.saved == nil { Text(Copy.text("again.gone")).font(.headline) }
        if !again.differences.isEmpty { changes(again) }
        Text(Copy.text("again.copied")).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
        if !shown.materials.isEmpty { MaterialsCard(materials: shown.materials) }
        ForEach(Array(shown.steps.enumerated()), id: \.element.id) { index, step in
            StepCard(step: step, number: index + 1).sketchCard()
        }
        if again.last.isEmpty {
            Text(Copy.text("again.none")).foregroundStyle(Look.faintInk)
        } else {
            LastTimeCards(last: again.last, canStart: false)
        }
    }

    private func changes(_ again: ProtocolDesk.Again) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(Copy.text("again.changed"), systemImage: "arrow.left.arrow.right")
                .font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
            ForEach(again.differences, id: \.self) { DifferenceRow(difference: $0) }
            if again.saved?.content.steps.isEmpty == false, again.underWay == nil {
                Text(Copy.text("again.changed.body")).foregroundStyle(Look.faintInk)
                Picker(Copy.text("again.use"), selection: $asSavedNow) {
                    Text(Copy.text("again.use.last")).tag(false)
                    Text(Copy.text("again.use.now")).tag(true)
                }
                .pickerStyle(.segmented)
            }
        }
        .sketchCard()
    }

    private func button(_ again: ProtocolDesk.Again) -> some View {
        Button { if let run = try? desk.startAgain(id, asSavedNow: asSavedNow) { start(run) } } label: {
            Label(Copy.text(again.underWay == nil ? "again.start" : "again.resume"), systemImage: "play.fill")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(InkButtonStyle(isProminent: true))
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Look.page)
    }
}

struct DifferenceRow: View {
    let difference: ProtocolDifference

    var body: some View {
        switch difference {
        case .name(let from, let to): Text(Copy.text("again.diff.name", from, to))
        case .notes: Text(Copy.text("again.diff.notes"))
        case .materials: Text(Copy.text("again.diff.materials"))
        case .order: Text(Copy.text("again.diff.order"))
        case .added(let step): Text(Copy.text("again.diff.added", words(step))).accessibilityLabel(Copy.text("again.diff.added", words(step, spoken: true)))
        case .removed(let step): Text(Copy.text("again.diff.removed", words(step))).accessibilityLabel(Copy.text("again.diff.removed", words(step, spoken: true)))
        case .changed(let from, let to):
            VStack(alignment: .leading, spacing: 4) {
                Text(Copy.text("again.diff.changed")).font(.headline)
                Text(Copy.text("again.diff.then", words(from))).foregroundStyle(Look.faintInk)
                    .accessibilityLabel(Copy.text("again.diff.then", words(from, spoken: true)))
                Text(Copy.text("again.diff.now", words(to)))
                    .accessibilityLabel(Copy.text("again.diff.now", words(to, spoken: true)))
            }
            .monospacedDigit()
        }
    }

    /// The whole step in one line, so a changed number cannot hide.
    private func words(_ step: ProtocolStep, spoken: Bool = false) -> String {
        let text = ProtocolText()
        let timer = step.timer.map { $0.singleTime == nil && $0.waits == nil ? text.parts($0, spoken: spoken) : [] } ?? []
        return ([step.name] + text.facts(step).map { spoken ? $0.spoken : $0.screen } + timer + [step.notes] + [step.why.map { Copy.text("again.part.why", $0) }].compactMap(\.self))
            .filter { !$0.isBlank }.joined(separator: ", ")
    }
}

private extension ProtocolText {
    /// Every part of a longer program, with its number of cycles.
    func parts(_ program: TimerProgram, spoken: Bool) -> [String] {
        program.stages.map { stage in
            let steps = stage.steps.map { step in
                let time = step.duration.map { spoken ? fact($0).spoken : fact($0).screen } ?? Copy.text("again.part.hold")
                let timed = step.temperature.map { Copy.text("again.part.at", time, spoken ? fact($0).spoken : fact($0).screen) } ?? time
                return [step.name, timed].compactMap(\.self).joined(separator: " ")
            }
            return (steps + (stage.repeats > 1 ? [counted("again.part.repeats", stage.repeats)] : [])).joined(separator: ", ")
        }
    }
}

/// A way back into each protocol of a past session.
struct AgainRows: View {
    let runs: [FollowedRun]
    let open: (UUID) -> Void

    var body: some View {
        ForEach(runs) { item in
            Button { open(item.id) } label: {
                Label(Copy.text("again.of", item.name), systemImage: "arrow.clockwise").frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle())
            .onPage()
        }
    }
}

extension View {
    /// Shows what would be copied for the run in `link`, and follows the new run once it starts.
    func startsAgain(_ link: Binding<RunLink?>) -> some View { modifier(StartsAgain(link: link)) }
}

private struct StartsAgain: ViewModifier {
    @Binding var link: RunLink?
    @State private var started: RunLink?
    @State private var following: RunLink?

    func body(content: Content) -> some View {
        content
            // One screen has to be gone before the next can open.
            .sheet(item: $link, onDismiss: {
                following = started
                started = nil
            }) { shown in
                AgainView(id: shown.id) { run in
                    started = RunLink(id: run)
                    link = nil
                }
            }
            .fullScreenCover(item: $following) { FollowView(id: $0.id) }
    }
}
