import Foundation

// Distances count books. Offsets count cover widths.
func pileOffset(_ distance: Float) -> Float {
    let away = abs(distance)
    let near: Float = away < 0.5 ? away * 2 * 0.53 : mix(0.53, 0.60, (min(away, 1) - 0.5) * 2)
    return (distance < 0 ? -1 : 1) * (near + 0.22 * part(away, 1) + 0.10 * part(away, 2))
}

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

func pileRamp(_ value: Float, _ from: Float, _ to: Float) -> Float {
    let fraction = min(1, max(0, (value - from) / (to - from)))
    return fraction * fraction * (3 - 2 * fraction)
}

private func part(_ away: Float, _ from: Float) -> Float { min(1, max(0, away - from)) }
private func mix(_ from: Float, _ to: Float, _ share: Float) -> Float { from + (to - from) * share }
