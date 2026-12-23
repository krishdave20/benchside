import SwiftUI

/// The pages behind the menu in My stocks. They stay out of the way until somebody opens one.
enum ShelfPage: String, CaseIterable, Identifiable {
    case kits, low

    var id: Self { self }

    var title: String { Copy.text("shelf.page.\(rawValue)") }

    var symbol: String {
        switch self {
        case .kits: "shippingbox"
        case .low: "list.bullet"
        }
    }
}

struct ShelfPageButtons: View {
    @Binding var page: ShelfPage?

    var body: some View {
        ForEach(ShelfPage.allCases) { choice in
            Button(choice.title, systemImage: choice.symbol) { page = choice }
        }
    }
}

extension View {
    func shelfPages(_ page: Binding<ShelfPage?>) -> some View {
        navigationDestination(item: page) { page in
            switch page {
            case .kits: KitsView()
            case .low: LowListView()
            }
        }
    }
}
