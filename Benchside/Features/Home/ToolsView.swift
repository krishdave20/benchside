import Lexicon
import SwiftUI

enum HomePage: Hashable {
    case tools, plan
}

/// Things to work something out with. The calculators sit behind their groups, so the page stays
/// short, and the last two used are one tap away.
struct ToolsView: View {
    @AppStorage(RecentCalculators.key) private var saved = ""

    var body: some View {
        let recent = Array(RecentCalculators.read(saved).prefix(2))
        ScrollView {
            VStack(alignment: .leading, spacing: 34) {
                InkSheet(items: BenchTool.allCases) { tool in
                    NavigationLink(value: tool) {
                        InkRow(title: Copy.text("tool.\(tool.rawValue)")) {
                            Labware(kind: tool.labware, isStill: true).frame(height: 46)
                        }
                    }
                }
                if !recent.isEmpty { section(Copy.text("tools.recent")) { CalculatorRows(calculators: recent) } }
                section(Copy.text("calc.title")) {
                    InkSheet(items: Calculator.Group.allCases) { group in
                        NavigationLink(value: CalculatorPage.group(group)) {
                            InkRow(title: Copy.text("calc.group.\(group.rawValue)"), symbol: group.symbol)
                        }
                    }
                }
            }
            .buttonStyle(PressStyle())
            .padding(20)
        }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("home.tools"))
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

private struct CalculatorRows: View {
    let calculators: [Calculator]

    var body: some View {
        InkSheet(items: calculators) { calculator in
            NavigationLink(value: CalculatorPage.one(calculator)) {
                InkRow(title: Copy.text("calc.name.\(calculator.rawValue)"), symbol: calculator.symbol)
            }
        }
        .buttonStyle(PressStyle())
    }
}

/// The calculators of one group, with a drawing and a line to go with them.
struct CalculatorGroupPage: View {
    let group: Calculator.Group

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                VStack(spacing: 14) {
                    Labware(kind: group.labware, mood: .happy).frame(height: 116)
                    Text(Copy.text("calc.group.line.\(group.rawValue)"))
                        .font(.system(.title3, design: .serif))
                        .foregroundStyle(Look.faintInk)
                        .multilineTextAlignment(.center)
                }
                CalculatorRows(calculators: group.members)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
        }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("calc.group.\(group.rawValue)"))
    }
}

private extension Calculator.Group {
    var labware: Labware.Kind {
        switch self {
        case .solutions: .bottle
        case .dna, .spins: .tube
        case .cultures: .flask
        case .cells: .plate
        }
    }
}

extension View {
    /// The pages the Bench tab opens. It makes the calculator pages itself, to note which was used.
    func homePages(lexicon: LabLexicon) -> some View {
        navigationDestination(for: HomePage.self) { page in
            switch page {
            case .tools: ToolsView()
            case .plan: DayPlanView()
            }
        }
            .navigationDestination(for: CalculatorPage.self) { page in
                switch page {
                case .all: ToolsView()
                case .group(let group): CalculatorGroupPage(group: group)
                case .one(let calculator):
                    CalculatorView(calculator: calculator, lexicon: lexicon).onAppear {
                        let defaults = UserDefaults.standard
                        let saved = defaults.string(forKey: RecentCalculators.key) ?? ""
                        defaults.set(RecentCalculators.adding(calculator, to: saved), forKey: RecentCalculators.key)
                    }
                }
            }
            .benchToolPages(lexicon: lexicon)
    }
}
