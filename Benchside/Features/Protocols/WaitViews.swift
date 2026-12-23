import SwiftUI

/// A timer of a step. A tap on the time changes it, and a tap on the cross takes it out.
struct WaitChip: View {
    let wait: StepWait
    let change: (StepWait) -> Void
    let remove: () -> Void
    @State private var isChanging = false

    var body: some View {
        let fact = ProtocolText().fact(wait)
        HStack(spacing: 4) {
            Button { isChanging = true } label: {
                FactRow(facts: [fact], style: .headline).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityLabel(Copy.text("protocol.wait.label", fact.spoken))
            .accessibilityHint(Copy.text("protocol.wait.change.hint"))
            Button(action: remove) {
                Image(systemName: "xmark").font(.subheadline.bold()).foregroundStyle(Look.faintInk)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel(Copy.text("protocol.wait.remove", fact.spoken))
        }
        .buttonStyle(.plain)
        .padding(.leading, 12)
        .background { SketchBox(corner: 14).fill(Look.highlighter.opacity(0.35)) }
        .overlay { SketchBox(corner: 14).stroke(Look.ink, lineWidth: 1.5) }
        .sheet(isPresented: $isChanging) { WaitSheet(form: WaitForm(wait), title: "protocol.wait.change", done: change) }
    }
}

/// The timers of a step in the editor, in order.
struct WaitList: View {
    @Binding var waits: [StepWait]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(waits.enumerated()), id: \.offset) { index, wait in
                WaitChip(wait: wait) { waits[index] = $0 } remove: { waits.remove(at: index) }
            }
            AddTimerButton(title: "protocol.wait.another") { waits.append($0) }
        }
    }
}

struct AddTimerButton: View {
    let title: String
    let add: (StepWait) -> Void
    @State private var isAdding = false

    var body: some View {
        Button { isAdding = true } label: {
            Label(Copy.text(title), systemImage: "plus").font(.subheadline.weight(.semibold))
                .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Look.accent)
        .sheet(isPresented: $isAdding) { WaitSheet(form: WaitForm(), title: "protocol.wait.add", done: add) }
    }
}

/// The timers found in one step: settled ones, ones to ask about, and a way to add one.
struct DraftTimers: View {
    @Binding var step: DraftStep
    private let text = ProtocolText()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(step.timers) { slot in
                if let wait = slot.reading.value {
                    WaitChip(wait: wait) { set(slot, .read($0)) } remove: { set(slot, .none) }
                } else {
                    ReadingView(reading: Binding { slot.reading } set: { set(slot, $0) }, question: "protocol.check.time", fact: text.fact)
                    AddTimerButton(title: "protocol.wait.own") { set(slot, .read($0)) }
                }
            }
            ForEach(step.notedWaits, id: \.self) { wait in
                Button { step.timers.append(TimerSlot(.read(wait))) } label: {
                    Label(Copy.text("protocol.wait.noted", text.fact(wait).screen), systemImage: "plus")
                }
                .buttonStyle(InkButtonStyle())
                .accessibilityLabel(Copy.text("protocol.wait.noted", text.fact(wait).spoken))
            }
            if !step.timers.contains(where: \.reading.isUnclear) {
                AddTimerButton(title: step.timers.isEmpty ? "protocol.wait.none" : "protocol.wait.another") {
                    step.timers.append(TimerSlot(.read($0)))
                }
            }
        }
    }

    /// Found by its ID, since the list may have changed. `.none` takes it out.
    private func set(_ slot: TimerSlot, _ reading: Reading<StepWait>) {
        guard let index = step.timers.firstIndex(where: { $0.id == slot.id }) else { return }
        if reading == .none { step.timers.remove(at: index) } else { step.timers[index].reading = reading }
    }
}

/// One time, and how often.
struct WaitSheet: View {
    @State var form: WaitForm
    let title: String
    let done: (StepWait) -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isTyping: Bool
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 10) {
                        TextField("", text: $form.time)
                            .font(Look.number(.title)).monospacedDigit().keyboardType(.decimalPad)
                            .focused($isTyping)
                            .inkField(isFocused: isTyping)
                            .accessibilityLabel(Copy.text("protocol.step.time"))
                        Menu {
                            ForEach(TimeSpan.Unit.allCases, id: \.self) { unit in
                                Button(unit.rawValue) { form.unit = unit }.accessibilityLabel(Copy.text("unit.\(unit.rawValue).other"))
                            }
                        } label: { MenuLabel(text: form.unit.rawValue) }
                            .accessibilityLabel(Copy.text("protocol.step.unit", Copy.text("protocol.step.time")))
                            .accessibilityValue(Copy.text("unit.\(form.unit.rawValue).other"))
                    }
                    Stepper(value: $form.count, in: 1...StepWait.mostTimes) {
                        Text(ProtocolText().counted("protocol.wait.count", form.count)).font(Look.number(.headline)).monospacedDigit()
                    }
                    .frame(minHeight: 44)
                    if form.count > 1 { Text(Copy.text("protocol.wait.count.hint")).font(.subheadline).foregroundStyle(Look.faintInk) }
                    if let problem { ProblemLabel(text: problem) }
                    Button(action: finish) { Text(Copy.text("protocol.done")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                }
                .padding(20)
            }
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text(title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("protocol.cancel")) { dismiss() } }
            }
        }
        .tint(Look.accent)
        .presentationDetents([.medium, .large])
        .onAppear { isTyping = true }
        .onChange(of: form) { problem = nil }
        .sensoryFeedback(.warning, trigger: problem) { _, new in new != nil }
    }

    private func finish() {
        guard let wait = form.wait() else {
            let words = Copy.text("protocol.wait.problem")
            problem = words
            AccessibilityNotification.Announcement(words).post()
            return
        }
        done(wait)
        dismiss()
    }
}
