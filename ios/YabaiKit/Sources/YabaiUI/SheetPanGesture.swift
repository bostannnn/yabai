#if os(iOS)
import SwiftUI
import UIKit

/// A ScrollView can win against a SwiftUI ancestor drag. Observe its vertical
/// pan simultaneously and let the sheet consume only travel past the top.
struct SheetPanGesture: UIGestureRecognizerRepresentable {
    let enabled: Bool
    let changed: (CGFloat, CGFloat, Bool?) -> Void
    let ended: (CGFloat) -> Void
    let cancelled: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        pan.isEnabled = enabled
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) {
        if pan.isEnabled != enabled { pan.isEnabled = enabled }
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        let translation = pan.translation(in: nil).y
        switch pan.state {
        case .began, .changed:
            let scroll = context.coordinator.scroll
            let atTop = scroll.map { $0.contentOffset.y + $0.adjustedContentInset.top <= 0.5 }
            if atTop == true && translation > 0 { context.coordinator.pinTop() }
            changed(translation, pan.location(in: nil).y - translation, atTop)
        case .ended:
            context.coordinator.reset()
            ended(pan.velocity(in: nil).y)
        case .cancelled, .failed:
            context.coordinator.reset()
            cancelled()
        default: break
        }
    }

    static func dismantleUIGestureRecognizer(_ pan: UIPanGestureRecognizer, coordinator: Coordinator) {
        coordinator.reset()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        weak var scroll: UIScrollView?
        private var restoreBounce = false

        // Track the touched scroll view. A panel may contain several separate lists.
        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            reset()
            var view = touch.view
            while let current = view, current !== gesture.view {
                if let list = current as? UIScrollView, list.isScrollEnabled,
                   list.alwaysBounceVertical || list.contentSize.height >= list.bounds.height {
                    scroll = list
                    break
                }
                view = current.superview
            }
            return true
        }

        func pinTop() {
            guard let scroll, scroll.bounces else { return }
            restoreBounce = true
            scroll.bounces = false
        }

        func reset() {
            if restoreBounce { scroll?.bounces = true }
            restoreBounce = false
            scroll = nil
        }

        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let pan = gesture as? UIPanGestureRecognizer else { return false }
            let v = pan.velocity(in: nil)
            return abs(v.y) > abs(v.x)
        }

        func gestureRecognizer(_ gesture: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
#endif
