import SwiftUI
import Testing
@testable import YabaiUI

@MainActor final class ManualPileClock: PileClock {
    var frame: (@MainActor (TimeInterval) -> Void)?
    func start(_ frame: @escaping @MainActor (TimeInterval) -> Void) { self.frame = frame }
    func stop() { frame = nil }
}

@MainActor struct AppCoverPileStateTest {
    @Test func restockReplacesTheFrontEvenWhenTheCountStaysTheSame() {
        let clock = ManualPileClock()
        let pile = AppCoverPileState(count: 4, clock: clock)
        pile.turnBy(1)
        pile.restock(books: 4, front: 3)
        #expect(clock.frame == nil && !pile.isMoving)
        #expect(pile.settled == 3 && pile.front == 3 && pile.position == 3)
        pile.restock(books: 2, front: 3)
        #expect(pile.count == 2 && pile.front == 1)
        pile.restock(books: 0, front: 1)
        #expect(pile.count == 0 && pile.front == 0)
    }

    @Test func aFingerCatchesTheSpringAndFlicksAgainFromItsGoal() {
        let clock = ManualPileClock()
        let pile = AppCoverPileState(count: 8, clock: clock)
        #expect(clock.frame == nil)
        pile.take()
        pile.pull(0.1)
        let start = pile.position
        pile.letGo(speed: 5, landing: .init(flick: 2, gentle: 5))
        #expect(pile.settled == 1 && pile.front == 0)
        clock.frame?(0.03)
        let caught = pile.position
        let expected = Spring(mass: 1, stiffness: 225, damping: 30).value(fromValue: Double(start), toValue: 1.0, initialVelocity: 5.0, time: 0.03)
        #expect(abs(Double(caught) - expected) < 0.0001)
        pile.take()
        #expect(clock.frame == nil && pile.isMoving && pile.position == caught)
        pile.pull(0.1)
        pile.letGo(speed: 4, landing: .init(flick: 2, gentle: 5))
        #expect(pile.settled == 2)
        clock.frame?(2)
        #expect(pile.front == 2 && pile.position == 2 && !pile.isMoving)
        #expect(clock.frame == nil)
        pile.turnBy(-1)
        clock.frame?(0.035)
        pile.take()
        pile.letGo(speed: 0, landing: .init(flick: 2, gentle: 5))
        #expect(pile.settled == 2)
        clock.frame?(2)
        #expect(pile.position == 2)
    }

    @Test func shortWayRoundAndCountChanges() {
        let clock = ManualPileClock()
        let pile = AppCoverPileState(count: 8, clock: clock)
        pile.turnTo(7)
        clock.frame?(0.08)
        #expect(pile.position < 0 && pile.settled == 7)
        clock.frame?(2)
        #expect(pile.position == 7)
        pile.turnBy(1)
        clock.frame?(0.1)
        #expect(pile.position > 7 && pile.settled == 0)
        pile.counts(9)
        #expect(pile.position == 0 && !pile.isMoving)
        pile.show(99)
        pile.counts(3)
        #expect(pile.position == 2 && pile.front == 2 && pile.settled == 2)
        pile.turnBy(1)
        pile.show(1)
        #expect(clock.frame == nil && pile.position == 1)
        pile.counts(0)
        pile.turnBy(1)
        pile.take()
        pile.pull(1)
        #expect(pile.position == 0 && pile.front == 0 && !pile.isMoving)
    }

    @Test func aSecondFingerKeepsThePileMovingWhenTheFirstFadeEnds() {
        let clock = ManualPileClock()
        let pile = AppCoverPileState(count: 4, clock: clock)
        pile.reduceMotion = true
        for target in 1...2 {
            pile.take()
            pile.pull(0.7)
            if target == 2 {
                clock.frame?(1)
                #expect(pile.isMoving && pile.front == 1 && clock.frame == nil)
            }
            pile.letGo(speed: 0, landing: .init(flick: 2, gentle: 5))
            #expect(pile.settled == target && pile.isMoving)
        }
        clock.frame?(1)
        #expect(!pile.isMoving && pile.front == 2)
    }

    @Test func reduceMotionCountsTheDragAndChangesOnlyAtBlackout() throws {
        let clock = ManualPileClock()
        let pile = AppCoverPileState(count: 4, clock: clock)
        pile.reduceMotion = true
        pile.take()
        pile.pull(0.7)
        #expect(pile.position == 0 && pile.opacity == 1)
        pile.letGo(speed: 0, landing: .init(flick: 2, gentle: 5))
        #expect(pile.settled == 1)
        clock.frame?(0.045)
        #expect(pile.position == 0 && pile.opacity == 0.5)
        #expect(try #require(pile.fade).share == 0.15)
        clock.frame?(0.09)
        #expect(pile.position == 1 && pile.opacity == 0)
        clock.frame?(0.15)
        let a = loopCoverTonesOf(hue: 230), b = loopCoverTonesOf(hue: 32)
        #expect(pile.fieldTones { $0 == 0 ? a : b } == a.mixedWith(b, share: 0.5))
        clock.frame?(0.195)
        #expect(pile.opacity == 0.5)
        clock.frame?(0.3)
        #expect(pile.fade == nil && pile.opacity == 1 && clock.frame == nil)
        pile.turnBy(-1)
        clock.frame?(0.045)
        #expect(pile.position == 1 && pile.opacity == 0.5)
        clock.frame?(0.3)
        pile.turnTo(3)
        clock.frame?(0.09)
        #expect(pile.position == 3 && pile.opacity == 0)
        clock.frame?(0.3)
        #expect(!pile.isMoving)
    }

    @Test func groundFollowsTheWholeSwipeAcrossTheChangeOfFront() {
        let pile = AppCoverPileState(count: 8)
        let a = loopCoverTonesOf(hue: 4), b = loopCoverTonesOf(hue: 188)
        pile.take()
        // A quarter book at the spread produced by this pull.
        pile.pull(-0.25970888)
        #expect(pile.position == -0.25)
        #expect(pile.fieldTones { $0 == 7 ? b : a } == a.mixedWith(b, share: 0.15625))
        pile.pull(-0.5 * pileStep)
        #expect(pile.front == 0 && pile.lean == -0.5)
        #expect(pile.fieldTones { $0 == 7 ? b : a } == a.mixedWith(b, share: 0.5))
        pile.pull(-0.75 * pileStep)
        #expect(pile.front == 7 && pile.lean == 0.25)
        #expect(pile.fieldTones { $0 == 7 ? b : a } == b.mixedWith(a, share: 0.15625))
    }
}
