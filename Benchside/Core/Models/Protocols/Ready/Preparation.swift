import Foundation

/// Something to get ready before a step, such as ice or a heat block. It comes from what the protocol
/// says, or from the person. It never says how to do it.
struct Preparation: Hashable, Codable, Sendable, Identifiable {
    enum Kind: String, Hashable, Codable, CaseIterable, Sendable { case ice, heat, chill, thaw, warmUp, other }

    var kind: Kind
    /// What the step calls it, such as "heat block".
    var thing: String?
    /// The part of the step this was found in, word for word.
    var quote: String?
    /// The person's own words. They are shown in place of the rest.
    var own: String?

    /// The same thing on the same step has the same one, each time it is found.
    var id: String { [kind.rawValue, thing, quote, own].map { $0 ?? "" }.joined(separator: "|") }

    /// The step's own temperature, if it can only belong to this.
    func temperature(of step: ProtocolStep) -> Temperature? {
        guard own == nil, let temperature = step.temperature else { return nil }
        switch kind {
        case .heat, .warmUp: return Preparation.isWarm(temperature) ? temperature : nil
        case .chill: return Preparation.isCold(temperature) ? temperature : nil
        case .ice, .thaw, .other: return nil
        }
    }

    // From 20 to 25 °C is a room, and needs nothing.
    static func isWarm(_ temperature: Temperature) -> Bool { temperature.value(in: .celsius) > 25 }
    static func isCold(_ temperature: Temperature) -> Bool { temperature.value(in: .celsius) < 20 }
}

extension ProtocolStep {
    /// What to get ready for this step: the person's list if they changed it, or what the step says.
    var toGetReady: [Preparation] { ready ?? PreparationFinder.find(in: self) }
}
