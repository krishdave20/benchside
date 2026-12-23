import SwiftUI

/// The playful movements, which can be turned off in Settings. Drawings then stay still, the same as
/// with Reduce Motion. Anything playful asks `staysStill`, and nothing else.
enum LittleMovements {
    static let key = "littleMovements"
}

extension EnvironmentValues {
    /// Set once, in `RootView`, from the saved choice.
    @Entry var littleMovements = true

    /// Reduce Motion always wins.
    var staysStill: Bool { accessibilityReduceMotion || !littleMovements }
}
