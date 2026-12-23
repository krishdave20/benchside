import Lexicon
import SwiftUI

/// The calculators on the Bench tab: the common ones, and a way to the rest.
struct CalculatorShelf: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            BenchTools().padding(.bottom, 10)
            Text(Copy.text("calc.bench.title"))
                .font(Look.title(.title2))
                .accessibilityAddTraits(.isHeader)
            CalculatorGrid(calculators: Calculator.common)
            NavigationLink(value: CalculatorPage.all) {
                Text(Copy.text("calc.all")).frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(isProminent: true))
        }
        .foregroundStyle(Look.ink)
    }
}

enum CalculatorPage: Hashable {
    case all
    case group(Calculator.Group)
    case one(Calculator)
}

extension View {
    func calculatorPages(lexicon: LabLexicon) -> some View {
        navigationDestination(for: CalculatorPage.self) { page in
            switch page {
            case .all: CalculatorList()
            case .group(let group): CalculatorGroupPage(group: group)
            case .one(let calculator): CalculatorView(calculator: calculator, lexicon: lexicon)
            }
        }
        .benchToolPages(lexicon: lexicon)
    }
}

struct CalculatorGrid: View {
    let calculators: [Calculator]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: typeSize.isAccessibilitySize ? 1 : 2),
            spacing: 12
        ) {
            ForEach(calculators) { calculator in
                NavigationLink(value: CalculatorPage.one(calculator)) {
                    HStack(spacing: 10) {
                        Image(systemName: calculator.symbol)
                            .foregroundStyle(Look.accent)
                            .frame(width: 26)
                            .accessibilityHidden(true)
                        Text(Copy.text("calc.name.\(calculator.rawValue)"))
                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(InkButtonStyle())
            }
        }
    }
}

struct CalculatorList: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                ForEach(Calculator.Group.allCases) { group in
                    VStack(alignment: .leading, spacing: 12) {
                        Text(Copy.text("calc.group.\(group.rawValue)"))
                            .font(Look.title(.title3))
                            .accessibilityAddTraits(.isHeader)
                        CalculatorGrid(calculators: group.members)
                    }
                }
            }
            .padding(20)
        }
        .background { PageBackground() }
        .foregroundStyle(Look.ink)
        .navigationTitle(Copy.text("calc.title"))
    }
}
