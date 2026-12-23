import Lexicon
import SwiftUI

enum HomePage: Hashable {
    case tools, plan, pipettes, masterMix, plates, rotor, benchMath, count, fun
    /// One plate, to go back to.
    case plate(UUID)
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
                InkSheet(items: BenchTool.allCases) { tool in
                    NavigationLink(value: tool) { label("tool.\(tool.rawValue)", tool.labware) }
                }
                section(Copy.text("tools.bench")) {
                    InkSheet(items: AtBench.allCases) { tool in
                        NavigationLink(value: tool.page) { label("\(tool.rawValue).title", tool.labware) }
                    }
                }
                if !recent.isEmpty {
                    section(Copy.text("tools.recent")) { CalculatorRows(calculators: recent) }
                } else if !work.isEmpty {
                    section(Copy.text("account.work")) { CalculatorRows(calculators: Array(Calculator.first(for: work).prefix(2))) }
                }
                section(Copy.text("calc.title")) {
                    InkSheet(items: CalculatorRow.all(for: work)) { row in
                        switch row {
                        case .line: NavigationLink(value: HomePage.benchMath) { InkRow(title: Copy.text("math.title"), symbol: "equal") }
                        case .group(let group):
                            NavigationLink(value: CalculatorPage.group(group)) {
                                InkRow(title: Copy.text("calc.group.\(group.rawValue)"), symbol: group.symbol)
                            }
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

/// What is used while the pipette is in your hand. They are no `BenchTool`, because those are the
/// things on the shelf. The raw value starts the name of the title in the string files.
private enum AtBench: String, CaseIterable, Identifiable {
    case plate, mix, rotor, count
    var id: Self { self }

    var page: HomePage {
        switch self {
        case .plate: .plates
        case .mix: .masterMix
        case .rotor: .rotor
        case .count: .count
        }
    }

    var labware: Labware.Kind {
        switch self {
        case .plate: .plate
        case .mix: .tube
        case .rotor: .timer
        case .count: .clipboard
        }
    }
}

/// The line for any sum, and then the groups.
private enum CalculatorRow: Identifiable {
    case line
    case group(Calculator.Group)

    /// The groups that fit the person's own work come first.
    static func all(for work: Set<BenchWork>) -> [CalculatorRow] { [line] + Calculator.Group.inOrder(for: work).map { .group($0) } }

    var id: String {
        switch self {
        case .line: "line"
        case .group(let group): group.rawValue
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
        case .dna, .cloning, .spins: .tube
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
            case .plates: PlatesPage()
            case .plate(let id): PlatePage(id: id)
            case .rotor: RotorView()
            case .benchMath: BenchMathView()
            case .count: CountView()
            case .fun: FunPage()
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
