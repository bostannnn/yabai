import SwiftUI

public struct LoopColors: Sendable {
    public let background, onBackground, raised, muted, primary, onPrimary: Color
    public let action, onAction, positive, highlight, alert, danger: Color
    public let highContrast: Bool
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
            alert: appTheme.colors.error.color, danger: appTheme.colors.error.color, highContrast: false)
    }
}
