import Foundation
import SwiftUI
import Testing
@testable import YabaiUI

@MainActor struct AppCoverPileSwipeTest {
    private let landing = PileLanding(flick: 1.5, gentle: nil)
    private let throwing = PileLanding(flick: 1.5, gentle: 4.9)

    @Test func aCoverIsFoundWhereItLies() {
        for spread: Float in [0, 0.1, 0.5, 1] {
            for step in 0...60 {
                let distance = Float(step) / 20 - 1.5
                #expect(abs(pileAway(pileOffset(distance, spread), spread) - distance) < 0.001)
            }
        }
        #expect(abs(pileAway(pileOffset(4.5, 1), 1) - 4.5) < 0.001)
        #expect(pileOffset(1, 1) == 1.02 && pileOffset(1) == pileOffset(1, 0))
        // Open, the two in front stand clear of each other when they change places.
        #expect(2 * pileOffset(0.5, 1) > pileScale(0.5))
    }

    @Test func theCoverStaysUnderTheFingerAllTheWay() {
        // A pile caught half way between two books is always more than half open.
        for (spread, starts) in [(0, [0, 0.2]), (0.3, [-0.4, 0, 0.2]), (0.6, [0, 0.49]), (1, [-0.4, 0, 0.49])] as [(Float, [Float])] {
            for start in starts {
                for way: Float in [-1, 1] {
                    let hold = PileHold(position: start, spread: spread, count: 8)
                    let aside = pileOffset(Float(hold.book) - start, spread)
                    var before = start
                    for step in 0...400 {
                        let travel = Float(step) / 100
                        let now = hold.pulled(travel * way, 8)
                        let offset = pileOffset(Float(hold.book) - now.position, now.spread)
                        #expect(abs(offset - (aside - travel * way)) < 0.002)
                        #expect((now.position - before) * way >= -0.0001, "from \(start), open \(spread), at \(travel)")
                        #expect(abs(now.position - before) < 0.08)
                        before = now.position
                    }
                    // Back where it began, the pile lies as it did.
                    #expect(abs(hold.pulled(0, 8).position - start) < 0.001 && hold.pulled(0, 8).spread == spread)
                }
            }
        }
    }

    @Test func thePointsThatShowTheDirectionAreMadeUpFor() {
        for slop: CGFloat in [6, 10, -10] {
            #expect(pileTravel(slop, slop: slop) == 0)
            var before = pileTravel(-120, slop: slop)
            for way in -119...120 {
                let now = pileTravel(CGFloat(way), slop: slop)
                #expect(now - before > 0.5 && now - before < 1.5)
                before = now
            }
            #expect(pileTravel(slop + 40, slop: slop) == slop + 40 && pileTravel(-60, slop: slop) == -60)
        }
    }

    @Test func aThumbsArcTurnsThePileAndASteepDragIsThePages() {
        #expect(pileDirection(6, 5) == .undecided)
        #expect(pileDirection(-10, 0) == .horizontal)
        #expect(pileDirection(8, 12) == .horizontal)
        #expect(pileDirection(5, 12) == .vertical)
        #expect(pileDirection(0, -10) == .vertical)
    }

    @Test func deckTurnsOneBookASwipe() {
        func book(_ goal: Int, _ start: Float, _ position: Float, _ speed: Float, _ count: Int = 8) -> Int {
            landing.book(goal: goal, start: start, position: position, speed: speed, count: count)
        }
        for speed: Float in [2, 5, 30] {
            #expect(book(0, 0, 0.1, speed) == 1)
            #expect(book(0, 0, 0.9, speed) == 1)
            #expect(book(0, 0, 1.2, speed) == 1)
            #expect(book(0, 0, -0.1, -speed) == -1)
        }
        #expect(book(0, 0, 1.4, 5) == 2)
        #expect(book(0, 0, 0.4, 1) == 0)
        #expect(book(0, 0, 2.6, 0) == 3)
        // The second of two quick swipes adds a book, a swipe back takes one off.
        #expect(book(1, 0.4, 0.7, 5) == 2)
        #expect(book(1, 0.4, 0.2, -5) == 0)
        // A finger that went back and flicks forward again only returns.
        #expect(book(1, 1, 0.5, 5) == 1)
        #expect(book(0, 0, -0.2, -5, 2) == 0)
        #expect(book(1, 1, 1.2, 5, 2) == 1)
    }

