import SwiftUI

/// Which unit a calculator starts with. Nothing already worked out changes.
struct UnitsPage: View {
    @State private var units = UsualUnits.saved()

    var body: some View {
        SettingsScroll(title: "settings.units") {
            Text(Copy.text("units.body"))
            SettingsSection(title: "units.volume") { choices($units.volume, UsualUnits.volumes.map(\.rawValue)) }
            SettingsSection(title: "units.concentration") {
                choices(
                    $units.concentration,
                    UsualUnits.molarConcentrations.map(\.rawValue) + UsualUnits.massConcentrations.map(\.rawValue))
            }
            SettingsSection(title: "units.mass") { choices($units.mass, UsualUnits.masses.map(\.rawValue)) }
            SettingsSection(title: "habits.title") { HabitChoices().sketchCard() }
        }
        .onChange(of: units) { units.save() }
        .buzzes(.selection, trigger: units)
    }

    private struct Choice: Identifiable {
        /// Nil is up to the calculator.
        let symbol: String?
        var id: String { symbol ?? "" }
    }

    private func choices(_ picked: Binding<String?>, _ symbols: [String]) -> some View {
        InkSheet(items: [Choice(symbol: nil)] + symbols.map { Choice(symbol: $0) }, hasIcon: false) { choice in
            ChoiceRow(isChosen: choice.symbol == picked.wrappedValue) { picked.wrappedValue = choice.symbol } label: {
                Text(choice.symbol ?? Copy.text("units.any"))
                    .accessibilityLabel(choice.symbol.map { Copy.text("unit.\($0).other") } ?? Copy.text("units.any"))
            }
        }
    }
}
