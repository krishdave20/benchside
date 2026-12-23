import Foundation

/// Something the person wants on the Bench screen. Only its name is kept here, so a pinned bottle is
/// always the bottle as it is now.
enum Pin: Hashable {
    case savedProtocol(UUID), calculator(Calculator), bottle(UUID), note(UUID)

    /// Such as `bottle:` and an ID. Nil for a kind that this version does not have.
    init?(_ text: String) {
        let parts = text.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return nil }
        let id = UUID(uuidString: parts[1])
        switch parts[0] {
        case "protocol": guard let id else { return nil }; self = .savedProtocol(id)
        case "bottle": guard let id else { return nil }; self = .bottle(id)
        case "note": guard let id else { return nil }; self = .note(id)
        case "calculator": guard let calculator = Calculator(rawValue: parts[1]) else { return nil }; self = .calculator(calculator)
        default: return nil
        }
    }

    var text: String {
        switch self {
        case .savedProtocol(let id): "protocol:\(id.uuidString)"
        case .bottle(let id): "bottle:\(id.uuidString)"
        case .note(let id): "note:\(id.uuidString)"
        case .calculator(let calculator): "calculator:\(calculator.rawValue)"
        }
    }
}

/// The pins in the order they were made, kept as text in the settings.
struct PinList: Equatable {
    /// No dot in it. SwiftUI does not notice changes to a key that has one.
    static let key = "benchPins"
    /// Few enough to read at a glance.
    static let most = 3

    private(set) var pins: [Pin]

    init(_ saved: String) {
        var seen: Set<Pin> = []
        pins = saved.split(separator: ",").compactMap { Pin(String($0)) }.filter { seen.insert($0).inserted }
    }

    var text: String { pins.map(\.text).joined(separator: ",") }

    /// Without the pins whose thing was deleted. They no longer show or take up a place. If the
    /// deletion is undone, the pin is back too.
    func only(_ exists: (Pin) -> Bool) -> PinList {
        var list = self
        list.pins = pins.filter(exists)
        return list
    }

    func contains(_ pin: Pin) -> Bool { pins.contains(pin) }
    func hasRoom(for pin: Pin) -> Bool { contains(pin) || pins.count < Self.most }

    /// Pins it, or unpins it. A full list stays as it is.
    func toggling(_ pin: Pin) -> PinList {
        guard hasRoom(for: pin) else { return self }
        var list = self
        if contains(pin) { list.pins.removeAll { $0 == pin } } else { list.pins.append(pin) }
        return list
    }
}
