import SwiftUI

/// Page color, paper, and the switches for the fun. The flask is on the first page of Settings.
struct LookPage: View {
    @AppStorage(PageStyle.key) private var style = PageStyle.system
    @AppStorage(PaperStyle.key) private var paper = PaperStyle.grid
    @AppStorage(LittleMovements.key) private var littleMovements = true

    var body: some View {
        SettingsScroll(title: "settings.look") {
            SettingsSection(title: "look.page") { choices("look.page", $style, PageStyle.allCases) }
            SettingsSection(title: "look.paper") { choices("look.paper", $paper, PaperStyle.allCases) }
            SettingsSection(title: "look.fun") { jokes.sketchCard() }
        }
        .sensoryFeedback(.selection, trigger: picked)
    }

    private var jokes: some View {
        VStack(spacing: 20) {
            fun("look.jokes", Binding(get: { Jokes.shared.isOn }, set: { Jokes.shared.isOn = $0 }))
            // The plain lines have nothing to turn down.
            fun("look.loud", Binding(get: { Jokes.shared.isLoud }, set: { Jokes.shared.isLoud = $0 }))
                .disabled(!Jokes.shared.isOn)
            fun("look.moves", $littleMovements)
        }
    }

    private func fun(_ name: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.text(name))
                Text(Copy.text("\(name).detail")).font(.subheadline).foregroundStyle(Look.faintInk)
            }
        }
        .tint(Look.accent)
    }

    private var picked: [String] { [style.rawValue, paper.rawValue] }

    private func choices<Choice: Identifiable & Equatable & RawRepresentable>(
        _ name: String, _ selection: Binding<Choice>, _ all: [Choice]
    ) -> some View where Choice.RawValue == String {
        InkSheet(items: all, hasIcon: false) { choice in
            ChoiceRow(isChosen: choice == selection.wrappedValue) { selection.wrappedValue = choice } label: {
                Text(Copy.text("\(name).\(choice.rawValue)"))
            }
        }
    }
}
