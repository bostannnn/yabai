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
  public let onAccent: AppRGBA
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
extension EnvironmentValues {
  @Entry package var readerBarsOverDark = false

  package var readerBarTokens: ReaderOverlayTokens {
    readerOverlayTokens(theme: appTheme, overDark: readerBarsOverDark)
  }
}

public func readerOverlayTokens(theme: AppTheme, overDark: Bool = false) -> ReaderOverlayTokens {
  let c = theme.colors
  let dark = c[.background].readerLuminance < 0.5
  let shapes = ReaderOverlayShapes(
    button: DesignTokens.Radius.radiusControl, controlBar: DesignTokens.Radius.radiusControl,
    previewItem: DesignTokens.Radius.radiusCover)
  if overDark && !dark {
    let ground = c.inverseSurface
    let text = c.inverseOnSurface
    func ink(_ share: Double) -> AppRGBA {
      AppRGBA(red: ground.red + (text.red - ground.red) * share,
              green: ground.green + (text.green - ground.green) * share,
              blue: ground.blue + (text.blue - ground.blue) * share, alpha: 1)
    }
    return .init(colors: .init(
      container: ground, elevatedContainer: ink(0.10), selectedContainer: ink(0.16),
      primaryText: text, secondaryText: ink(0.74), tertiaryText: ink(0.60), mutedText: ink(0.60),
      track: ink(0.24), progress: text, accent: c.inversePrimary, onAccent: ground, fallbackPage: ground),
      shapes: shapes, containerToken: .inverseSurface)
  }
  return .init(
    colors: .init(
      container: c[dark ? .surfaceContainerLow : .surfaceContainerHigh],
      elevatedContainer: c[dark ? .surfaceContainerHigh : .surfaceContainerHighest],
      selectedContainer: c[.primaryContainer],
      primaryText: c[.onSurface], secondaryText: c[.onSurfaceVariant], tertiaryText: c[.outline],
      mutedText: c[.outline],
      track: c[.outlineVariant], progress: c[.onSurface], accent: theme.controlAccent, onAccent: theme.onControlAccent,
      fallbackPage: c[.background]),
    shapes: shapes,
    containerToken: dark ? .surfaceContainerLow : .surfaceContainerHigh)
}
