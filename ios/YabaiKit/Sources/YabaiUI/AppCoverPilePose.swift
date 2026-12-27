import Foundation

// Distances count books. Offsets count cover widths.
func pileOffset(_ distance: Float, _ spread: Float = 0) -> Float {
    let away = abs(distance)
    let near: Float = away < 0.5 ? away * 2 * 0.53 : mix(0.53, 0.60, (min(away, 1) - 0.5) * 2)
    let lying = near + 0.22 * part(away, 1) + 0.10 * part(away, 2)
    return (distance < 0 ? -1 : 1) * mix(lying, away * pileStep, spread)
}

/// From one book to the next in an open pile, in cover widths. The covers are clear of each other when they change places.
let pileStep: Float = 1.02

/// The distance at which a cover lies `offset` aside: `pileOffset` read backwards. It is straight between these books.
func pileAway(_ offset: Float, _ spread: Float) -> Float {
    let aside = abs(offset)
    var from: Float = 0, low: Float = 0
    for to in pileBends {
        let high = pileOffset(to, spread)
        if aside <= high { return (offset < 0 ? -1 : 1) * (from + (aside - low) / (high - low) * (to - from)) }
        (from, low) = (to, high)
    }
    // Beyond the third book a closed pile has no more room.
    let more = spread > 0 ? (aside - low) / (spread * pileStep) : 0
    return (offset < 0 ? -1 : 1) * (from + more)
}

private let pileBends: [Float] = [0.5, 1, 2, 3]

func pileScale(_ distance: Float) -> Float {
    let away = abs(distance)
    return 1 - 0.20 * part(away, 0) - 0.13 * part(away, 1) - 0.10 * part(away, 2)
}

func pileShade(_ distance: Float) -> Float {
    let away = abs(distance)
    return 0.30 * part(away, 0) + 0.22 * part(away, 1)
}

func pileCast(_ distance: Float) -> Float { mix(1, 0.6, part(abs(distance), 0)) }

func pileAlpha(_ distance: Float, _ count: Int) -> Float {
    guard pileGoesRound(count) else { return 1 }
    let end = min(2.5, Float(count) / 2)
    return 1 - pileRamp(abs(distance), end - 0.5, end)
}

public func pileRamp(_ value: Float, _ from: Float, _ to: Float) -> Float {
    let fraction = min(1, max(0, (value - from) / (to - from)))
    return fraction * fraction * (3 - 2 * fraction)
}

private func part(_ away: Float, _ from: Float) -> Float { min(1, max(0, away - from)) }
private func mix(_ from: Float, _ to: Float, _ share: Float) -> Float { from + (to - from) * share }
