import Foundation

/// Something the person says is running low. The app never puts anything here by itself, because it
/// does not know how much is left.
struct LowItem: Identifiable, Codable, Hashable, Sendable {
    var id = UUID()
    var name: String
    var day: CalendarDay
    /// Such as how many, or the catalog number. Items saved before have none.
    var note: String?
}
