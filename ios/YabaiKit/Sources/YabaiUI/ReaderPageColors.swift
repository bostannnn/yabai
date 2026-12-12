import Foundation

public struct ReaderPageColors: Hashable, Sendable {
  public var page: AppRGBA
  public var text: AppRGBA
  public var number: AppRGBA
  public var raised: AppRGBA
  public init(page: AppRGBA, text: AppRGBA, number: AppRGBA, raised: AppRGBA) {
    self.page = page
    self.text = text
    self.number = number
    self.raised = raised
  }
  public var isLight: Bool { page.readerLuminance > 0.5 }
}
extension AppRGBA {
  public var readerLuminance: Double {
    func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
    return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
  }
  public func replacingAlpha(_ alpha: Double) -> AppRGBA {
    .init(red: red, green: green, blue: blue, alpha: alpha)
  }
}
public enum ReaderPageColor: String, CaseIterable, Sendable {
  case Paper, Sepia, Grey, Dusk, Black
  public var label: String { rawValue }
  public var colors: ReaderPageColors {
    let values: (UInt32, UInt32, UInt32, UInt32) =
      switch self {
      case .Paper: (0xFAF7F0, 0x1E1C19, 0x8A857C, 0xF0ECE2)
      case .Sepia: (0xF2E6CC, 0x3B2E1C, 0x857358, 0xE8DABB)
      case .Grey: (0xD8D8D4, 0x212121, 0x6B6B67, 0xCCCCC7)
      case .Dusk: (0x24272C, 0xD7D4CC, 0x878580, 0x30343A)
      case .Black: (0x000000, 0xC9C6BF, 0x6F6D68, 0x17171A)
      }
    func rgba(_ v: UInt32) -> AppRGBA {
      .init(
        red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255,
        blue: Double(v & 255) / 255, alpha: 1)
    }
    return .init(
      page: rgba(values.0), text: rgba(values.1), number: rgba(values.2), raised: rgba(values.3))
  }
}

extension AppTheme {
  /// Kotlin ReaderErrorContent's local MaterialTheme color overrides.
  public func readerErrorTheme(_ page: ReaderPageColors) -> AppTheme {
    let c = colors
    return AppTheme(
      id: id, name: name, kind: kind,
      colors: AppColors(
        background: page.page,
        onBackground: c.onBackground,
        surface: c.surface,
        onSurface: page.text,
        surfaceContainerLowest: c.surfaceContainerLowest,
        surfaceContainerLow: c.surfaceContainerLow,
        surfaceContainer: c.surfaceContainer,
        surfaceContainerHigh: c.surfaceContainerHigh,
        surfaceContainerHighest: c.surfaceContainerHighest,
        onSurfaceVariant: page.text.replacingAlpha(0.72),
        outline: c.outline,
        outlineVariant: c.outlineVariant,
        primary: c.primary,
        onPrimary: c.onPrimary,
        primaryContainer: c.primaryContainer,
        onPrimaryContainer: c.onPrimaryContainer,
        secondary: c.secondary,
        onSecondary: c.onSecondary,
        secondaryContainer: c.secondaryContainer,
        onSecondaryContainer: c.onSecondaryContainer,
        tertiary: c.tertiary,
        onTertiary: c.onTertiary,
        tertiaryContainer: c.tertiaryContainer,
        onTertiaryContainer: c.onTertiaryContainer,
        error: c.error,
        onError: c.onError,
        errorContainer: c.errorContainer,
        inverseSurface: c.inverseSurface,
        inverseOnSurface: c.inverseOnSurface,
        inversePrimary: c.inversePrimary,
        scrim: c.scrim,
        appBackground: c.appBackground,
        surfaceRaised: c.surfaceRaised,
        surfaceCard: c.surfaceCard,
        surfaceOverlay: c.surfaceOverlay,
        surfaceSelected: c.surfaceSelected,
        onSurfaceSelected: c.onSurfaceSelected,
        labelAccent: c.labelAccent,
        barEdge: c.barEdge
      ), groundPattern: groundPattern)
  }
}
