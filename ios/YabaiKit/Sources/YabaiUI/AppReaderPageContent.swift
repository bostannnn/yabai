import SwiftUI

extension AppTheme {
  /// Comics' canvas palette, from ComicPagesState.kt. Kept in the kit like ReaderPageColors.
  public var comicReaderPageColors: ReaderPageColors {
    let canvas = colors[isDark ? .surfaceContainerLowest : .scrim].replacingAlpha(1)
    let text = AppRGBA(red: 231/255, green: 234/255, blue: 238/255, alpha: 1)
    let number = AppRGBA(red: 138/255, green: 144/255, blue: 153/255, alpha: 1)
    return .init(page: canvas, text: text, number: number,
      raised: .init(red: canvas.red * 0.92 + text.red * 0.08,
        green: canvas.green * 0.92 + text.green * 0.08,
        blue: canvas.blue * 0.92 + text.blue * 0.08, alpha: 1))
  }
}

/// A cover-shaped hit target, without button chrome; used by reader thumbnails.
public struct AppReaderThumbnail<Content: View>: View {
  let selected: Bool
  let ring: CGFloat
  let accent: Color
  let action: () -> Void
  let content: Content
  public init(selected: Bool, ring: CGFloat, accent: Color, action: @escaping () -> Void,
              @ViewBuilder content: () -> Content) {
    self.selected = selected; self.ring = ring; self.accent = accent; self.action = action
    self.content = content()
  }
  public var body: some View {
    Button(action: action) {
      content.padding(selected ? ring : 0)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover))
        .overlay {
          RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover)
            .strokeBorder(accent.opacity(selected ? 1 : 0), lineWidth: ring)
        }
        .contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
  }
}
