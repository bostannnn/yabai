import SwiftUI
#if os(iOS)
import QuartzCore
#endif

/// Elapsed seconds from the latest start. A finger can stop the clock between any two frames.
@MainActor protocol PileClock: AnyObject {
    func start(_ frame: @escaping @MainActor (TimeInterval) -> Void)
    func stop()
}

@MainActor private final class PileFrameClock: PileClock {
    #if os(iOS)
    private var link: CADisplayLink?
    // CADisplayLink retains its target. The target owns only the weak-state callback, never the driver.
    @MainActor private final class Target: NSObject {
        let origin = CACurrentMediaTime()
        let frame: @MainActor (TimeInterval) -> Void

        init(_ frame: @escaping @MainActor (TimeInterval) -> Void) { self.frame = frame }

        @objc func tick(_ link: CADisplayLink) {
            frame(max(0, link.targetTimestamp - origin))
        }
    }

    func start(_ frame: @escaping @MainActor (TimeInterval) -> Void) {
        stop()
        let link = CADisplayLink(target: Target(frame), selector: #selector(Target.tick(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
    }
    #else
    private var timer: Timer?

    func start(_ frame: @escaping @MainActor (TimeInterval) -> Void) {
        stop()
        let origin = ProcessInfo.processInfo.systemUptime
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { _ in
            MainActor.assumeIsolated { frame(ProcessInfo.processInfo.systemUptime - origin) }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }
    #endif
}

@MainActor @Observable public final class AppCoverPileState {
    public private(set) var count: Int
    public private(set) var front: Int
    public private(set) var settled: Int
    public private(set) var isMoving = false

    // Only the drawing layers read these. A change of position alone must never invalidate a title or a cover.
    public private(set) var position: Float
    public var lean: Float { position - Float(pileRound(position)) }
    public func distance(_ index: Int) -> Float { pileDistance(index, position, count) }
    private(set) var opacity: Float = 1
    private(set) var fade: Fade?
    struct Fade {
        let from, to: Int
        let share: Float
    }

    private let clock: any PileClock
    @ObservationIgnored private var goal: Int
    @ObservationIgnored private var held: Float
    @ObservationIgnored private var dragging = false
    @ObservationIgnored var reduceMotion = false {
        didSet {
            if oldValue != reduceMotion && isMoving { show(settled) }
        }
    }

    public convenience init(count: Int, front: Int = 0) {
        self.init(count: count, front: front, clock: PileFrameClock())
    }

    init(count: Int, front: Int = 0, clock: any PileClock) {
        let book = max(0, min(front, max(1, count) - 1))
        self.clock = clock
        self.count = max(0, count)
        self.front = book
        settled = book
        goal = book
        position = Float(book)
        held = Float(book)
    }

    // A disappearing pile must also remove its link or timer from the run loop.
    isolated deinit { clock.stop() }

    func around(_ book: Int) -> Int { pileBook(book, count) }

    public func show(_ index: Int) {
        goal = max(0, min(index, max(1, count) - 1))
        finish()
    }

    public func turnTo(_ index: Int) {
        turnBy(pileRound(pileDistance(index, Float(goal), count)))
    }

    public func turnBy(_ books: Int) {
        guard count > 1, books != 0 else { return }
        let to = goal &+ books
        settle(pileGoesRound(count) ? to : around(to), speed: 0)
    }

    func counts(_ books: Int) {
        let newCount = max(0, books)
        guard newCount != count else { return }
        let keep = settled
        count = newCount
        show(keep)
    }

    package func drag(_ books: Float) {
        guard count > 1 else { return }
        if !dragging {
            clock.stop()
            dragging = true
            held = position
            if !isMoving { isMoving = true }
        }
        held = pileDragged(held, books, count)
        if !reduceMotion { place(held) }
    }

    func release(speed: Float, flick: Float) {
        guard dragging else { return }
        let to = pileGoal(goal, held, speed, flick, count)
        settle(to, speed: to == goal ? 0 : min(9, max(-9, speed)))
    }

    private func place(_ value: Float) {
        position = value
        let book = around(pileRound(value))
        if front != book { front = book }
    }

    private func finish() {
        clock.stop()
        dragging = false
        goal = around(goal)
        if settled != goal { settled = goal }
        held = Float(goal)
        place(held)
        fade = nil
        opacity = 1
        if isMoving { isMoving = false }
    }

    private func settle(_ to: Int, speed: Float) {
        dragging = false
        goal = to
        let destination = around(to)
        if settled != destination { settled = destination }
        if !isMoving { isMoving = true }
        if reduceMotion {
            guard front != destination else { return finish() }
            let start = front
            let initialOpacity = opacity
            clock.start { [weak self] elapsed in
                self?.crossfade(from: start, to: destination, initialOpacity: initialOpacity, elapsed: elapsed)
            }
        } else {
            let start = Double(position)
            let end = Double(to)
            guard start != end || speed != 0 else { return finish() }
            clock.start { [weak self] elapsed in
                guard let self else { return }
                let spring = AppMotion.coverTurn
                let value = spring.value(fromValue: start, toValue: end, initialVelocity: Double(speed), time: elapsed)
                let velocity = spring.velocity(fromValue: start, toValue: end, initialVelocity: Double(speed), time: elapsed)
                if abs(value - end) <= 0.001 && abs(velocity) <= 0.001 {
                    finish()
                } else {
                    place(Float(value))
                }
            }
        }
    }

    private func crossfade(from: Int, to: Int, initialOpacity: Float, elapsed: TimeInterval) {
        let out = Double(AppMotion.screenFadeOutMillis) / 1000
        let incoming = Double(AppMotion.screenFadeInMillis) / 1000
        guard elapsed < out + incoming else { return finish() }
        fade = Fade(from: from, to: to, share: Float(elapsed / (out + incoming)))
        if elapsed < out {
            opacity = initialOpacity * Float(1 - elapsed / out)
        } else {
            if front != to { place(Float(to)) }
            opacity = Float((elapsed - out) / incoming)
        }
    }
}

public extension View {
    func appCoverPileSwipe(_ state: AppCoverPileState, coverWidth: CGFloat) -> some View {
        modifier(PileSwipe(state: state, step: max(1, coverWidth * 0.8)))
    }

    func appCoverPileAccessibility(_ state: AppCoverPileState, describe: @escaping (Int) -> String) -> some View {
        modifier(PileAccessibility(state: state, describe: describe))
    }
}

/// Where a drag is. Not observed: a finger's samples have nothing to redraw here.
@MainActor private final class PileTrack {
    var axis = AppScrubDirection.undecided
    var previous: CGFloat = 0
}

private struct PileSwipe: ViewModifier {
    @Environment(\.layoutDirection) private var direction
    @State private var track = PileTrack()
    let state: AppCoverPileState
    let step: CGFloat

    private func books(_ points: CGFloat) -> Float {
        Float(points / step) * (direction == .rightToLeft ? 1 : -1)
    }

    func body(content: Content) -> some View {
        content.contentShape(Rectangle()).modifier(AppHorizontalScrub(began: { _ in
            track.axis = .undecided
            // A fade has nothing to catch, and holding it would keep the covers half faded.
            if state.isMoving && !state.reduceMotion { state.drag(0) }
        }, moved: { start, point in
            // One book doesn't turn. Its window gives the drag to the page at once.
            guard state.count > 1 else { return .vertical }
            if track.axis == .undecided {
                track.axis = SliderScrub.direction(track.axis, from: start, to: point)
                track.previous = point.x
            }
            if track.axis == .horizontal {
                state.drag(books(point.x - track.previous))
                track.previous = point.x
            }
            return track.axis
        }, ended: { _, velocity in
            state.release(speed: track.axis == .horizontal ? books(velocity) : 0, flick: Float(250 / step))
        }, cancelled: {
            state.release(speed: 0, flick: Float(250 / step))
        }))
    }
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
