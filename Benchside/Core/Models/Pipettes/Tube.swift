import Foundation

/// Something the person mixes in, by how much it holds. A flask counts too.
struct Tube: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    var size: Volume

    init(id: UUID = UUID(), size: Volume) {
        self.id = id
        self.size = size
    }
}
