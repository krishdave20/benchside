import Foundation

/// The library of protocols is a keeper of saved protocols, with these ways to change it.
extension ItemKeeper where Item == SavedProtocol {
    @discardableResult func add(_ content: ProtocolContent) throws -> UUID {
        let item = SavedProtocol(bench: try BenchProtocol(content))
        put(item)
        return item.id
    }

    /// Everything changed at once is one new version.
    func edit(_ id: UUID, _ change: (inout ProtocolContent) -> Void) throws {
        guard var item = self[id] else { return }
        if try item.bench.edit(change) { put(item) }
    }

    /// The copy starts without a star. `name` turns a count into a name for it.
    @discardableResult func duplicate(_ id: UUID, name: (Int) -> String) throws -> UUID? {
        guard let item = self[id] else { return nil }
        let copy = SavedProtocol(bench: try item.bench.copy(named: items.freeName(name)))
        put(copy)
        return copy.id
    }

    /// Opens a starter as the person's own copy. If they already have one, that is the one opened.
    @discardableResult func open(_ starter: Starter) throws -> UUID {
        if let copy = items.first(where: { $0.origin?.starter == starter.id }) { return copy.id }
        var item = SavedProtocol(bench: try BenchProtocol(starter.content))
        item.origin = .init(
            starter: starter.id, version: starter.version, source: starter.source, content: starter.content)
        put(item)
        return item.id
    }

    /// Puts back what the starter said when it was opened, as a new version.
    func restore(_ id: UUID) throws {
        guard let origin = self[id]?.origin else { return }
        try edit(id) { $0 = origin.content }
    }

    func toggleFavorite(_ id: UUID) {
        guard var item = self[id] else { return }
        item.isFavorite.toggle()
        put(item)
    }
}
