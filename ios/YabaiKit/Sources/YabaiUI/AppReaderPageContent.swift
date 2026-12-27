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
