import SwiftUI

/// Paper, page color and the flask. The flask at the top shows each change as it is made.
struct LookPage: View {
    @AppStorage(PageStyle.key) private var style = PageStyle.system
    @AppStorage(PaperStyle.key) private var paper = PaperStyle.grid
    @AppStorage(FlaskLiquid.key) private var liquid = FlaskLiquid.copperSulfate
    @AppStorage(FlaskOutfit.key) private var outfit = FlaskOutfit.none
    @State private var isPleased = false
    @State private var taps = 0

    var body: some View {
        List {
            Section {
                ErlenOnBench(taps: $taps, height: 150, mood: isPleased ? .happy : .calm).onThePage()
            }
            Section {
                choices("look.page", $style, PageStyle.allCases)
            } header: { SettingsHeader("look.page") }
            .listRowBackground(Look.card)
            Section {
                choices("look.paper", $paper, PaperStyle.allCases)
            } header: { SettingsHeader("look.paper") }
            .listRowBackground(Look.card)
            Section {
                Picker(Copy.text("look.liquid"), selection: $liquid) {
                    ForEach(FlaskLiquid.allCases, id: \.self) { swatch($0).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } header: { SettingsHeader("look.liquid") }
            .listRowBackground(Look.card)
            Section {
                choices("look.outfit", $outfit, FlaskOutfit.allCases)
            } header: { SettingsHeader("look.outfit") }
            .listRowBackground(Look.card)
            Section { jokes } header: { SettingsHeader("look.fun") }
            .listRowBackground(Look.card)
        }
        .settingsPage("settings.look")
        .sensoryFeedback(.selection, trigger: picked)
        // A new choice cancels the last smile and starts another.
        .task(id: picked) { await smile() }
    }

    private var jokes: some View {
        VStack(spacing: 20) {
            fun("look.jokes", Binding(get: { Jokes.shared.isOn }, set: { Jokes.shared.isOn = $0 }))
            // The plain lines have nothing to turn down.
            fun("look.loud", Binding(get: { Jokes.shared.isLoud }, set: { Jokes.shared.isLoud = $0 }))
                .disabled(!Jokes.shared.isOn)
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

    private var picked: [String] { [style.rawValue, paper.rawValue, liquid.rawValue, outfit.rawValue] }

    private func smile() async {
        // A trick can put on a hat of its own, which would hide the choice just made.
        taps = 0
        isPleased = true
        try? await Task.sleep(for: .seconds(2))
        if !Task.isCancelled { isPleased = false }
    }

    private func choices<Choice: Hashable & RawRepresentable>(
        _ name: String, _ selection: Binding<Choice>, _ all: [Choice]
    ) -> some View where Choice.RawValue == String {
        Picker(Copy.text(name), selection: selection) {
            ForEach(all, id: \.self) { Text(Copy.text("\(name).\($0.rawValue)")).tag($0) }
        }
        .pickerStyle(.inline)
        .labelsHidden()
    }

    /// The color has its name next to it, so nobody has to tell two of them apart by eye.
    private func swatch(_ liquid: FlaskLiquid) -> some View {
        HStack(spacing: 12) {
            Circle().fill(liquid.color)
                .overlay { Circle().stroke(Look.ink, lineWidth: 2) }
                .frame(width: 26, height: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.text("look.liquid.\(liquid.rawValue)"))
                Text(Copy.text("look.liquid.\(liquid.rawValue).color"))
                    .font(.subheadline)
                    .foregroundStyle(Look.faintInk)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
