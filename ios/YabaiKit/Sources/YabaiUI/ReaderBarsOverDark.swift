import SwiftUI

package extension AppTheme {
    /// Keep the theme's identity and use its own inverse pair, including for character themes.
    var overDarkPages: AppTheme {
        let c = colors
        guard c.background.readerLuminance >= 0.5 else { return self }
        let ground = c.inverseSurface, text = c.inverseOnSurface, action = c.inversePrimary
        func mix(_ share: Double) -> AppRGBA {
            AppRGBA(red: ground.red + (text.red - ground.red) * share,
                    green: ground.green + (text.green - ground.green) * share,
                    blue: ground.blue + (text.blue - ground.blue) * share, alpha: 1)
        }
        let dark = AppColors(
            background: ground, onBackground: text, surface: ground, onSurface: text,
            surfaceContainerLowest: ground, surfaceContainerLow: ground, surfaceContainer: mix(0.06),
            surfaceContainerHigh: mix(0.10), surfaceContainerHighest: mix(0.14),
            onSurfaceVariant: mix(0.74), outline: mix(0.60), outlineVariant: mix(0.24),
            primary: action, onPrimary: ground, primaryContainer: mix(0.14), onPrimaryContainer: text,
            secondary: c.secondary, onSecondary: c.onSecondary, secondaryContainer: c.secondaryContainer,
            onSecondaryContainer: c.onSecondaryContainer, tertiary: c.tertiary, onTertiary: c.onTertiary,
            tertiaryContainer: c.tertiaryContainer, onTertiaryContainer: c.onTertiaryContainer,
            error: c.error, onError: c.onError, errorContainer: c.errorContainer,
            inverseSurface: ground, inverseOnSurface: text, inversePrimary: action, scrim: c.scrim,
            appBackground: ground, surfaceRaised: mix(0.06), surfaceCard: mix(0.06), surfaceOverlay: mix(0.10),
            surfaceSelected: mix(0.14), onSurfaceSelected: text, labelAccent: action, barEdge: mix(0.24))
        return AppTheme(id: id, name: name, kind: kind, colors: dark, groundPattern: groundPattern)
    }
}

extension AppTheme {
    // An inverse theme shares its ID with the light one. Do not recolour unrelated overrides
    // such as readerErrorTheme, which changes only the paper and text.
    var usesInversePalette: Bool {
        colors.background == colors.inverseSurface && colors.primary == colors.inversePrimary
    }

    var loopPalette: LoopColors? {
        guard let base = LoopColors.palettes[id] else { return nil }
        guard usesInversePalette else { return base }
        let c = colors
        return LoopColors(background: c.background.color, onBackground: c.onBackground.color,
                          raised: c.surfaceContainerHigh.color, muted: c.onSurfaceVariant.color,
                          primary: c.primary.color, onPrimary: c.onPrimary.color,
                          action: c.primary.color, onAction: c.onPrimary.color,
                          positive: base.positive, highlight: base.highlight, alert: base.alert, danger: base.danger,
                          surfaceContainerHigh: c.surfaceContainerHigh.color, surfaceContainer: c.surfaceContainer.color,
                          spot: c.primary.color, highContrast: base.highContrast)
    }
}
