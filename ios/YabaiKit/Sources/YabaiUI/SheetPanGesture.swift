#if os(iOS)
import SwiftUI
import UIKit

/// A ScrollView can win against a SwiftUI ancestor drag. Observe its vertical
/// pan simultaneously and let the sheet consume only travel past the top.
struct SheetPanGesture: UIGestureRecognizerRepresentable {
    let enabled: Bool
    let sideDirection: CGFloat
    let headerBottom: CGFloat
    /// Answers whether the sheet is what moves.
    let changed: (CGFloat, CGFloat, Bool?) -> Bool
    let ended: (CGFloat) -> Void
    let cancelled: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        context.coordinator.side = sideDirection != 0
        context.coordinator.headerBottom = headerBottom
        pan.isEnabled = enabled
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) {
        context.coordinator.side = sideDirection != 0
        context.coordinator.headerBottom = headerBottom
        if pan.isEnabled != enabled { pan.isEnabled = enabled }
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        let delta = pan.translation(in: nil)
        let translation = sideDirection == 0 ? delta.y : delta.x * sideDirection
        switch pan.state {
        case .began, .changed:
            let scroll = context.coordinator.scroll
            let atTop = scroll.map { $0.contentOffset.y + $0.adjustedContentInset.top <= 0.5 }
            if sideDirection == 0 && atTop == true && translation > 0 { context.coordinator.pinTop() }
            if changed(translation, pan.location(in: nil).y - delta.y, atTop) { context.coordinator.endPresses(besides: pan) }
        case .ended:
            context.coordinator.reset()
            let speed = pan.velocity(in: nil)
            ended(sideDirection == 0 ? speed.y : speed.x * sideDirection)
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
        var side = false
        var headerBottom: CGFloat = 0
        weak var scroll: UIScrollView?
        private weak var touch: UITouch?
        private var restoreBounce = false

        // Track the touched scroll view. A panel may contain several separate lists.
        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            reset()
            self.touch = touch
            // The body owns horizontal gestures (sliders, covers and navigation).
            if side { return touch.location(in: nil).y <= headerBottom }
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

        /// A button travels with the sheet, so the finger never leaves it and lifting would press it.
        /// Switching a recognizer off and on ends what it follows.
        func endPresses(besides pan: UIGestureRecognizer) {
            for other in touch?.gestureRecognizers ?? [] where other !== pan && other.isEnabled {
                if other is UIPanGestureRecognizer || other.view is UIWindow { continue }
                other.isEnabled = false
                other.isEnabled = true
            }
            touch = nil
        }

        func reset() {
            if restoreBounce { scroll?.bounces = true }
            restoreBounce = false
            scroll = nil
            touch = nil
        }

        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let pan = gesture as? UIPanGestureRecognizer else { return false }
            let v = pan.velocity(in: nil)
            return side ? abs(v.x) > abs(v.y) : abs(v.y) > abs(v.x)
        }

        func gestureRecognizer(_ gesture: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
#endif
