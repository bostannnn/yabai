/// Surface and reader roles for the active palette. The sync and source families await
/// secondary, on-secondary, on-tertiary, tertiary-container and on-tertiary-container
/// in the design system.
public struct UnifiedReaderSemanticColors: Equatable, Hashable, Sendable {
    public let isDark: Bool
    public let appBackground: AppRGBA
    public let surfaceBase: AppRGBA
    public let surfaceRaised: AppRGBA
    public let surfaceCard: AppRGBA
    public let surfaceOverlay: AppRGBA
    public let surfaceSelected: AppRGBA
    public let onSurfaceSelected: AppRGBA
    public let readerChrome: AppRGBA
    public let readerChromeElevated: AppRGBA
    public let readerScrim: AppRGBA
    public let readerCanvas: AppRGBA
    public let readerAccent: AppRGBA
    public let onReaderAccent: AppRGBA
    public let readerAccentContainer: AppRGBA
    public let onReaderAccentContainer: AppRGBA

    public init(theme: AppTheme) {
        let colors = theme.colors
        isDark = theme.isDark
        appBackground = colors.appBackground
        surfaceBase = colors.surface
        surfaceRaised = colors.surfaceRaised
        surfaceCard = colors.surfaceCard
        surfaceOverlay = colors.surfaceOverlay
        surfaceSelected = colors.surfaceSelected
        onSurfaceSelected = colors.onSurfaceSelected
        readerChrome = colors.scrim.replacingAlpha(isDark ? 0.94 : 0.88)
        readerChromeElevated = colors.surfaceContainerHighest.replacingAlpha(isDark ? 0.98 : 0.94)
        readerScrim = colors.scrim.replacingAlpha(isDark ? 0.74 : 0.46)
        readerCanvas = isDark ? colors.surfaceContainerLowest : colors.scrim
        readerAccent = colors.primary
        onReaderAccent = colors.onPrimary
        readerAccentContainer = colors.primaryContainer
        onReaderAccentContainer = colors.onPrimaryContainer
    }
}

public extension AppTheme {
    var semanticColors: UnifiedReaderSemanticColors { .init(theme: self) }
}
