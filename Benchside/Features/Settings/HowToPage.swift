import SwiftUI

/// The parts of the app, each with a few steps to follow and some things to say.
///
/// A part joins when it works, and not before. The tests make sure that every phrase here is understood.
enum HowTo: String, CaseIterable, Identifiable {
    case voice, day, sessions, protocols, timers, calculators, stocks, notes

    /// Where it is: a tab, or a page that opens on top of this one.
    enum Place {
        case tab(AppTab), page(HomePage), stocks
    }

    var id: String { rawValue }
    var title: String { Copy.text("howto.\(rawValue)") }
    var body: String { Copy.text("howto.\(rawValue).body") }
    /// As many as there are texts for, so a step is added in one place.
    var steps: [String] { Self.list("howto.\(rawValue).step") }
    var phrases: [String] { Self.list("howto.\(rawValue).say") }

    static var start: [String] { list("howto.start") }

    private static func list(_ key: String) -> [String] {
        Array((1...).lazy.map { Copy.lookup("\(key).\($0)") }.prefix { $0 != nil }.compactMap(\.self))
    }

    var place: Place {
        switch self {
        case .sessions, .voice: .tab(.bench)
        case .day: .page(.plan)
        case .protocols: .tab(.protocols)
        case .calculators: .page(.tools)
        case .timers: .tab(.timers)
        case .stocks: .stocks
        case .notes: .tab(.notebook)
        }
    }

    var symbol: String {
        switch self {
        case .voice: "mic"
        case .day: "calendar.day.timeline.left"
        case .sessions: "flask"
        case .protocols: "list.clipboard"
        case .calculators: "function"
        case .timers: "timer"
        case .stocks: "waterbottle"
        case .notes: "square.and.pencil"
        }
    }
}

struct HowToPage: View {
    var body: some View {
        SettingsScroll(title: "settings.howto") {
            SettingsSection(title: "howto.start") { NumberedSteps(steps: HowTo.start) }
            SettingsSection(title: "howto.parts") {
                RuledRows(items: HowTo.allCases) { part in
                    NavigationLink(value: part) { label(part) }
                }
                .buttonStyle(PressStyle())
            }
        }
    }

    private func label(_ part: HowTo) -> some View {
        HStack(spacing: 0) {
            Image(systemName: part.symbol)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Look.accent)
                .iconColumn(38)
                .padding(.trailing, 12)
                .accessibilityHidden(true)
            SettingsText(title: part.title, text: part.body)
            Image(systemName: "chevron.forward")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Look.faintInk)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }
}

/// One part: what to do, what to say, and a button that goes there.
struct HowToPartPage: View {
    let part: HowTo
    let open: (AppTab) -> Void

    var body: some View {
        SettingsScroll(title: "howto.\(part.rawValue)") {
            NumberedSteps(steps: part.steps)
            SettingsSection(title: "howto.say") {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(part.phrases, id: \.self) { phrase in
                        Text("\"\(phrase)\"").font(.system(.title3, design: .serif).italic())
                    }
                }
            }
            door.buttonStyle(InkButtonStyle(isProminent: true))
        }
    }

    @ViewBuilder private var door: some View {
        switch part.place {
        case .tab(let tab): Button { open(tab) } label: { doorLabel }
        case .page(let page): NavigationLink(value: page) { doorLabel }
        case .stocks: NavigationLink(value: BenchTool.stocks) { doorLabel }
        }
    }

    private var doorLabel: some View { Text(Copy.text("howto.\(part.rawValue).open")).frame(maxWidth: .infinity) }
}

private struct NumberedSteps: View {
    let steps: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text("\(index + 1)")
                        .font(Look.title(.title2))
                        .foregroundStyle(Look.accent)
                        .iconColumn(30)
                        .padding(.trailing, 10)
                    Text(step).frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
