import SwiftUI

public struct LoopColors: Sendable {
    public let background, onBackground, raised, muted, primary, onPrimary: Color
    public let action, onAction, positive, highlight, alert, danger: Color
    public let surfaceContainerHigh, surfaceContainer, spot: Color
    public let highContrast: Bool
    public var journalGlow: Color {
        usesGraphite ? Self.rgb(0x9748FF) : action
    }
    private var usesGraphite: Bool { background == Self.palettes[.graphite]?.background }
    public var journalHourTop: Color { usesGraphite ? Self.rgb(0x49F9FF) : positive }
    public var journalHourBase: Color { usesGraphite ? Self.rgb(0x008DFF) : positive }
    public var journalPeak: Color { usesGraphite ? Self.rgb(0xFFCC19) : highlight }
    public var hair: Color { onBackground.opacity(highContrast ? 0.6 : 0.11) }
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
        LoopColors.palettes[appTheme.id] ?? LoopColors(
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
        guard let value = color?.resolve(in: EnvironmentValues()) else { return fallback }
        return AppRGBA(red: Double(value.red), green: Double(value.green), blue: Double(value.blue), alpha: Double(value.opacity))
    }
}
