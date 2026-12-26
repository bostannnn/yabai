import SwiftUI

public extension View {
    func appCoverPileSwipe(_ state: AppCoverPileState, coverWidth: CGFloat) -> some View {
        modifier(PileSwipe(state: state, width: max(1, coverWidth))).modifier(PileTicks(state: state))
    }

    func appCoverPileAccessibility(_ state: AppCoverPileState, describe: @escaping (Int) -> String) -> some View {
        modifier(PileAccessibility(state: state, describe: describe))
    }
}

/// Where a drag is. Not observed: a finger's samples have nothing to redraw here.
@MainActor private final class PileTrack {
    var axis = AppScrubDirection.undecided
    var previous: CGFloat = 0
    var slop: CGFloat = 0
    var moved: TimeInterval = 0
}

private struct PileSwipe: ViewModifier {
    @Environment(\.layoutDirection) private var direction
    @State private var track = PileTrack()
    let state: AppCoverPileState
    let width: CGFloat

    private func covers(_ points: CGFloat) -> Float {
        Float(points / width) * (direction == .rightToLeft ? 1 : -1)
    }

    func body(content: Content) -> some View {
        content.contentShape(Rectangle()).modifier(AppHorizontalScrub(began: { start in
            track.axis = .undecided
            track.previous = start.x
            // A fade has nothing to catch, and holding it would keep the covers half faded.
            if state.swipe == .old && state.isMoving && !state.reduceMotion { state.drag(0) }
        }, moved: { start, point in
            // One book doesn't turn. Its window gives the drag to the page at once.
            guard state.count > 1 else { return .vertical }
            return state.swipe == .old ? step(start, point) : pull(start, point)
        }, ended: { _, velocity in
            guard state.swipe != .old else {
                return state.release(speed: track.axis == .horizontal ? covers(velocity) / 0.8 : 0, flick: Float(250 / (width * 0.8)))
            }
            // UIKit keeps the last speed of a finger that then lay still.
            let still = ProcessInfo.processInfo.systemUptime - track.moved > 0.08
            state.letGo(speed: still ? 0 : covers(velocity) / pileStep, landing: landing)
        }, cancelled: {
            if state.swipe == .old { state.release(speed: 0, flick: Float(250 / (width * 0.8))) }
            else { state.letGo(speed: 0, landing: landing) }
        }))
    }

    private func books(_ points: CGFloat) -> Float { Float(points / width) / pileStep }
    private var landing: PileLanding {
        PileLanding(flick: books(250), gentle: state.swipe == .throwing ? books(800) : nil)
    }

    private func pull(_ start: CGPoint, _ point: CGPoint) -> AppScrubDirection {
        let way = point.x - start.x
        if track.axis == .undecided {
            track.axis = pileDirection(way, point.y - start.y)
            guard track.axis == .horizontal else { return track.axis }
            track.slop = min(pileSlop, max(-pileSlop, way))
            state.take()
        }
        guard track.axis == .horizontal else { return track.axis }
        if abs(point.x - track.previous) >= 1 {
            track.previous = point.x
            track.moved = ProcessInfo.processInfo.systemUptime
        }
        state.pull(covers(pileTravel(way, slop: track.slop)))
        return .horizontal
    }

    private func step(_ start: CGPoint, _ point: CGPoint) -> AppScrubDirection {
        if track.axis == .undecided {
            track.axis = SliderScrub.direction(track.axis, from: start, to: point)
            track.previous = point.x
        }
        if track.axis == .horizontal {
            state.drag(covers(point.x - track.previous) / 0.8)
            track.previous = point.x
        }
        return track.axis
    }
}

/// Apart from the gesture: a tick must not build it again under the finger.
private struct PileTicks: ViewModifier {
    let state: AppCoverPileState
    func body(content: Content) -> some View { content.sensoryFeedback(.selection, trigger: state.ticks) }
}

private struct PileAccessibility: ViewModifier {
    let state: AppCoverPileState
    let describe: (Int) -> String

    func body(content: Content) -> some View {
        let book = state.settled
        let count = state.count
        let element = content.accessibilityElement(children: .ignore)
        if count > 1 {
            element.accessibilityValue(Text(verbatim: "\(describe(book)), \(book + 1) of \(count)"))
                .accessibilityAdjustableAction { direction in
                    let current = state.settled
                    let value = Float(current) + (direction == .increment ? 1 : -1)
                    let to = pileAdjusted(current, value, state.count)
                    if current != to { state.turnTo(to) }
                }
        } else {
            element.accessibilityValue(Text(verbatim: count == 1 ? describe(0) : ""))
        }
    }
}
