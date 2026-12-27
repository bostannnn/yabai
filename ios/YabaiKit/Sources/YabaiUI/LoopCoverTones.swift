import SwiftUI

public struct LoopCoverTones: Equatable, Hashable, Sendable {
    public let deep, glow, night: AppRGBA

    public init(deep: AppRGBA, glow: AppRGBA, night: AppRGBA) {
        self.deep = deep
        self.glow = glow
        self.night = night
    }

    func mixedWith(_ other: Self, share: Float) -> Self {
        guard share > 0 else { return self }
        return Self(deep: deep.coverMix(other.deep, share), glow: glow.coverMix(other.glow, share),
                    night: night.coverMix(other.night, share))
    }
}

extension AppRGBA {
    func coverMix(_ other: Self, _ share: Float) -> Self {
        func mix(_ a: Double, _ b: Double) -> Double {
            Double(Float(a) + (Float(b) - Float(a)) * share)
        }
        return Self(red: mix(red, other.red), green: mix(green, other.green), blue: mix(blue, other.blue), alpha: 1)
    }
}

public extension LoopColors {
    var coverInk: Color { highContrast ? onBackground : .white }
    /// On a face filled with the cover ink. A light theme's page is as pale as that face.
    var onCoverInk: Color { highContrast ? background : LoopLight.ink }
    var coverSecondInk: Color { highContrast ? onBackground : .white.opacity(Double(secondInkAlpha)) }
}

let deepContrast = 8.0
let glowContrast = 5.8
let secondInkAlpha: Float = 0.86

public func loopCoverTones(_ cover: AppCoverSwatches?) -> LoopCoverTones {
    guard let colour = cover?.leadingColour else { return slateTones }
    let vividness: Float = 0.5 + 0.5 * min(1, colour.s / 0.4)
    return loopCoverTonesOf(hue: colour.h, vividness: vividness)
}

func loopCoverTonesOf(hue: Float, vividness: Float = 1) -> LoopCoverTones {
    (hue >= 15 && hue < 78 ? warmHues : mostHues).at(hue, vividness)
}

private extension AppCoverSwatches {
    // Paper is ignored among the two main colours. Nearby hues vote together.
    var leadingColour: Hsl? {
        var main: [(Hsl, Float)] = [(Hsl.of(ambient), 0.5), (Hsl.of(ambientSecond), 0.2)]
        main.removeAll { $0.0.l > 0.72 }
        if let accent { main.append((Hsl.of(accent), 0.01)) }
        let colours: [(colour: Hsl, weight: Float)] = main.compactMap { colour, share in
            let chroma = colour.s * (1 - abs(2 * colour.l - 1))
            guard chroma >= 0.06 else { return nil }
            let brightest = colour.l + chroma / 2
            return (colour, share * pow(chroma, 2.1) * (0.35 + brightest))
        }
        func together(_ one: Hsl) -> Float {
            colours.reduce(Float.zero) { total, other in
                let distance = abs(one.h - other.colour.h)
                return min(distance, 360 - distance) <= 30 ? total + other.weight : total
            }
        }
        return colours.max {
            (together($0.colour), $0.weight) < (together($1.colour), $1.weight)
        }?.colour
    }
}

private struct Tone {
    let turn, saturation: Float
    let from: Int
    let least: Double

    func at(_ hue: Float, _ vividness: Float) -> AppRGBA {
        for percent in stride(from: from, through: 7, by: -1) {
            let argb = Hsl(h: hue + turn, s: saturation * vividness, l: Float(percent) / 100).toArgb()
            if contrastRatio(argb, -1) >= least { return AppRGBA(argb: argb) }
        }
        return AppRGBA(argb: Hsl(h: hue + turn, s: saturation * vividness, l: 0.06).toArgb())
    }
}

private struct Recipe {
    let deep, glow, night: Tone
    func at(_ hue: Float, _ vividness: Float = 1) -> LoopCoverTones {
        LoopCoverTones(deep: deep.at(hue, vividness), glow: glow.at(hue, vividness), night: night.at(hue, vividness))
    }
}

private let mostHues = Recipe(
    deep: Tone(turn: 0, saturation: 0.46, from: 22, least: deepContrast),
    glow: Tone(turn: 14, saturation: 0.60, from: 40, least: glowContrast),
    night: Tone(turn: -19, saturation: 0.52, from: 13, least: deepContrast)
)
private let warmHues = Recipe(
    deep: Tone(turn: -12, saturation: 0.68, from: 25, least: deepContrast),
    glow: Tone(turn: -2, saturation: 0.76, from: 44, least: glowContrast),
    night: Tone(turn: -24, saturation: 0.56, from: 12, least: deepContrast)
)
private let slateTones = Recipe(
    deep: Tone(turn: 0, saturation: 0.14, from: 22, least: deepContrast),
    glow: Tone(turn: 0, saturation: 0.12, from: 40, least: glowContrast),
    night: Tone(turn: 0, saturation: 0.18, from: 12, least: deepContrast)
).at(222)
