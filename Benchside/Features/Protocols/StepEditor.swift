import SwiftUI

/// The form for one step.
struct StepEditor: View {
    @State var form: StepForm
    let isNew: Bool
    let done: (ProtocolStep) -> Void

    private enum Entry { case name, notes, why, time, temperature, speed }

    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Entry?
    @State private var problem: StepForm.Problem?
    private let text = ProtocolText()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 16) {
                        field("protocol.step.name") { entry("protocol.step.name", $form.name, .name, lines: 1...6) }
                        field("protocol.step.notes") { entry("protocol.step.notes", $form.notes, .notes, lines: 1...8) }
                        field("protocol.step.why") {
                            entry("protocol.step.why", $form.why, .why, lines: 1...8)
                            Text(Copy.text("protocol.step.why.hint")).font(.footnote).foregroundStyle(Look.faintInk)
                        }
                    }
                    .sketchCard()
                    VStack(alignment: .leading, spacing: 16) {
                        Text(Copy.text("protocol.step.optional")).font(.footnote).foregroundStyle(Look.faintInk)
                        time
                        temperature
                        speed
                    }
                    .sketchCard()
                    field("protocol.ready.title") {
                        let marks = form.toGetReady()
                        ReadyMarks(step: (try? form.step()) ?? ProtocolStep(name: form.name), marks: marks) { form.ready = $0 }
                    }
                    .sketchCard()
                    if let problem { ProblemLabel(text: words(problem)).sketchCard() }
                    Button(action: finish) { Text(Copy.text("protocol.done")).frame(maxWidth: .infinity) }
                        .buttonStyle(InkButtonStyle(isProminent: true))
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { PageBackground() }
            .foregroundStyle(Look.ink)
            .navigationTitle(Copy.text(isNew ? "protocol.step.new" : "protocol.step.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(Copy.text("protocol.cancel")) { dismiss() } }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(Copy.text("protocol.done")) { focus = nil }.fontWeight(.bold)
                }
            }
        }
        .tint(Look.accent)
        .interactiveDismissDisabled()
        .onAppear { if isNew { focus = .name } }
        .onChange(of: form) { problem = nil }
        .buzzes(.warning, trigger: problem) { _, new in new != nil }
    }

    private func finish() {
        do {
            done(try form.step())
            dismiss()
        } catch {
            problem = error
            AccessibilityNotification.Announcement(words(error)).post()
        }
    }

    private func words(_ problem: StepForm.Problem) -> String {
        switch problem {
        case .noName: Copy.text("protocol.problem.stepNoName")
        case .time: Copy.text("protocol.problem.time")
        case .temperature: Copy.text("protocol.problem.temperature")
        case .speed: Copy.text("protocol.problem.speed")
        }
    }

    // MARK: Fields

    @ViewBuilder private var time: some View {
        field("protocol.step.time") {
            if let waits = form.waits {
                WaitList(waits: Binding { waits } set: { form.set($0) })
            } else if let program = form.program {
                FactRow(facts: [text.timer(program)])
                Text(Copy.text("protocol.step.program.hint")).font(.footnote).foregroundStyle(Look.faintInk)
                Button(Copy.text("protocol.step.program.remove")) { form.program = nil }.buttonStyle(InkButtonStyle())
            } else {
                HStack(spacing: 10) {
                    number("protocol.step.time", $form.time, .time)
                    unit("protocol.step.time", TimeSpan.Unit.allCases, $form.timeUnit)
                }
                if !form.time.isBlank { AddTimerButton(title: "protocol.wait.another") { form.add($0) } }
            }
        }
    }

    private var temperature: some View {
        field("protocol.step.temperature") {
            HStack(spacing: 10) {
                // The decimal pad has no minus sign.
                number("protocol.step.temperature", $form.temperature, .temperature)
                    .keyboardType(.numbersAndPunctuation)
                Text(Temperature.Unit.celsius.rawValue).font(Look.number(.headline)).frame(minWidth: 92)
                    .accessibilityLabel(Copy.text("unit.°C.other"))
            }
        }
    }

    private var speed: some View {
        field("protocol.step.speed") {
            HStack(spacing: 10) {
                number("protocol.step.speed", $form.speed, .speed)
                // Changing the unit leaves the number alone. The two are not the same thing.
                unit("protocol.step.speed", StepForm.SpeedUnit.allCases, $form.speedUnit)
            }
        }
    }

    private func field(_ name: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Copy.text(name)).font(.headline).accessibilityHidden(true)
            content()
        }
    }

    private func entry(_ name: String, _ text: Binding<String>, _ entry: Entry, lines: ClosedRange<Int>) -> some View {
        TextField("", text: text, axis: .vertical)
            .lineLimit(lines)
            .autocorrectionDisabled()
            .focused($focus, equals: entry)
            .padding(.vertical, 12)
            .inkField(isFocused: focus == entry)
            .accessibilityLabel(Copy.text(name))
    }

    private func number(_ name: String, _ text: Binding<String>, _ entry: Entry) -> some View {
        TextField("", text: text)
            .font(Look.number(.title3))
            .monospacedDigit()
            .keyboardType(.decimalPad)
            .focused($focus, equals: entry)
            .inkField(isFocused: focus == entry)
            .accessibilityLabel(Copy.text(name))
    }

    private func unit<Unit: RawRepresentable & Hashable>(
        _ name: String, _ units: [Unit], _ choice: Binding<Unit>
    ) -> some View where Unit.RawValue == String {
        Menu {
            ForEach(units, id: \.self) { unit in
                Button(unit.rawValue) { choice.wrappedValue = unit }
                    .accessibilityLabel(Copy.text("unit.\(unit.rawValue).other"))
            }
        } label: {
            MenuLabel(text: choice.wrappedValue.rawValue)
        }
        .accessibilityLabel(Copy.text("protocol.step.unit", Copy.text(name)))
        .accessibilityValue(Copy.text("unit.\(choice.wrappedValue.rawValue).other"))
    }
}
