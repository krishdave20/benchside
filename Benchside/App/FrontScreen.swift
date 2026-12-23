import UIKit

/// What covers the tabs. SwiftUI only knows about the sheets of one view at a time, and this has to
/// know about any of them.
@MainActor enum FrontScreen {
    static var isCovered: Bool { root?.presentedViewController != nil }

    /// A message on top of whatever is there, without closing it.
    static func say(_ title: String, _ body: String, button: String) {
        var front = root
        while let above = front?.presentedViewController { front = above }
        let alert = UIAlertController(title: title, message: body, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: button, style: .default))
        front?.present(alert, animated: true)
    }

    private static var root: UIViewController? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController
    }
}
