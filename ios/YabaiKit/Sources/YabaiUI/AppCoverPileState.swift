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

/// How the pile answers a finger. The trial app compares them on a phone; one stays.
public enum AppCoverPileSwipe: Sendable {
    case old, deck, throwing
    /// The app's. The owner's choice goes here.
    public static let standard = AppCoverPileSwipe.throwing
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
    /// 0: the books lie on each other. 1: they stand clear, so that a cover can stay under the finger.
    private(set) var spread: Float = 0
    /// Counts the books a swipe brings to the front.
    private(set) var ticks = 0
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
    @ObservationIgnored public var swipe = AppCoverPileSwipe.old {
        didSet { if oldValue != swipe { show(settled) } }
    }
    private struct Finger {
        let hold: PileHold
        let from: Float
        let goal: Int
        var position: Float
    }
    @ObservationIgnored private var finger: Finger?
    @ObservationIgnored private var swiped = false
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
        finger = nil
        swiped = false
        finish()
    }

    public func turnTo(_ index: Int) {
        turnBy(pileRound(pileDistance(index, Float(goal), count)))
    }

    public func turnBy(_ books: Int) {
        guard count > 1, books != 0 else { return }
        let to = goal &+ books
        finger = nil
        swiped = false
        settle(pileGoesRound(count) ? to : around(to), speed: 0)
    }

    public func restock(books: Int, front: Int) {
        let next = max(0, books)
        if count != next { count = next }
        show(front)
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

    /// The finger takes the pile where it is and as open as it is. Until now it went on by itself.
    func take() { take(at: 0) }

    private func take(at travel: Float) {
        guard count > 1 else { return }
        // A fade has nothing to hold. It runs to its end, and the finger counts from there.
        if !reduceMotion { clock.stop() }
        let start = reduceMotion ? Float(goal) : position
        finger = Finger(hold: PileHold(position: start, spread: reduceMotion ? 1 : spread, count: count),
                        from: travel, goal: goal, position: start)
        swiped = true
        if !isMoving { isMoving = true }
    }

    /// The finger's whole way since it took the pile, in cover widths, towards the next book.
    package func pull(_ travel: Float) {
        guard count > 1 else { return }
        if finger == nil { take(at: travel) }
        guard let finger else { return }
        let pulled = finger.hold.pulled(travel - finger.from, count)
        self.finger?.position = pulled.position
        guard !reduceMotion else { return }
        spread = pulled.spread
        place(pulled.position)
    }

    func letGo(speed: Float, landing: PileLanding) {
        guard let finger else { return }
        self.finger = nil
        let to = landing.book(goal: finger.goal, start: pileHeld(finger.hold.position, count),
                              position: finger.position, speed: speed, count: count)
        settle(to, speed: speed)
    }

    private func place(_ value: Float) {
        position = value
        let book = around(pileRound(value))
        guard front != book else { return }
        front = book
        if swiped && swipe != .old { ticks += 1 }
    }

    private func finish() {
        clock.stop()
        dragging = false
        goal = around(goal)
        if settled != goal { settled = goal }
        held = Float(goal)
        spread = 0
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
            travel(to, speed: speed)
        }
    }

    private func travel(_ to: Int, speed: Float) {
        let start = Double(position)
        let end = Double(to)
        guard start != end || speed != 0 || spread != 0 else { return finish() }
        let way = Float(end - start)
        let (spring, speed) = swipe == .old ? (AppMotion.coverTurn, speed) : pileSpring(way: way, speed: speed)
        var open = PileSpread(value: spread)
        var last: TimeInterval = 0
        // Closer than half a pixel nobody sees the end of a long way.
        let near = swipe == .old ? 0.001 : 0.002
        let slow = swipe == .old ? 0.001 : 0.02
        clock.start { [weak self] elapsed in
            guard let self else { return }
            let value = spring.value(fromValue: start, toValue: end, initialVelocity: Double(speed), time: elapsed)
            let velocity = spring.velocity(fromValue: start, toValue: end, initialVelocity: Double(speed), time: elapsed)
            if swipe != .old {
                // Open until the last book is the front one, then the pile lies back together.
                open.follow(abs(value - end) > 0.5 ? 1 : 0, Float(elapsed - last))
                last = elapsed
            }
            if abs(value - end) <= near && abs(velocity) <= slow && Double(open.value) <= near {
                finish()
            } else {
                spread = open.value
                place(Float(value))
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
