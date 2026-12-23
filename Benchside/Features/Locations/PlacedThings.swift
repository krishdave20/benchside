import Foundation

/// Something in a location. The location only knows its id.
enum PlacedThing {
    case bottle(Stock)
    case kit(ReagentKit)

    var name: String {
        switch self {
        case .bottle(let stock): stock.name
        case .kit(let kit): kit.name
        }
    }
}

/// Looks through every list that the locations hold.
@MainActor struct PlacedThings {
    let shelf: ItemKeeper<Stock>
    let lab: LabThings

    subscript(id: UUID) -> PlacedThing? { shelf[id].map(PlacedThing.bottle) ?? lab.kits[id].map(PlacedThing.kit) }

    func name(_ id: UUID) -> String { self[id]?.name ?? "?" }
}

extension [ReagentKit] {
    var byName: [ReagentKit] { sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending } }
}
