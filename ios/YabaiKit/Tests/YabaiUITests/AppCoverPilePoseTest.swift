import Foundation
import Testing
@testable import YabaiUI

struct AppCoverPilePoseTest {
    @Test func theNeighboursLieSmallerAndDarkerBehindTheFrontCover() {
        func looks(_ of: (Float) -> Float, _ values: [Float]) {
            for (index, value) in values.enumerated() {
                #expect(abs(of(Float(index)) - value) <= 0.001)
            }
        }
        looks({ pileOffset($0) }, [0, 0.6, 0.82])
        looks(pileScale, [1, 0.8, 0.67])
        looks(pileShade, [0, 0.3, 0.52])
        looks(pileCast, [1, 0.6, 0.6])
        #expect(-pileOffset(1) == pileOffset(-1))
        #expect(pileScale(1) == pileScale(-1))
    }

    @Test func halfwayThroughASwipeTheTwoCoversInFrontLieBesideEachOther() {
        #expect(pileOffset(0.5) > pileScale(0.5) / 2)
    }

    private func look(_ index: Int, _ position: Float, _ count: Int) -> (offset: Float, alpha: Float) {
        let distance = pileDistance(index, position, count)
        return (pileOffset(distance), pileAlpha(distance, count))
    }

    @Test func nothingJumpsInASwipeHoweverManyBooksLieOnThePile() {
        for count in 1...12 {
            let turns = pileGoesRound(count) ? count : count - 1
            for index in 0..<count {
                var before = look(index, 0, count)
                for step in 1...1200 {
                    let now = look(index, Float(step) / 1200 * Float(turns), count)
                    #expect(abs(before.alpha - now.alpha) <= 0.06, "book \(index) of \(count) at \(step)")
                    if min(before.alpha, now.alpha) > 0.01 {
                        #expect(abs(before.offset - now.offset) <= 0.03, "book \(index) of \(count) at \(step)")
                    }
                    before = now
                }
            }
        }
    }

    @Test func atMostFiveCoversShowAndAtRestEveryPileHasNeighbours() {
        for count in 1...12 {
            for step in 0...(count * 20) {
                let showing = (0..<count).count { look($0, Float(step) / 20, count).alpha > 0 }
                #expect(showing <= 5)
            }
        }
        let resting = [1, 2, 3, 4, 5, 6, 12].map { count in
            (0..<count).count { abs(look($0, 0, count).alpha) > 0.01 }
        }
        #expect(resting == [1, 2, 3, 3, 5, 5, 5])
    }

    @Test func twoBooksLieSideBySideAndNeverGoRound() {
        #expect(pileDistance(1, 0, 2) == 1)
        #expect(pileDistance(0, 1, 2) == -1)
        let landing = PileLanding(flick: 2, gentle: 5)
        #expect(landing.book(goal: 0, start: 0, position: -0.3, speed: -5, count: 2) == 0)
        #expect(landing.book(goal: 1, start: 1, position: 1.3, speed: 5, count: 2) == 1)
        #expect(abs(pileHeld(-0.1, 2) + 0.03) <= 0.001)
        #expect(abs(pileHeld(5, 2) - 1.4) <= 0.001)
        #expect(abs(pileHeld(-0.1, 3) + 0.1) <= 0.001)
        #expect(pileBook(-1, 2) == 0)
        #expect(pileBook(-1, 3) == 2)
    }

    @Test func oneBookStaysWhereItIs() {
        #expect(pileDistance(0, 0.7, 1) == 0)
        #expect(pileAlpha(0, 1) == 1)
        #expect(PileLanding(flick: 2, gentle: 5).book(goal: 0, start: 0, position: 0.6, speed: 5, count: 1) == 0)
    }

    @Test func aFlickGoesOnByOneBookAndASlowDragToTheNearest() {
        func goal(_ from: Int, _ position: Float, _ speed: Float) -> Int {
            PileLanding(flick: 2, gentle: 5).book(goal: from, start: Float(from), position: position, speed: speed, count: 8)
        }
        #expect(goal(0, 0.1, 4) == 1)
        #expect(goal(0, -0.1, -4) == -1)
        #expect(goal(0, 0.4, 1) == 0)
        #expect(goal(0, 0.6, -1) == 1)
        #expect(goal(0, 1.7, 4) == 2)
        #expect(goal(1, 0.5, 4) == 1)
        // Catch a throw to book one on the way there and flick on to book two.
        #expect(PileLanding(flick: 2, gentle: 5).book(goal: 1, start: 0.4, position: 0.5, speed: 4, count: 8) == 2)
        #expect(goal(1, 0.5, -4) == 0)
    }

    @Test func talkBacksStepsAreWholeBooks() {
        #expect(pileAdjusted(0, 0.05, 2) == 1)
        #expect(pileAdjusted(1, 0.95, 2) == 0)
        #expect(pileAdjusted(3, 4.0000002, 8) == 4)
        #expect(pileAdjusted(3, 1.9999999, 8) == 2)
        #expect(pileAdjusted(7, 8, 8) == 7)
    }

    @Test func negativeTiesAndSeveralRevolutions() {
        #expect(pileRound(-0.5) == 0)
        #expect(pileRound(-1.5) == -1)
        #expect(pileRound(Float(0.5).nextDown) == 0)
        #expect(pileDistance(0, 16.25, 8) == -0.25)
        #expect(pileBook(-17, 8) == 7)
    }
}
