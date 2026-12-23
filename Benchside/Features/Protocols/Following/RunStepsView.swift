import SwiftUI

/// Every step of a run. The ones still to do can be changed, moved and added to. Nothing here
/// touches the saved protocol.
struct RunStepsView: View {
    let id: UUID
    @Environment(ProtocolDesk.self) private var desk
    @Environment(\.dismiss) private var dismiss
    @State private var editing: Editing?
    private let text = RunText()

    private struct Editing: Identifiable {
        enum Place { case change(RunStep.ID), add(before: RunStep.ID?) }
        let form: StepForm
        let place: Place
        var id: UUID { form.id }
        var isNew: Bool { if case .add = place { true } else { false } }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(Copy.text("protocol.run.steps.hint")).foregroundStyle(Look.faintInk)
                    if let run = desk[id]?.run {
                        ForEach(Array(run.steps.enumerated()), id: \.element.id) { index, step in row(run, step, index) }
                    }
                    Button { editing = Editing(form: StepForm(), place: .add(before: nil)) } label: {
                        Label(Copy.text("protocol.step.add"), systemImage: "plus").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(InkButtonStyle())
                }
                .padding(20)
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text("protocol.run.steps"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(Copy.text("protocol.done")) { dismiss() } }
            }
        }
        .tint(Look.accent)
        .sheet(item: $editing) { editing in
            StepEditor(form: editing.form, isNew: editing.isNew) { step in
                switch editing.place {
                case .change(let old): try? desk.changeStep(id, old, to: step)
                case .add(let before): try? desk.add(id, step, before: before)
                }
            }
        }
    }

    private func row(_ run: ProtocolRun, _ step: RunStep, _ index: Int) -> some View {
        let isCurrent = step.id == run.current?.id
        return HStack(spacing: 4) {
            VStack(alignment: .leading, spacing: 8) {
                StepCard(step: step.step, number: run.number(of: step))
                if let outcome = text.outcome(step.outcome) {
                    Label(outcome, systemImage: text.symbol(step.outcome)).font(.subheadline).foregroundStyle(Look.faintInk)
                } else if isCurrent {
                    Label(Copy.text("protocol.run.here"), systemImage: "arrow.right").font(.subheadline.weight(.bold)).foregroundStyle(Look.accent)
                }
            }
            if !step.isSettled { options(run, step, index) }
        }
        .sketchCard()
    }

    private func options(_ run: ProtocolRun, _ step: RunStep, _ index: Int) -> some View {
        let after = run.steps.dropFirst(index + 1)
        return Menu {
            Button(Copy.text("protocol.edit"), systemImage: "pencil") {
                editing = Editing(form: StepForm(step.step), place: .change(step.id))
            }
            Button(Copy.text("protocol.run.addAfter"), systemImage: "plus") {
                editing = Editing(form: StepForm(), place: .add(before: after.first?.id))
            }
            // Settled steps come first and stay where they are.
            Button(Copy.text("protocol.step.up"), systemImage: "arrow.up") {
                try? desk.move(id, step.id, before: run.steps[index - 1].id)
            }
            .disabled(index == 0 || run.steps[max(0, index - 1)].isSettled)
            Button(Copy.text("protocol.step.down"), systemImage: "arrow.down") {
                try? desk.move(id, step.id, before: after.dropFirst().first?.id)
            }
            .disabled(after.isEmpty)
        } label: {
            Image(systemName: "ellipsis").font(.headline).foregroundStyle(Look.accent)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Copy.text("protocol.step.options", String(run.number(of: step))))
    }
}
