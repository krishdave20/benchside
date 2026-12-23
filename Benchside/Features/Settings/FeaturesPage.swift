import SwiftUI

/// What the app can do today. A feature joins this list when it works, and not before.
///
/// Extras have their switches under this list, all off at first.
enum Feature: String, CaseIterable, Identifiable {
    case sessions, protocols, calculators, voice, timers, stocks, notes

    /// Where it is: a tab, or a page that opens on top of this one.
    enum Place {
        case tab(AppTab), tools, stocks
    }

    var id: String { rawValue }

    var place: Place {
        switch self {
        case .sessions, .voice: .tab(.bench)
        case .protocols: .tab(.protocols)
        case .calculators: .tools
        case .timers: .tab(.timers)
        case .stocks: .stocks
        case .notes: .tab(.notebook)
        }
    }

    var symbol: String {
        switch self {
        case .sessions: "flask"
        case .protocols: "list.clipboard"
        case .calculators: "function"
        case .voice: "mic"
        case .timers: "timer"
        case .stocks: "waterbottle"
        case .notes: "square.and.pencil"
        }
    }
}

struct FeaturesPage: View {
    let open: (AppTab) -> Void

    var body: some View {
        SettingsScroll(title: "settings.features") {
            RuledRows(items: Feature.allCases) { row($0) }.buttonStyle(PressStyle())
            SettingsSection(title: "extras.title") {
                Text(Copy.text("extras.body"))
                ExtrasPicker()
            }
        }
    }

    @ViewBuilder private func row(_ feature: Feature) -> some View {
        switch feature.place {
        case .tab(let tab): Button { open(tab) } label: { label(feature) }
        case .tools: NavigationLink(value: HomePage.tools) { label(feature) }
        case .stocks: NavigationLink(value: BenchTool.stocks) { label(feature) }
        }
    }

    private func label(_ feature: Feature) -> some View {
        HStack(spacing: 0) {
            Image(systemName: feature.symbol)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Look.accent)
                .frame(width: 38)
                .padding(.trailing, 12)
                .accessibilityHidden(true)
            SettingsText(
                title: Copy.text("feature.\(feature.rawValue)"), text: Copy.text("feature.\(feature.rawValue).body"))
        }
        .contentShape(Rectangle())
    }
}
