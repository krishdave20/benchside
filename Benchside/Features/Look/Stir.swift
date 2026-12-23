import SwiftUI

/// Liquid that has been swirled, or had something dropped in it. The drawing works out the rest from
/// the clock, so nothing has to count.
struct Stir: Equatable {
    /// How far the flask leans, in degrees. After `releasedAt` it is how far it leaned.
    var lean = 0.0
    var releasedAt: Date?
    /// What was in the flask before the new color.
    var oldColor: Color?
    var pouredAt: Date?

    static let settles: TimeInterval = 2

    var isMoving: Bool { lean != 0 || pouredAt != nil }

    /// The slope of the surface. It stays level while the flask leans, then rocks until it is still.
    func slope(at date: Date) -> Double {
        let full = -tan(lean * .pi / 180) * 1.7
        guard let releasedAt else { return full }
        let time = max(0, date.timeIntervalSince(releasedAt))
        return time > Self.settles ? 0 : full * exp(-2.6 * time) * cos(10 * time)
    }

    /// How far the new color has spread: 0 is not at all, 1 is all of it.
    func spread(at date: Date) -> Double {
        guard let pouredAt else { return 1 }
        return min(1, max(0, date.timeIntervalSince(pouredAt) / 1.3))
    }
}

/// The same at one moment, for the drawing.
struct StirMoment {
    var slope = 0.0
    var spread = 1.0
    var oldColor: Color?
}
