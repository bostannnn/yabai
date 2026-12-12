import Foundation

// Pure value and colour math section: no SwiftUI types in these contracts.
public struct AppCoverSwatches: Equatable, Hashable, Sendable {
    public let ambient: Int32; public let ambientSecond: Int32; public let accent: Int32?
    public init(ambient: Int32, ambientSecond: Int32, accent: Int32?) { self.ambient = ambient; self.ambientSecond = ambientSecond; self.accent = accent }
}
public struct AppCoverColors: Equatable, Hashable, Sendable {
    public let tintStart: AppRGBA; public let tintEnd: AppRGBA; public let content: AppRGBA; public let track: AppRGBA
    public let accent: AppRGBA; public let onAccent: AppRGBA; public let accentContainer: AppRGBA; public let onAccentContainer: AppRGBA
    public init(tintStart: AppRGBA, tintEnd: AppRGBA, content: AppRGBA, track: AppRGBA, accent: AppRGBA,
                onAccent: AppRGBA, accentContainer: AppRGBA, onAccentContainer: AppRGBA) {
        self.tintStart = tintStart; self.tintEnd = tintEnd; self.content = content; self.track = track
        self.accent = accent; self.onAccent = onAccent; self.accentContainer = accentContainer; self.onAccentContainer = onAccentContainer
    }
}
public struct Hsl: Equatable, Hashable, Sendable {
    public var h: Float; public var s: Float; public var l: Float
    public init(h: Float, s: Float, l: Float) { self.h = h; self.s = s; self.l = l }
    public func toArgb() -> Int32 {
        let c = (1 - abs(2 * l - 1)) * s
        let hp = (h.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360) / 60
        let x = c * (1 - abs(hp.truncatingRemainder(dividingBy: 2) - 1))
        let rgb: (Float, Float, Float)
        switch hp { case ..<1: rgb = (c, x, 0); case ..<2: rgb = (x, c, 0); case ..<3: rgb = (0, c, x)
        case ..<4: rgb = (0, x, c); case ..<5: rgb = (x, 0, c); default: rgb = (c, 0, x) }
        let m = l - c / 2
        func channel(_ v: Float) -> UInt32 {
            let scaled = (v + m) * 255
            if scaled.isNaN { return 0 }
            return UInt32(min(255, max(0, scaled)))
        }
        return Int32(bitPattern: 0xFF000000 | channel(rgb.0) << 16 | channel(rgb.1) << 8 | channel(rgb.2))
    }
    public static func of(_ argb: Int32) -> Hsl {
        let r = Float((argb >> 16) & 255) / 255, g = Float((argb >> 8) & 255) / 255, b = Float(argb & 255) / 255
        let maxC = max(r, max(g, b)), minC = min(r, min(g, b)), l = (maxC + minC) / 2, d = maxC - minC
        if d == 0 { return Hsl(h: 0, s: 0, l: l) }
        let s = d / (1 - abs(2 * l - 1))
        let h: Float
        if maxC == r { h = 60 * ((g - b) / d).truncatingRemainder(dividingBy: 6) }
        else if maxC == g { h = 60 * ((b - r) / d + 2) }
        else { h = 60 * ((r - g) / d + 4) }
        return Hsl(h: (h + 360).truncatingRemainder(dividingBy: 360), s: min(1, max(0, s)), l: l)
    }
}
public extension AppRGBA {
    init(argb: Int32) {
        self.init(red: Double((argb >> 16) & 255) / 255, green: Double((argb >> 8) & 255) / 255,
                  blue: Double(argb & 255) / 255, alpha: Double((argb >> 24) & 255) / 255)
    }
    func toArgb() -> Int32 {
        func byte(_ value: Double) -> UInt32 { value.isNaN ? 0 : UInt32((min(1, max(0, value)) * 255).rounded()) }
        return Int32(bitPattern: byte(alpha) << 24 | byte(red) << 16 | byte(green) << 8 | byte(blue))
    }
}
public func contrastRatio(_ first: Int32, _ second: Int32) -> Double {
    func luminance(_ argb: Int32) -> Double {
        func channel(_ value: Int32) -> Double { let c = Double(value) / 255; return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * channel((argb >> 16) & 255) + 0.7152 * channel((argb >> 8) & 255) + 0.0722 * channel(argb & 255)
    }
    let a = luminance(first), b = luminance(second)
    return (max(a, b) + 0.05) / (min(a, b) + 0.05)
}
public func appCoverColors(_ swatches: AppCoverSwatches, dark: Bool, fallbackAccent: AppRGBA, fallbackOnAccent: AppRGBA) -> AppCoverColors {
    func adjusted(_ value: Int32, saturation: Float, lightness: Float) -> Hsl {
        var hsl = Hsl.of(value); hsl.s = min(hsl.s, saturation); hsl.l = lightness; return hsl
    }
    let start = adjusted(swatches.ambient, saturation: 0.45, lightness: dark ? 0.25 : 0.90)
    let end = adjusted(swatches.ambientSecond, saturation: 0.45, lightness: dark ? 0.30 : 0.88)
    let candidate = swatches.accent.map { adjusted($0, saturation: 0.85, lightness: dark ? 0.75 : 0.35) }
    let candidateOn = candidate.map { dark ? Hsl(h: $0.h, s: $0.s, l: 0.14).toArgb() : Int32(bitPattern: 0xFFFFFFFF) }
    var accent = fallbackAccent.toArgb(), onAccent = fallbackOnAccent.toArgb()
    if let candidate, let candidateOn, contrastRatio(candidate.toArgb(), candidateOn) >= 4.5 { accent = candidate.toArgb(); onAccent = candidateOn }
    let container = adjusted(accent, saturation: dark ? 0.4 : 0.5, lightness: dark ? 0.30 : 0.80)
    let content = AppRGBA(argb: Int32(bitPattern: dark ? 0xFFF6EEF1 : 0xFF2A2233))
    // Compose's sRGB Color.copy quantizes alpha to eight bits too.
    let track = AppRGBA(red: dark ? 1 : content.red, green: dark ? 1 : content.green, blue: dark ? 1 : content.blue,
                        alpha: Double((Float(dark ? 0.18 : 0.14) * 255).rounded()) / 255)
    return AppCoverColors(tintStart: AppRGBA(argb: start.toArgb()), tintEnd: AppRGBA(argb: end.toArgb()), content: content, track: track,
                          accent: AppRGBA(argb: accent), onAccent: AppRGBA(argb: onAccent), accentContainer: AppRGBA(argb: container.toArgb()),
                          onAccentContainer: AppRGBA(argb: Hsl(h: container.h, s: container.s, l: dark ? 0.92 : 0.20).toArgb()))
}

/// Kotlin's background-luminance threshold (separate from the foundation's foreground comparison).
public func isAppThemeDark(_ theme: AppTheme) -> Bool {
    func linear(_ value: Double) -> Double { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
    let c = theme.colors.background
    return 0.2126 * linear(c.red) + 0.7152 * linear(c.green) + 0.0722 * linear(c.blue) < 0.5
}

// View/environment section. Identity of content is unchanged when the swatches arrive.
import SwiftUI
private struct CoverColorsKey: EnvironmentKey { static let defaultValue: AppCoverColors? = nil }
public extension EnvironmentValues {
    var appCoverColors: AppCoverColors? { get { self[CoverColorsKey.self] } set { self[CoverColorsKey.self] = newValue } }
}
public struct AppCoverAccentTheme<Content: View>: View {
    @Environment(\.appTheme) private var theme
    let colors: AppCoverColors?; let content: Content
    public init(colors: AppCoverColors?, @ViewBuilder content: () -> Content) { self.colors = colors; self.content = content() }
    public var body: some View {
        content.environment(\.appTheme, colors.map { theme.withCoverAccent($0) } ?? theme)
            .environment(\.appCoverColors, colors).tint((colors?.accent ?? theme.colors.primary).color)
    }
}

private extension AppTheme {
    func withCoverAccent(_ cover: AppCoverColors) -> AppTheme {
        let palette = AppColors(
            background: colors.background,
            onBackground: colors.onBackground,
            surface: colors.surface,
            onSurface: colors.onSurface,
            surfaceContainerLowest: colors.surfaceContainerLowest,
            surfaceContainerLow: colors.surfaceContainerLow,
            surfaceContainer: colors.surfaceContainer,
            surfaceContainerHigh: colors.surfaceContainerHigh,
            surfaceContainerHighest: colors.surfaceContainerHighest,
            onSurfaceVariant: colors.onSurfaceVariant,
            outline: colors.outline,
            outlineVariant: colors.outlineVariant,
            primary: cover.accent,
            onPrimary: cover.onAccent,
            primaryContainer: cover.accentContainer,
            onPrimaryContainer: cover.onAccentContainer,
            secondary: colors.secondary,
            onSecondary: colors.onSecondary,
            secondaryContainer: colors.secondaryContainer,
            onSecondaryContainer: colors.onSecondaryContainer,
            tertiary: colors.tertiary,
            onTertiary: colors.onTertiary,
            tertiaryContainer: colors.tertiaryContainer,
            onTertiaryContainer: colors.onTertiaryContainer,
            error: colors.error,
            onError: colors.onError,
            errorContainer: colors.errorContainer,
            inverseSurface: colors.inverseSurface,
            inverseOnSurface: colors.inverseOnSurface,
            inversePrimary: colors.inversePrimary,
            scrim: colors.scrim,
            appBackground: colors.appBackground,
            surfaceRaised: colors.surfaceRaised,
            surfaceCard: colors.surfaceCard,
            surfaceOverlay: colors.surfaceOverlay,
            surfaceSelected: cover.accentContainer,
            onSurfaceSelected: cover.onAccentContainer,
            labelAccent: colors.labelAccent,
            barEdge: colors.barEdge
        )
        return AppTheme(id: id, name: name, kind: kind, colors: palette, groundPattern: groundPattern)
    }
}
