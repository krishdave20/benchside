import Lexicon
import SwiftUI

enum HomePage: Hashable {
    case tools, plan, pipettes, masterMix
}

/// Things to work something out with. The calculators sit behind their groups, so the page stays
/// short, and the last two used are one tap away.
struct ToolsView: View {
    @AppStorage(RecentCalculators.key) private var saved = ""
    @Environment(ProfileKeeper.self) private var keeper

    var body: some View {
        let recent = Array(RecentCalculators.read(saved).prefix(2))
        let work = keeper.profile.work
        ScrollView {
            VStack(alignment: .leading, spacing: 34) {
                InkSheet(items: ToolRow.all) { row in
                    switch row {
                    case .tool(let tool): NavigationLink(value: tool) { label("tool.\(tool.rawValue)", tool.labware) }
                    case .masterMix: NavigationLink(value: HomePage.masterMix) { label("mix.title", .tube) }
                    }
                }
                if !recent.isEmpty {
                    section(Copy.text("tools.recent")) { CalculatorRows(calculators: recent) }
                } else if !work.isEmpty {
                    section(Copy.text("account.work")) { CalculatorRows(calculators: Array(Calculator.first(for: work).prefix(2))) }
                }
                section(Copy.text("calc.title")) {
                    InkSheet(items: Calculator.Group.inOrder(for: work)) { group in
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

    private func label(_ key: String, _ labware: Labware.Kind) -> some View {
        InkRow(title: Copy.text(key)) { Labware(kind: labware, isStill: true).frame(height: 46) }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(Look.title(.title2)).accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

/// The first sheet on the page. The master mix is no `BenchTool`, because those are listed in
/// Settings too.
private enum ToolRow: Identifiable {
    case tool(BenchTool), masterMix

    static let all = BenchTool.allCases.map(ToolRow.tool) + [.masterMix]

    var id: String {
        switch self {
        case .tool(let tool): tool.id
        case .masterMix: "masterMix"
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
            case .pipettes: PipettesView()
            case .masterMix: MasterMixView()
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
