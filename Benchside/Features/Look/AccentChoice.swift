import SwiftUI

/// The color of buttons and of anything else that can be pressed. Each has a light and a dark pair,
/// and a test checks that all of them can be read on paper, on a card and under a button's words.
enum AccentChoice: String, CaseIterable, Identifiable {
    case rust, blue, green, plum, pink

    var id: Self { self }

    /// No dot in it. SwiftUI does not notice changes to a key that has one.
    static let key = "accentChoice"

    var hex: (light: UInt32, dark: UInt32) {
        switch self {
        case .rust: (0xBF3D17, 0xFFD666)
        case .blue: (0x1F5C9E, 0x9CCBFF)
        case .green: (0x1C6B43, 0xA6E8B0)
        case .plum: (0x74398A, 0xE3B8F2)
        case .pink: (0xAD2560, 0xFFB0CB)
        }
    }

    /// Made once each, because every button on screen asks.
    private static let colors = Dictionary(uniqueKeysWithValues: allCases.map { ($0, Look.pair($0.hex.light, $0.hex.dark)) })
    var color: Color { Self.colors[self] ?? Look.signal }
}

/// The accent in use. It works like `Jokes`: any screen that reads the color is drawn again when
/// another one is picked, and no screen has to ask.
final class Accent: Observable, Sendable {
    static let shared = Accent()
    private let registrar = ObservationRegistrar()

    var choice: AccentChoice {
        get {
            registrar.access(self, keyPath: \.choice)
            return UserDefaults.standard.string(forKey: AccentChoice.key).flatMap(AccentChoice.init) ?? .rust
        }
        set {
            registrar.withMutation(of: self, keyPath: \.choice) {
                UserDefaults.standard.set(newValue.rawValue, forKey: AccentChoice.key)
            }
        }
    }
}
