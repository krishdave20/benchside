import Foundation
import Observation

/// Whether the app jokes, and how loudly. With jokes off, `Copy` swaps each funny line for its plain
/// version. With loud off, the joke stays and `Calm` turns it down. No screen has to ask.
///
/// `@Observable` cannot be used here, because text is also read away from the main thread. This does
/// by hand what it would write: a screen that reads any text is drawn again when the switch moves.
final class Jokes: Observable, Sendable {
    static let shared = Jokes()
    static let offKey = "jokesOff"
    static let quietKey = "jokesQuiet"
    private let registrar = ObservationRegistrar()

    var isOn: Bool {
        get {
            registrar.access(self, keyPath: \.isOn)
            return !UserDefaults.standard.bool(forKey: Self.offKey)
        }
        set {
            registrar.withMutation(of: self, keyPath: \.isOn) {
                UserDefaults.standard.set(!newValue, forKey: Self.offKey)
            }
        }
    }

    /// "WHAT is beeping?!?!" when on, and "What is beeping?" when off.
    var isLoud: Bool {
        get {
            registrar.access(self, keyPath: \.isLoud)
            return !UserDefaults.standard.bool(forKey: Self.quietKey)
        }
        set {
            registrar.withMutation(of: self, keyPath: \.isLoud) {
                UserDefaults.standard.set(!newValue, forKey: Self.quietKey)
            }
        }
    }
}
