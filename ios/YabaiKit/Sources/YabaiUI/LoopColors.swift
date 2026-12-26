import SwiftUI

public struct LoopColors: Equatable, Sendable {
    public let background, onBackground, raised, muted, primary, onPrimary: Color
    public let action, onAction, positive, highlight, alert, danger: Color
    public let surfaceContainerHigh, surfaceContainer, spot: Color
    public let highContrast: Bool
    public var hair: Color { onBackground.opacity(highContrast ? 0.6 : 0.11) }
    // Match Kotlin's sRGB blends, including on the raised panel surface.
    package var soft: Color { background.mix(with: onBackground, by: 0.06, in: .device) }
    /// What a page that stepped back leaves in sight: black, or on a light page its own paper, darker.
    /// It lies beside the tinted page, so it carries the tint of an open sheet already.
    var behindPage: Color {
        let ink = background.resolve(in: EnvironmentValues())
        let light = 0.2126 * ink.linearRed + 0.7152 * ink.linearGreen + 0.0722 * ink.linearBlue
        guard light >= 0.5 else { return .black }
        return background.mix(with: onBackground, by: 0.16, in: .device).mix(with: Self.rgb(0x080713), by: AppSheetMetrics.dim, in: .device)
    }
    var key: Color { highContrast ? onBackground : onBackground.mix(with: action, by: 0.64, in: .device) }
    public var onWash: Color { self == Self.palettes[.panelPop] ? key : action }
    private static let mutedFadesOnWash: [AppThemeID] = [.panelPop, .blueprint, .terminal95, .vhsNight]
    public var mutedOnWash: Color {
        Self.mutedFadesOnWash.contains { self == Self.palettes[$0] }
            ? onBackground.mix(with: muted, by: 0.8, in: .device) : muted
    }
    package func filterInk(selected: Bool) -> (label: Color, count: Color, background: Color) {
        selected ? (onWash, mutedOnWash, wash) : (onBackground, muted, .clear)
    }
    public var wash: Color { action.opacity(0.13) }
    public var edge: Color { action.opacity(highContrast ? 1 : 0.34) }

    static func rgb(_ hex: UInt32) -> Color {
        Color(.sRGB, red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255,
              blue: Double(hex & 255) / 255)
    }
}

public extension EnvironmentValues {
    // AppTheme already resolves System and legacy aliases at the scene boundary.
    var loopColors: LoopColors {
        appTheme.loopPalette ?? LoopColors(
            background: appTheme.colors.background.color, onBackground: appTheme.colors.onSurface.color,
            raised: appTheme.colors.surfaceContainerHigh.color, muted: appTheme.colors.onSurfaceVariant.color,
            primary: appTheme.colors.primary.color, onPrimary: appTheme.colors.onPrimary.color,
            action: appTheme.colors.primary.color, onAction: appTheme.colors.onPrimary.color,
            positive: appTheme.colors.tertiary.color, highlight: appTheme.colors.secondary.color,
            alert: appTheme.colors.error.color, danger: appTheme.colors.error.color,
            surfaceContainerHigh: appTheme.colors.surfaceContainerHigh.color,
            surfaceContainer: appTheme.colors.surfaceContainer.color, spot: appTheme.colors.tertiary.color,
            highContrast: false)
    }
}

// Native overlay models need the same action pair as SwiftUI, in sRGB.
public extension AppTheme {
    var controlAccent: AppRGBA { resolvedControlColor(LoopColors.palettes[id]?.action, fallback: colors.primary) }
    var onControlAccent: AppRGBA { resolvedControlColor(LoopColors.palettes[id]?.onAction, fallback: colors.onPrimary) }

    private func resolvedControlColor(_ color: Color?, fallback: AppRGBA) -> AppRGBA {
        guard !usesInversePalette, let value = color?.resolve(in: EnvironmentValues()) else { return fallback }
        return AppRGBA(red: Double(value.red), green: Double(value.green), blue: Double(value.blue), alpha: Double(value.opacity))
    }
}
