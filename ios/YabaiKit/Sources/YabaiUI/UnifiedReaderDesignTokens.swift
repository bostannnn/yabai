import Foundation

/// The Material type scale shared by every palette. The design system also names
/// titleMedium as rowTitle and labelLarge as button.
public enum AppMaterialTypography {
    public static let displayLarge = style(57, 64, 500)
    public static let displayMedium = style(45, 52, 500)
    public static let displaySmall = style(36, 44, 500)
    public static let headlineLarge = style(32, 40, 500)
    public static let headlineMedium = style(28, 36, 500)
    public static let headlineSmall = style(24, 32, 500)
    public static let titleLarge = style(22, 28, 600)
    public static let titleMedium = style(DesignTokens.Typography.rowTitle)
    public static let titleSmall = style(14, 20, 600)
    public static let bodyLarge = style(DesignTokens.Typography.bodyLarge)
    public static let bodyMedium = style(DesignTokens.Typography.bodyMedium)
    public static let bodySmall = style(DesignTokens.Typography.bodySmall)
    public static let labelLarge = style(DesignTokens.Typography.button)
    public static let labelMedium = style(DesignTokens.Typography.labelMedium)
    public static let labelSmall = style(DesignTokens.Typography.labelSmall)

    private static func style(_ size: CGFloat, _ lineHeight: CGFloat, _ weight: Int) -> AppTextStyle {
        AppTextStyle(size: size, lineHeight: lineHeight, weight: weight,
                     letterSpacingEm: nil, family: .sans, group: "material")
    }

    private static func style(_ token: AppTextStyle) -> AppTextStyle {
        style(token.size, token.lineHeight, token.weight)
    }
}

public enum AppMaterialShapes {
    public static let extraSmall = DesignTokens.Radius.radiusCover
    public static let small = DesignTokens.Radius.radiusControl
    public static let medium = DesignTokens.Radius.radiusControl
    public static let large = DesignTokens.Radius.radiusContainer
    public static let extraLarge = DesignTokens.Radius.radiusContainer
}
