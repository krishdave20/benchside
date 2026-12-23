import Foundation

/// Whether a shake opens the sheet. The switch in Settings turns it off for good.
struct ShakeRule: Equatable {
    /// No dot in it. SwiftUI does not notice changes to a key that has one.
    static let key = "shakeToTell"

    var isOn: Bool
    /// Shake to Undo in the phone's own Accessibility settings. Whoever turned that off does not want
    /// shakes to do things.
    var isAllowedByPhone: Bool
    /// A sheet, a question or a warning is in front.
    var isCovered: Bool
    /// Something is typed on the page, or the keyboard is up.
    var hasWriting: Bool
    /// Erlen is listening, or waits for an answer.
    var isAsking: Bool

    var opens: Bool { isOn && isAllowedByPhone && !isCovered && !hasWriting && !isAsking }
}
