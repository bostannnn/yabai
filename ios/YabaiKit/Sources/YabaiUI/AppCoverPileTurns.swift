import Foundation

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
