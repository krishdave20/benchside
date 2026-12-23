import SwiftUI

/// His name, the page, the color of buttons, the icon and how lively it all is. The flask himself is on
/// the first page of Settings.
struct LookPage: View {
    @AppStorage(PageStyle.key) private var style = PageStyle.system
    @AppStorage(PaperStyle.key) private var paper = PaperStyle.grid
    @AppStorage(LittleMovements.key) private var littleMovements = true
    @AppStorage(LittleSounds.key) private var littleSounds = false
    @AppStorage(Haptics.offKey) private var hapticsOff = false

    var body: some View {
        SettingsScroll(title: "settings.look") {
            SettingsSection(title: "look.name") { FlaskNameField() }
            SettingsSection(title: "look.page") { choices("look.page", $style, PageStyle.allCases) }
            SettingsSection(title: "look.paper") { choices("look.paper", $paper, PaperStyle.allCases) }
            SettingsSection(title: "look.accent") { accents }
            if UIApplication.shared.supportsAlternateIcons { SettingsSection(title: "look.icon") { AppIconPicker() } }
            SettingsSection(title: "look.chatty") { ChattyPicker() }
            SettingsSection(title: "look.fun") {
                VStack(spacing: 20) {
                    fun("look.moves", $littleMovements)
                    fun("look.haptics", Binding(get: { !hapticsOff }, set: { hapticsOff = !$0 }))
                    fun("look.sounds", $littleSounds)
                }
                .sketchCard()
            }
        }
        .buzzes(.selection, trigger: picked)
    }

    /// Named as well as shown, so nobody has to tell the colors apart by eye.
    private var accents: some View {
        InkSheet(items: AccentChoice.allCases) { choice in
            ChoiceRow(isChosen: choice == Accent.shared.choice) { Accent.shared.choice = choice } label: {
                HStack(spacing: 14) {
                    SketchCircle().fill(choice.color).overlay { SketchCircle().stroke(Look.ink, lineWidth: 2) }
                        .frame(width: 30, height: 30)
                        .accessibilityHidden(true)
                    Text(Copy.text("look.accent.\(choice.rawValue)"))
                }
            }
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

    private var picked: [String] { [style.rawValue, paper.rawValue, Accent.shared.choice.rawValue] }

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
