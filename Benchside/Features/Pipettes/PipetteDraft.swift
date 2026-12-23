import Foundation

/// A pipette that is being typed in. No views, so tests reach it.
struct PipetteDraft: Equatable, Identifiable {
    enum Problem: String, Error, CaseIterable {
        case noRange, unreadable, notPositive, upsideDown
        /// Nothing would tell this one from one that is already saved.
        case twin
    }

    var name = ""
    var smallest = ""
    var largest = ""
    /// One unit for both ends.
    var unit = Volume.Unit.microliters
    /// Stays empty until somebody picks one.
    var color: Pipette.Color?
    let id: UUID
    let isNew: Bool

    init() {
        id = UUID()
        isNew = true
    }

    init(_ pipette: Pipette, locale: Locale = .autoupdatingCurrent) {
        id = pipette.id
        isNew = false
        name = pipette.name ?? ""
        color = pipette.color
        unit = PipetteText.unit(pipette)
        smallest = NumberEntry.text(pipette.smallest.value(in: unit), locale: locale)
        largest = NumberEntry.text(pipette.largest.value(in: unit), locale: locale)
    }

    func pipette(among others: [Pipette], locale: Locale = .autoupdatingCurrent) throws -> Pipette {
        guard let low = smallest.nilIfBlank, let high = largest.nilIfBlank else { throw Problem.noRange }
        guard let low = NumberEntry.read(low, locale: locale), let high = NumberEntry.read(high, locale: locale)
        else { throw Problem.unreadable }
        guard low > 0, high > 0 else { throw Problem.notPositive }
        guard low < high else { throw Problem.upsideDown }
        let pipette = Pipette(id: id, name: name.nilIfBlank, smallest: Volume(low, unit), largest: Volume(high, unit), color: color)
        guard !others.contains(where: { $0.id != id && $0.looksLike(pipette) }) else { throw Problem.twin }
        return pipette
    }
}
