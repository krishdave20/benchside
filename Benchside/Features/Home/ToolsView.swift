import Lexicon
import SwiftUI

enum HomePage: Hashable {
    case tools
}

/// Everything to work something out with. The calculators used last come first.
struct ToolsView: View {
    @AppStorage(RecentCalculators.key) private var saved = ""

    var body: some View {
        let recent = RecentCalculators.read(saved)
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                // My stocks, and tubes and plates, go here: `BenchTools()`.
                if !recent.isEmpty { section("tools.recent", recent) }
                ForEach(Calculator.Group.allCases) { group in
                    let rest = group.members.filter { !recent.contains($0) }
                    if !rest.isEmpty { section("calc.group.\(group.rawValue)", rest) }
                }
            }
            .padding(20)
        }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("home.tools"))
    }

    private func section(_ title: String, _ calculators: [Calculator]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(Copy.text(title)).font(Look.title(.title3)).accessibilityAddTraits(.isHeader)
            CalculatorGrid(calculators: calculators)
        }
    }
}

extension View {
    /// The pages the Bench tab opens. It makes the calculator pages itself, to note which was used.
    func homePages(lexicon: LabLexicon) -> some View {
        navigationDestination(for: HomePage.self) { _ in ToolsView() }
            .navigationDestination(for: CalculatorPage.self) { page in
                switch page {
                case .all: ToolsView()
                case .one(let calculator):
                    CalculatorView(calculator: calculator, lexicon: lexicon).onAppear {
                        let defaults = UserDefaults.standard
                        let saved = defaults.string(forKey: RecentCalculators.key) ?? ""
                        defaults.set(RecentCalculators.adding(calculator, to: saved), forKey: RecentCalculators.key)
                    }
                }
            }
    }
}
