import Foundation

public let CardStepContrast: Float = 1.2

public func contrastRatio(_ a: AppRGBA, _ b: AppRGBA) -> Float {
    let la = luminance(a), lb = luminance(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
}
private func linear(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
private func encoded(_ x: Double) -> Double { max(0, min(1, x <= 0.0031308 ? x * 12.92 : 1.055 * pow(x, 1 / 2.4) - 0.055)) }
private func luminance(_ c: AppRGBA) -> Float {
    Float(0.2126 * linear(c.red) + 0.7152 * linear(c.green) + 0.0722 * linear(c.blue))
}

/// Compose Color.lerp interpolates in Oklab, then converts to the destination sRGB space.
private func lab(_ c: AppRGBA) -> (Double, Double, Double) {
    let r = linear(c.red), g = linear(c.green), b = linear(c.blue)
    let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
    let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
    let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
    return (0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s)
}
private func lerp(_ a: AppRGBA, _ b: AppRGBA, _ f: Float) -> AppRGBA {
    let aa = lab(a), bb = lab(b), t = Double(f)
    let L = aa.0 + (bb.0 - aa.0) * t, A = aa.1 + (bb.1 - aa.1) * t, B = aa.2 + (bb.2 - aa.2) * t
    let l = pow(L + 0.3963377774 * A + 0.2158037573 * B, 3)
    let m = pow(L - 0.1055613458 * A - 0.0638541728 * B, 3)
    let s = pow(L - 0.0894841775 * A - 1.291485548 * B, 3)
    // Android's sRGB Color packs channels to eight bits.
    func packed(_ v: Double) -> Double { (encoded(v) * 255).rounded() / 255 }
    return AppRGBA(red: packed(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
                   green: packed(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
                   blue: packed(-0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s),
                   alpha: a.alpha + (b.alpha - a.alpha) * t)
}
public func cardStepColor(ground: AppRGBA, ink: AppRGBA, faintText: AppRGBA? = nil,
                          minContrast: Float = CardStepContrast) -> AppRGBA {
    func step(_ target: AppRGBA) -> AppRGBA {
        var fraction: Float = 0.02
        while fraction < 0.5 {
            let color = lerp(ground, target, fraction)
            if contrastRatio(ground, color) >= minContrast { return color }
            fraction += 0.005
        }
        return lerp(ground, target, 0.5)
    }
    let toward = step(ink)
    if contrastRatio(faintText ?? ink, toward) >= 4.5 { return toward }
    let channel: Double = luminance(ink) < luminance(ground) ? 1 : 0
    return step(AppRGBA(red: channel, green: channel, blue: channel, alpha: 1))
}
