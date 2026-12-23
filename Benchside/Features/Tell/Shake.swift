import UIKit

extension Conversation.Phase {
    /// Something is read back, asked or wrong. The person deals with that first.
    var needsAnswer: Bool {
        switch self {
        case .proposed, .asking, .refused, .suggested, .askingTime, .askingNote, .choosing, .thing, .ready: true
        case .idle, .answered, .done, .notAvailable, .notice: false
        }
    }
}

extension Notification.Name {
    static let phoneWasShaken = Notification.Name("phoneWasShaken")
}

/// SwiftUI has no shake of its own. iOS tells the window, after any text field had its turn.
extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionEnded(motion, with: event)
        if motion == .motionShake { NotificationCenter.default.post(name: .phoneWasShaken, object: nil) }
    }
}
