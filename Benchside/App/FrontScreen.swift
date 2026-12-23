import UIKit

/// What covers the tabs. SwiftUI only knows about the sheets of one view at a time, and this has to
/// know about any of them.
@MainActor enum FrontScreen {
    static var isCovered: Bool { root?.presentedViewController != nil }
    /// Something is open on top of what covers the tabs.
    static var isCoveredTwice: Bool { root?.presentedViewController?.presentedViewController != nil }
    static var isClosing: Bool { root?.presentedViewController?.isBeingDismissed == true }

    /// Whether the page in front has the keyboard up or anything typed on it. Pages that are not on
    /// screen are not in the window, so they don't count.
    static var hasWriting: Bool {
        func hasWriting(_ view: UIView) -> Bool {
            if view.isHidden { return false }
            if let field = view as? UITextField { return field.isFirstResponder || field.text?.isEmpty == false }
            // Text that can only be selected is one of these too.
            if let page = view as? UITextView, page.isEditable { return page.isFirstResponder || !page.text.isEmpty }
            return view.subviews.contains(where: hasWriting)
        }
        return root?.view.map(hasWriting) ?? false
    }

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
