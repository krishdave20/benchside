import SwiftUI
import UIKit

/// Feels taps and drags for a drawing, inside a page that scrolls.
///
/// A SwiftUI drag cannot turn a touch down once it sees which way the finger goes, so it would take
/// scrolling away from the page. UIKit asks first, in `gestureRecognizerShouldBegin`. VoiceOver does
/// not use this layer: whatever is under it needs its own labels and actions.
struct DragPad: UIViewRepresentable {
    /// Whether anything can be touched here. Elsewhere the touch goes to the page.
    let isTouchable: (CGPoint) -> Bool
    /// Asked once per drag, with where it began and which way it goes. False lets the page scroll.
    let begin: (CGPoint, CGVector) -> Bool
    let move: (CGSize) -> Void
    /// False if the system took the touch away.
    let end: (Bool) -> Void
    let tap: (CGPoint) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(pad: self) }

    func makeUIView(context: Context) -> TouchView {
        let view = TouchView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.panned))
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped)))
        view.isTouchable = isTouchable
        return view
    }

    func updateUIView(_ view: TouchView, context: Context) {
        context.coordinator.pad = self
        view.isTouchable = isTouchable
    }

    final class TouchView: UIView {
        var isTouchable: (CGPoint) -> Bool = { _ in false }
        override func point(inside point: CGPoint, with event: UIEvent?) -> Bool { isTouchable(point) }
    }

    @MainActor final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var pad: DragPad
        init(pad: DragPad) { self.pad = pad }

        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let pan = gesture as? UIPanGestureRecognizer, let view = pan.view else { return true }
            let (now, moved, speed) = (pan.location(in: view), pan.translation(in: view), pan.velocity(in: view))
            return pad.begin(CGPoint(x: now.x - moved.x, y: now.y - moved.y), CGVector(dx: speed.x, dy: speed.y))
        }

        /// The page waits for the answer above before it scrolls. The swipe back from the edge of the
        /// screen never waits.
        func gestureRecognizer(
            _ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            other is UIPanGestureRecognizer && !(other is UIScreenEdgePanGestureRecognizer)
        }

        @objc func panned(_ pan: UIPanGestureRecognizer) {
            let moved = pan.translation(in: pan.view)
            switch pan.state {
            case .began, .changed: pad.move(CGSize(width: moved.x, height: moved.y))
            case .ended: pad.end(true)
            case .cancelled, .failed: pad.end(false)
            default: break
            }
        }

        @objc func tapped(_ tap: UITapGestureRecognizer) { pad.tap(tap.location(in: tap.view)) }
    }
}
