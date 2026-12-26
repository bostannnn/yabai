import Foundation
import SwiftUI

func pileGoesRound(_ count: Int) -> Bool { count > 2 }

func pileBook(_ book: Int, _ count: Int) -> Int {
    guard count > 0 else { return 0 }
    guard pileGoesRound(count) else { return min(count - 1, max(0, book)) }
    let remainder = book % count
    return remainder < 0 ? remainder + count : remainder
}

func pileDistance(_ index: Int, _ position: Float, _ count: Int) -> Float {
    guard count >= 2 else { return 0 }
    let distance = Float(index) - position
    guard pileGoesRound(count) else { return distance }
    let half = Float(count) / 2
    let remainder = (distance + half).truncatingRemainder(dividingBy: Float(count))
    return (remainder < 0 ? remainder + Float(count) : remainder) - half
}

// Kotlin rounds ties toward positive infinity, even at -0.5.
func pileRound(_ value: Float) -> Int { Int(exactly: floor(Double(value) + 0.5)) ?? 0 }

func pileGoal(_ from: Int, _ position: Float, _ speed: Float, _ flick: Float, _ count: Int) -> Int {
    let goal: Int
    if speed > flick {
        goal = from &+ max(1, pileRound(ceil(position - Float(from) - 0.4)))
    } else if speed < -flick {
        goal = from &- max(1, pileRound(ceil(Float(from) - position - 0.4)))
    } else {
        goal = pileRound(position)
    }
    return pileGoesRound(count) ? goal : pileBook(goal, count)
}

func pileDragged(_ position: Float, _ books: Float, _ count: Int) -> Float {
    let to = position + books
    let last = Float(count) - 1
    let past = (to < 0 && books < 0) || (to > last && books > 0)
    return past && !pileGoesRound(count) ? min(last + 0.4, max(-0.4, position + books * 0.3)) : to
}

func pileAdjusted(_ front: Int, _ value: Float, _ count: Int) -> Int {
    let to = value > Float(front) ? ceil(value - 0.01) : floor(value + 0.01)
    return min(max(1, count) - 1, max(0, pileRound(to)))
}

/// Which way a drag on the covers goes. A thumb's arc still turns the pile; only a steep drag is the page's.
func pileDirection(_ dx: CGFloat, _ dy: CGFloat) -> AppScrubDirection {
    guard hypot(dx, dy) >= pileSlop else { return .undecided }
    return abs(dx) > 0.6 * abs(dy) ? .horizontal : .vertical
}

/// The points a drag needs to show its direction.
let pileSlop: CGFloat = 10

/// The finger's way as the pile sees it: nothing at the moment the direction is clear, all of it forty points later.
func pileTravel(_ way: CGFloat, slop: CGFloat) -> CGFloat {
    way - slop * (1 - CGFloat(pileRamp(Float(abs(way - slop)), 0, 40)))
}

/// The cover under a finger, from the moment the finger took it.
struct PileHold {
    let book: Int
    let position: Float
    let spread: Float

    init(position: Float, spread: Float, count: Int) {
        book = pileRound(position)
        self.position = pileFree(position, count)
        self.spread = spread
    }

    /// The pile opens within the first half cover, and the cover stays under the finger whatever the pile does.
    func pulled(_ travel: Float, _ count: Int) -> (position: Float, spread: Float) {
        let open = 1 - (1 - spread) * (1 - pileRamp(abs(travel), 0, 0.5))
        let start = pileOffset(Float(book) - position, spread)
        let to = Float(book) - pileAway(start - travel, open)
        return (pileHeld(to, count), open)
    }
}

// Two books end at both sides: beyond them the cover follows three tenths of the finger.
func pileHeld(_ position: Float, _ count: Int) -> Float {
    let last = Float(count) - 1
    guard !pileGoesRound(count), position < 0 || position > last else { return position }
    return position < 0 ? max(-0.4, position * 0.3) : min(last + 0.4, last + (position - last) * 0.3)
}

func pileFree(_ position: Float, _ count: Int) -> Float {
    let last = Float(count) - 1
    guard !pileGoesRound(count), position < 0 || position > last else { return position }
    return position < 0 ? position / 0.3 : last + (position - last) / 0.3
}

/// The book a swipe ends at. Speeds count books a second.
struct PileLanding {
    /// Faster than this a swipe turns a book even if the finger moved it only a little.
    let flick: Float
    /// Up to this speed a flick is one book. `nil`: at every speed.
    let gentle: Float?

    /// `goal` is where the pile was going when the finger took it at `start`.
    func book(goal: Int, start: Float, position: Float, speed: Float, count: Int) -> Int {
        guard abs(speed) > flick else { return within(pileRound(position), count) }
        let way = speed < 0 ? -1 : 1
        let at = position * Float(way)
        let from = goal * way
        // Swipes one after another add up. A finger that came back only finishes the book it went back from.
        let onward = Float(from) - start * Float(way) > 0.01 || at >= start * Float(way)
        var to = onward ? max(from + 1, pileRound(ceil(at - 0.25))) : pileRound(ceil(at - 0.02))
        if let gentle { to += max(0, pileRound((abs(speed) - gentle) * Self.seconds)) }
        // Six at most, and no book twice.
        to = min(to, pileRound(at) + max(1, min(6, count - 1)))
        return within(to * way, count)
    }

    /// How long a throw runs on at its speed: a scroll view's normal deceleration is 0.5, its fast one 0.1.
    static let seconds: Float = 0.33

    private func within(_ book: Int, _ count: Int) -> Int { pileGoesRound(count) ? book : pileBook(book, count) }
}

/// The way to the landing point, in books, with the finger's speed towards it. Longer ways are softer, none swings past a book.
func pileSpring(way: Float, speed: Float) -> (spring: Spring, speed: Float) {
    let distance = max(0.01, abs(way))
    let least = 15 - 7 * min(1, max(0, distance - 1))
    // At twice the speed over the way the pile neither jerks forward nor brakes when the finger lets go.
    let stiffness = min(22, max(least, 2 * abs(speed) / distance))
    let spring = Spring(mass: 1, stiffness: Double(stiffness * stiffness), damping: Double(2 * stiffness))
    let most = stiffness * distance + 8
    return (spring, min(most, max(-most, speed)))
}

/// How open the pile is while it travels by itself: one exact step of a spring that never swings.
struct PileSpread {
    var value: Float = 0
    var speed: Float = 0

    mutating func follow(_ target: Float, _ seconds: Float) {
        let rate: Float = target > value ? 20 : 16
        let away = value - target
        let drift = speed + rate * away
        let left = exp(-rate * seconds)
        value = max(0, target + (away + drift * seconds) * left)
        speed = (speed - rate * drift * seconds) * left
    }
}
