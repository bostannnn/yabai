import SwiftUI
import YabaiUI

public struct ReaderOverlayColors: Hashable, Sendable {
  public let container: AppRGBA
  public let elevatedContainer: AppRGBA
  public let selectedContainer: AppRGBA
  public let primaryText: AppRGBA
  public let secondaryText: AppRGBA
  public let tertiaryText: AppRGBA
  public let mutedText: AppRGBA
  public let track: AppRGBA
  public let progress: AppRGBA
  public let accent: AppRGBA
  public let fallbackPage: AppRGBA
}
public struct ReaderOverlayShapes: Hashable, Sendable {
  public let button: CGFloat
  public let controlBar: CGFloat
  public let previewItem: CGFloat
}
public struct ReaderOverlayTokens: Hashable, Sendable {
  public let colors: ReaderOverlayColors
  public let shapes: ReaderOverlayShapes
  public let containerToken: AppColorToken
}
public func readerOverlayTokens(theme: AppTheme) -> ReaderOverlayTokens {
  let c = theme.colors
  let dark = c[.background].readerLuminance < 0.5
  return .init(
    colors: .init(
      container: c[dark ? .surfaceContainerLow : .surfaceContainerHigh],
      elevatedContainer: c[dark ? .surfaceContainerHigh : .surfaceContainerHighest],
      selectedContainer: c[.primaryContainer],
      primaryText: c[.onSurface], secondaryText: c[.onSurfaceVariant], tertiaryText: c[.outline],
      mutedText: c[.outline],
      track: c[.outlineVariant], progress: c[.onSurface], accent: theme.controlAccent,
      fallbackPage: c[.background]),
    shapes: .init(
      button: DesignTokens.Radius.radiusControl, controlBar: DesignTokens.Radius.radiusControl,
      previewItem: DesignTokens.Radius.radiusCover),
    containerToken: dark ? .surfaceContainerLow : .surfaceContainerHigh)
}
