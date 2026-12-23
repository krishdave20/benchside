import SwiftUI

/// Taps and buzzes under the finger, which can be turned off in Settings. They are on at first.
/// Alerts from a timer come from the phone and follow the phone's own settings.
enum Haptics {
    static let offKey = "hapticsOff"
    static var isOn: Bool { !UserDefaults.standard.bool(forKey: offKey) }
}

/// The same three forms as SwiftUI's `sensoryFeedback`, which does not know about the switch. Use
/// these in its place.
extension View {
    func buzzes(_ feedback: SensoryFeedback, trigger: some Equatable) -> some View {
        sensoryFeedback(trigger: trigger) { _, _ in Haptics.isOn ? feedback : nil }
    }

    func buzzes<Trigger: Equatable>(
        _ feedback: SensoryFeedback, trigger: Trigger, condition: @escaping (Trigger, Trigger) -> Bool
    ) -> some View {
        sensoryFeedback(trigger: trigger) { Haptics.isOn && condition($0, $1) ? feedback : nil }
    }

    func buzzes<Trigger: Equatable>(
        trigger: Trigger, _ feedback: @escaping (Trigger, Trigger) -> SensoryFeedback?
    ) -> some View {
        sensoryFeedback(trigger: trigger) { Haptics.isOn ? feedback($0, $1) : nil }
    }
}
