import SwiftUI
import YabaiUI

let LibrarySeriesStackRaise = AppLayout.controlInset
private struct LibrarySeriesStack: ViewModifier {
  @Environment(\.appTheme) private var theme
  func body(content: Content) -> some View {
    content.background {
      GeometryReader { proxy in
        ForEach([2, 1], id: \.self) { layer in
          let inset = CGFloat(layer) * LibrarySeriesStackSizes.inset
          let raise = CGFloat(layer) * AppLayout.countGap
          RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover)
            .fill(theme.colors[layer == 2 ? .surfaceContainerHighest : .surfaceContainerHigh].color)
            .overlay {
              RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover).stroke(
                theme.colors[.outlineVariant].color, lineWidth: AppLayout.hairline)
            }
            .frame(
              width: max(0, proxy.size.width - inset * 2),
              height: raise + DesignTokens.Radius.radiusCover * 2
            )
            .offset(x: inset, y: -raise)
        }
      }
    }
  }
}
private enum LibrarySeriesStackSizes { static let inset: CGFloat = 7 }
extension View { func librarySeriesStack() -> some View { modifier(LibrarySeriesStack()) } }
