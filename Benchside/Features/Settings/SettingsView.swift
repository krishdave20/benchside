import SwiftUI

enum PageStyle: String, CaseIterable {
    case system, light, dark

    static let key = "page.style"

    /// Nil follows the phone.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

struct SettingsView: View {
    let voices: VoiceCatalog
    @AppStorage(PageStyle.key) private var style = PageStyle.system

    var body: some View {
        NavigationStack {
            List {
                Section(Copy.text("settings.look")) {
                    Picker(Copy.text("settings.look"), selection: $style) {
                        ForEach(PageStyle.allCases, id: \.self) { Text(Copy.text("settings.look.\($0.rawValue)")).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                .listRowBackground(Look.card)
                Section {
                    NavigationLink { VoicePicker(voices: voices) } label: {
                        LabeledContent(Copy.text("settings.voice"), value: voices.current?.name ?? "")
                    }
                }
                .listRowBackground(Look.card)
                Section(Copy.text("settings.about")) {
                    Text(Copy.text("settings.about.body"))
                    Text(Copy.text("settings.privacy"))
                }
                .listRowBackground(Look.card)
            }
            .foregroundStyle(Look.ink)
            .scrollContentBackground(.hidden)
            .background { PageBackground() }
            .navigationTitle(Copy.text("tab.settings"))
        }
    }
}
