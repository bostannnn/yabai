import SwiftUI
import YabaiUI

public enum LibraryItemMenuButtonStyle { case Tonal, CompactOverlay, CompactInline }
public struct LibraryItemMenuButton: View {
  @Environment(\.appTheme) private var theme
  let action: () -> Void
  let style: LibraryItemMenuButtonStyle
  public init(style: LibraryItemMenuButtonStyle = .Tonal, onClick: @escaping () -> Void) {
    self.style = style
    action = onClick
  }
  public var body: some View {
    switch style {
    case .Tonal:
      AppIconButton(
        .MoreVert, label: "More actions", tonal: true, size: AppLayout.iconButtonSize,
        iconSize: AppLayout.smallIcon, action: action)
    case .CompactOverlay, .CompactInline:
      AppCoverButton("More actions", action: action) {
        Canvas { context, size in
          let vertical = style == .CompactOverlay
          let radius =
            vertical ? LibraryItemMenuSizes.overlayRadius : LibraryItemMenuSizes.inlineRadius
          let gap = vertical ? LibraryItemMenuSizes.overlayGap : LibraryItemMenuSizes.inlineGap
          for position in [-1, 0, 1] {
            let center = CGPoint(
              x: size.width / 2 + (vertical ? 0 : CGFloat(position) * gap),
              y: size.height / 2 + (vertical ? CGFloat(position) * gap : 0))
            context.fill(
              Path(
                ellipseIn: CGRect(
                  x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
              ), with: .color(theme.colors[.onSurfaceVariant].color))
          }
        }.frame(
          width: style == .CompactOverlay ? AppLayout.chipHeight : LibraryItemMenuSizes.inline,
          height: style == .CompactOverlay ? AppLayout.chipHeight : LibraryItemMenuSizes.inline
        )
        .background {
          if style == .CompactOverlay {
            RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover).fill(
              theme.colors[.surfaceRaised].color)
          }
        }
      }
    }
  }
}
private enum LibraryItemMenuSizes {
  static let inline: CGFloat = 32
  static let overlayRadius: CGFloat = 1.6, overlayGap: CGFloat = 5.2
  static let inlineRadius: CGFloat = 1.45, inlineGap: CGFloat = 4.6
}
