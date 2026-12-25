import Foundation

/// Loop's Manrope axis values for the five named Kotlin weights.
public enum AppWeight {
    public static let supporting = 510
    public static let caption = 560
    public static let strong = 690
    public static let heading = 780
    public static let heavy = 800
}

/// The Material type scale shared by every palette. The design system also names
/// titleMedium as rowTitle and labelLarge as button.
public enum AppMaterialTypography {
    public static let displayLarge = style(57, 60, AppWeight.heavy, -0.06)
    public static let displayMedium = style(48, 52, AppWeight.heavy, -0.06)
    public static let displaySmall = style(36, 40, AppWeight.heavy, -0.055)
    public static let headlineLarge = style(32, 37, AppWeight.heavy, -0.045)
    public static let headlineMedium = style(28, 33, 790, -0.045)
    public static let headlineSmall = style(24, 29, 790, -0.04)
    public static let titleLarge = style(22, 27, 790, -0.038)
    public static let titleMedium = style(DesignTokens.Typography.rowTitle)
    public static let titleSmall = style(14, 20, 690, -0.02)
    public static let bodyLarge = style(DesignTokens.Typography.bodyLarge)
    public static let bodyMedium = style(DesignTokens.Typography.bodyMedium)
    public static let bodySmall = style(DesignTokens.Typography.bodySmall)
    public static let labelLarge = style(DesignTokens.Typography.button)
    public static let labelMedium = style(DesignTokens.Typography.labelMedium)
    public static let labelSmall = style(DesignTokens.Typography.labelSmall)

    private static func style(_ size: CGFloat, _ lineHeight: CGFloat, _ weight: Int, _ spacing: CGFloat?) -> AppTextStyle {
        AppTextStyle(size: size, lineHeight: lineHeight, weight: weight,
                     letterSpacingEm: spacing, family: .sans, group: "material")
    }

    private static func style(_ token: AppTextStyle) -> AppTextStyle {
        style(token.size, token.lineHeight, token.weight, token.letterSpacingEm)
    }
}

public enum AppMaterialShapes {
    public static let extraSmall = DesignTokens.Radius.radiusCover
    public static let small = DesignTokens.Radius.radiusControl
    public static let medium = DesignTokens.Radius.radiusControl
    public static let large = DesignTokens.Radius.radiusContainer
    public static let extraLarge = DesignTokens.Radius.radiusContainer
}
