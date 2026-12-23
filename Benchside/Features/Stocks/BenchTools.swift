import Lexicon
import SwiftUI

/// Things to use at the bench that are not calculators. They sit above the calculators.
enum BenchTool: String, CaseIterable, Identifiable, Hashable {
    case stocks, recipes, kits, low, labels, reference
    var id: String { rawValue }

    var labware: Labware.Kind {
        switch self {
        case .stocks: .bottle
        case .recipes, .reference: .flask
        case .kits: .centrifuge
        case .labels: .tube
        case .low: .clipboard
        }
    }
}

struct BenchTools: View {
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Side by side, or stacked when the words need the width.
        let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            // Only two fit here. The others are in Tools.
            ForEach([BenchTool.stocks, .reference]) { tool in
                NavigationLink(value: tool) {
                    HStack(spacing: 10) {
                        Labware(kind: tool.labware, isStill: true).frame(width: 44, height: 54)
                        Text(Copy.text("tool.\(tool.rawValue)"))
                            .font(Look.title(.headline))
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: 84)
                }
                .buttonStyle(InkButtonStyle())
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    func benchToolPages(lexicon: LabLexicon) -> some View {
        navigationDestination(for: BenchTool.self) { tool in
            switch tool {
            case .stocks: StocksView(lexicon: lexicon)
            case .recipes: RecipesView(lexicon: lexicon)
            case .kits: KitsView()
            case .low: LowListView()
            case .labels: TubeLabelsView()
            case .reference: ReferencePage(lexicon: lexicon)
            }
        }
    }
}
