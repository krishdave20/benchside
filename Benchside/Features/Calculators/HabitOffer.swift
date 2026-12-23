import SwiftUI

/// Under an empty field: the value the person often uses there. It says that it is a suggestion, and
/// goes in when it is tapped.
struct HabitOffer: View {
    let line: FormLine
    @Binding var form: CalculatorForm
    // Read here, so clearing or turning them off in Settings also reaches a calculator that is open.
    @AppStorage(Habits.key) private var saved = Data()
    @AppStorage(Habits.offKey) private var isOff = false

    var body: some View {
        if !isOff, form.calculator.hasHabit(line.field), let found = form.suggestion(for: line, from: .read(saved)) {
            Button { form.use(found.value, for: line) } label: {
                Label(Copy.text("calc.habit", words(found.value), String(found.times)), systemImage: "plus.circle")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Look.accent)
            .accessibilityLabel(Copy.text("calc.habit", words(found.value, spoken: true), String(found.times)))
            .accessibilityHint(Copy.text("calc.habit.hint"))
        }
    }

    /// The number and unit exactly as they will stand in the field: 1000 µL, and not 1 mL.
    private func words(_ value: Habits.Value, spoken: Bool = false) -> String {
        let number = NumberEntry.text(value.number)
        guard line.field != .splitRatio, let unit = line.units.first(where: { $0.symbol == value.unit }) else { return number }
        if spoken { return QuantityText().spoken(unit.value(value.number), field: line.field) }
        // 1X and 5% are written closed up, as everywhere in the app.
        let gap = unit.symbol == "X" || unit.symbol.hasPrefix("%") ? "" : " "
        return number + gap + unit.symbol.trimmingCharacters(in: ["-"])
    }
}

/// The switch for the suggestions, and a way to clear them. For Settings.
struct HabitChoices: View {
    @AppStorage(Habits.key) private var saved = Data()
    @AppStorage(Habits.offKey) private var isOff = false
    @State private var isAsking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Toggle(isOn: Binding(get: { !isOff }, set: { isOff = !$0 })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Copy.text("habits.switch"))
                    Text(Copy.text("habits.body")).font(.subheadline).foregroundStyle(Look.faintInk)
                }
            }
            .tint(Look.accent)
            if !Habits.read(saved).isEmpty {
                Button(Copy.text("habits.clear")) { isAsking = true }.buttonStyle(InkButtonStyle())
            }
        }
        .confirmationDialog(Copy.text("habits.clear.title"), isPresented: $isAsking, titleVisibility: .visible) {
            Button(Copy.text("habits.clear.yes"), role: .destructive) { Habits.forget() }
            Button(Copy.text("habits.clear.no"), role: .cancel) {}
        }
        .buzzes(.selection, trigger: isOff)
    }
}
