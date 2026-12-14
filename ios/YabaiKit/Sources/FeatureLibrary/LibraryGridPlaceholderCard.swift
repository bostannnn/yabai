import SwiftUI
import YabaiUI

public struct LibraryGridPlaceholderCard: View {
  @Environment(\.appTheme) private var theme
  public init() {}
  public var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.countGap) {
      RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover).aspectRatio(
        CGFloat(LibraryCoverAspectRatio), contentMode: .fit)
      RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover).frame(
        height: AppLayout.controlInset)
      GeometryReader { proxy in
        RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover).frame(
          width: proxy.size.width * 0.6)
      }.frame(height: AppLayout.controlInset)
    }.foregroundStyle(theme.colors[.surfaceRaised].color).appSkeletonPulse().accessibilityHidden(
      true)
  }
}
