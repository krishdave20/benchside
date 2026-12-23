import Foundation

/// The bottle somebody took for one material of a run, as its label was then. It may be renamed,
/// refilled or thrown out later, and the record keeps what was used.
///
/// Saved as JSON under these names. New properties have to be optional.
struct UsedBottle: Identifiable, Hashable, Codable, Sendable {
    let material: Material.ID
    /// As the protocol called it.
    let materialName: String
    let bottle: Stock.ID
    let name: String
    /// Nil if the label gave none.
    let concentration: LabelConcentration?
    /// Whatever else the label says, such as a lot number.
    let note: String?
    let made: CalendarDay?
    let expires: CalendarDay?
    let at: Date

    /// One bottle for each material.
    var id: Material.ID { material }

    init(_ stock: Stock, for material: Material, at date: Date) {
        self.material = material.id
        materialName = material.name.trimmed
        bottle = stock.id
        name = stock.name
        concentration = stock.concentration
        note = stock.note?.nilIfBlank
        made = stock.made
        expires = stock.expires
        at = date
    }
}

/// What was ticked off and picked on a protocol's page, for the run that starts next.
struct Prepared: Hashable, Sendable {
    /// Named like `FollowedRun.gotReady`.
    var gotReady: Set<String> = []
    var bottles: [UsedBottle] = []
}

extension [UsedBottle] {
    /// Nil takes the bottle away again.
    mutating func set(_ bottle: UsedBottle?, for material: Material.ID) {
        let index = firstIndex { $0.material == material }
        switch (index, bottle) {
        case (let index?, let bottle?): self[index] = bottle
        case (let index?, nil): remove(at: index)
        case (nil, let bottle?): append(bottle)
        case (nil, nil): break
        }
    }
}

extension FollowedRun {
    /// Takes along what was prepared, except for materials that are not in the protocol any more.
    func with(_ prepared: Prepared?) -> FollowedRun {
        guard let prepared else { return self }
        let materials = Set(run.original.materials.map(\.id))
        var item = self
        let ticks = prepared.gotReady.filter { id in materials.contains { $0.uuidString == id } }
        let bottles = prepared.bottles.filter { materials.contains($0.material) }
        if !ticks.isEmpty { item.gotReady = (gotReady ?? []).union(ticks) }
        if !bottles.isEmpty { item.bottles = bottles }
        return item
    }
}
