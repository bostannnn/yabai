import FeatureReaderCore

/// Where a finger moves to go on from a page: against the reading direction, or up the strip in Scroll.
enum EpubEndSwipe { case Left, Right, Up }

func epubEndSwipe(continuous: Bool, rightToLeft: Bool) -> EpubEndSwipe {
    continuous ? .Up : rightToLeft ? .Right : .Left
}

/// The turn after the book's last page, which has no page to turn to. It is decided when the finger lifts, and
/// only for one finger that came down on the last page: the swipe that reaches that page must not close the book.
@MainActor final class EpubEndSwipeGesture {
    static let minDistance: Float = 48
    private static let dominanceRatio: Float = 1.2
    private static let longPressMillis: Int64 = 500
    private var down: ReaderPointerSample?
    private var from: EpubEndSwipe?
    private var moving = false

    /// `onward` is nil away from the last page, and wherever a drag means something else.
    func receive(_ samples: [ReaderPointerSample], onward: () -> EpubEndSwipe?) -> Bool {
        guard let down else {
            guard let first = samples.first(where: \.pressed) else { return false }
            down = first; from = onward(); moving = false
            if samples.count > 1 { from = nil }
            return false
        }
        if samples.count > 1 { from = nil }
        let finger = samples.first { $0.id == down.id }
        if let finger { move(finger, from: down) }
        guard samples.allSatisfy({ !$0.pressed }) else { return false }
        self.down = nil
        guard let swipe = from, let finger, swipe == onward() else { return false }
        let drag = finger.position - down.position
        switch swipe {
        case .Left: return goesOn(-drag.x, across: drag.y)
        case .Right: return goesOn(drag.x, across: drag.y)
        case .Up: return goesOn(-drag.y, across: drag.x)
        }
    }
    func cancel() { down = nil; from = nil }

    /// A finger that rested before it moved is selecting text.
    private func move(_ finger: ReaderPointerSample, from down: ReaderPointerSample) {
        guard !moving else { return }
        if finger.timeMillis - down.timeMillis > Self.longPressMillis { from = nil }
        moving = (finger.position - down.position).getDistance() > Self.minDistance / 4
    }
    private func goesOn(_ along: Float, across: Float) -> Bool {
        along > Self.minDistance && along >= abs(across) * Self.dominanceRatio
    }
}
