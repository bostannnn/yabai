import Foundation

/// Names retain the source JSON spelling. Arrays of these preserve the source order.
public struct AppNamedToken<Value: Equatable & Hashable & Sendable>: Equatable, Hashable, Sendable {
    public let name: String
    public let value: Value
}

public enum AppThemeKind: String, Sendable {
    case quiet
    case character
}

/// Geometry is in points (the design system's dp); colours include the pattern's opacity.
public enum AppGroundPattern: Equatable, Hashable, Sendable {
    case none
    case grid(spacing: CGFloat, lineWidth: CGFloat, color: AppRGBA)
    case grain(speckSize: ClosedRange<CGFloat>, tile: CGFloat, color: AppRGBA)
    /// A dot of `radius` at the centre of every `spacing` square (Terminal 95).
    case dots(spacing: CGFloat, radius: CGFloat, color: AppRGBA)
    /// A horizontal line of `lineWidth` at the top of every `spacing` band (VHS Night).
    case scanlines(spacing: CGFloat, lineWidth: CGFloat, color: AppRGBA)
}

/// Font metadata; AppFonts registers the bundled Manrope face once per process.
public struct AppFontFace: Equatable, Hashable, Sendable {
    public let family: String
    public let file: String
    public let weight: ClosedRange<Int>
    public let style: String
}

public struct AppTextStyle: Equatable, Hashable, Sendable {
    public let size: CGFloat
    public let lineHeight: CGFloat
    public let weight: Int
    public let letterSpacingEm: CGFloat?
    public let family: AppFontFamily
    public let group: String
}