    @Test func aThrowGoesAsFarAsItsSpeed() {
        func books(_ points: Float, _ count: Int = 12) -> Int {
            throwing.book(goal: 0, start: 0, position: 0.35, speed: points / 163.2, count: count)
        }
        #expect([300, 800, 1000, 1200, 1700, 2200, 2700, 3200, 9000].map { books($0) } == [1, 1, 1, 2, 3, 4, 5, 6, 6])
        #expect([-300, -1200, -9000].map { throwing.book(goal: 0, start: 0, position: -0.35, speed: $0 / 163.2, count: 12) }
            == [-1, -2, -6])
        // No book comes to the front twice in one throw.
        #expect(books(9000, 3) == 2 && books(9000, 2) == 1)
        // Thrown again while it runs, it goes on from where it is.
        #expect(throwing.book(goal: 6, start: 2.8, position: 3, speed: 30, count: 12) == 9)
        // Caught and thrown back.
        #expect(throwing.book(goal: 6, start: 2.8, position: 2.6, speed: -3, count: 12) == 2)
    }

    @Test func noLandingSwingsFarPastItsBook() {
        for position: Float in [0.05, 0.35, 0.7, 0.95, 1.2] {
            for points: Float in [0, 300, 800, 1500, 2500, 5000] {
                let speed = points / 163.2
                for rule in [landing, throwing] {
                    let goal = rule.book(goal: 0, start: 0, position: position, speed: speed, count: 12)
                    let (spring, start) = pileSpring(way: Float(goal) - position, speed: speed)
                    var furthest = 0.0
                    for step in 1...1000 {
                        let at = spring.value(fromValue: Double(position), toValue: Double(goal),
                                              initialVelocity: Double(start), time: Double(step) / 500)
                        furthest = max(furthest, at - Double(goal))
                    }
                    #expect(furthest < max(0.1, Double(position) - Double(goal) + 0.2), "\(position) at \(points) to \(goal)")
                }
            }
        }
    }

    @Test func thePileOpensAndClosesWithoutSwinging() {
        var pile = PileSpread()
        for _ in 0..<30 { pile.follow(1, 1 / 60) }
        #expect(abs(pile.value - 1) < 0.01)
        var once = pile
        for _ in 0..<60 {
            let before = pile.value
            pile.follow(0, 1 / 60)
            #expect(pile.value <= before && pile.value >= 0)
        }
        #expect(pile.value < 0.001)
        // The same at another frame rate.
        once.follow(0, 0.1)
        var small = PileSpread(value: 1)
        for _ in 0..<12 { small.follow(0, 1 / 120) }
        #expect(abs(once.value - small.value) < 0.01)
    }

    @Test func aPileThatTravelsIsTakenWhereItIs() {
        let clock = ManualPileClock()
        let pile = AppCoverPileState(count: 8, clock: clock)
        pile.swipe = .deck
        pile.take()
        pile.pull(0.4)
        #expect(pile.front == 0 && pile.spread > 0.8 && pile.isMoving)
        #expect(abs(pileOffset(pile.distance(0), pile.spread) + 0.4) < 0.001)
        pile.letGo(speed: 5, landing: landing)
        #expect(pile.settled == 1 && pile.front == 0)
        clock.frame?(1.0 / 60)
        clock.frame?(2.0 / 60)
        let (position, spread) = (pile.position, pile.spread)
        #expect(position > 0.4)
        pile.take()
        #expect(clock.frame == nil && pile.position == position && pile.spread == spread)
        pile.pull(0)
        #expect(abs(pile.position - position) < 0.0001 && pile.spread == spread)
        pile.pull(0.3)
        pile.letGo(speed: 5, landing: landing)
        #expect(pile.settled == 2)
        for step in 1...120 { clock.frame?(Double(step) / 60) }
        #expect(pile.position == 2 && pile.spread == 0 && pile.front == 2 && !pile.isMoving && clock.frame == nil)
        #expect(pile.ticks == 2)
    }

    @Test func aThrowRunsThroughTheBooksOpenAndLiesDownOnOne() {
        let clock = ManualPileClock()
        let pile = AppCoverPileState(count: 12, front: 10, clock: clock)
        pile.swipe = .throwing
        pile.take()
        pile.pull(0.35)
        pile.letGo(speed: 13.5, landing: throwing)
        #expect(pile.settled == 2)
        var before = pile.position
        var seen: [Int] = []
        for step in 1...180 {
            clock.frame?(Double(step) / 120)
            guard pile.isMoving else { break }
            #expect(pile.position >= before - 0.001 && pile.position - before < 0.13, "at \(step)")
            if pile.position > 10.8 && pile.position < 13.4 { #expect(pile.spread > 0.75) }
            if seen.last != pile.front { seen.append(pile.front) }
            before = pile.position
        }
        #expect(seen == [10, 11, 0, 1, 2])
        #expect(!pile.isMoving && pile.position == 2 && pile.spread == 0 && pile.ticks == 4)
        // Buttons and VoiceOver open and close the pile too, but don't tick.
        pile.turnBy(-1)
        clock.frame?(0.05)
        #expect(pile.spread > 0)
        clock.frame?(3)
        #expect(pile.position == 1 && pile.ticks == 4)
    }

    @Test func reduceMotionCountsTheFingerAndOnlyFades() {
        let clock = ManualPileClock()
        let pile = AppCoverPileState(count: 8, clock: clock)
        pile.swipe = .throwing
        pile.reduceMotion = true
        pile.take()
        pile.pull(0.7)
        #expect(pile.position == 0 && pile.spread == 0)
        pile.letGo(speed: 0, landing: throwing)
        #expect(pile.settled == 1)
        clock.frame?(0.045)
        #expect(pile.position == 0 && pile.spread == 0 && pile.opacity == 0.5)
        // The next finger doesn't hold the covers half faded.
        pile.take()
        clock.frame?(0.4)
        #expect(pile.position == 1 && pile.opacity == 1)
        pile.pull(0.7)
        pile.letGo(speed: 0, landing: throwing)
        #expect(pile.settled == 2)
        clock.frame?(0.4)
        #expect(pile.position == 2 && !pile.isMoving && clock.frame == nil)
    }

    @Test func aListThatChangesUnderTheFingerKeepsItsBook() {
        let clock = ManualPileClock()
        let pile = AppCoverPileState(count: 8, front: 3, clock: clock)
        pile.swipe = .deck
        pile.take()
        pile.pull(0.6)
        pile.counts(9)
        #expect(pile.position == 3 && pile.spread == 0 && !pile.isMoving)
        pile.pull(0.6)
        #expect(pile.position == 3)
        pile.pull(0.8)
        #expect(pile.position > 3.1 && pile.position < 3.3)
        pile.counts(1)
        pile.pull(1)
        pile.letGo(speed: 5, landing: landing)
        #expect(pile.position == 0 && !pile.isMoving && clock.frame == nil)
    }
}
