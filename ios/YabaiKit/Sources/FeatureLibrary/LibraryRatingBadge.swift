import SwiftUI
import YabaiUI

public struct RatingBadge: View {
  @Environment(\.appTheme) private var theme
  let state: LibraryRatingBadgeState
  public init(state: LibraryRatingBadgeState) { self.state = state }
  public var body: some View {
    AppCoverBadge(color: .secondaryContainer) {
      HStack(spacing: AppLayout.smallGap) {
        AppIcon(.Star, size: RatingBadgeSizes.icon)
        Text(state.label).appTextStyle(DesignTokens.Typography.labelSmall)
      }.padding(.horizontal, AppLayout.countGap).padding(.vertical, AppLayout.smallGap)
        .foregroundStyle(theme.colors[.onSecondaryContainer].color)
    }.accessibilityLabel(state.contentDescription)
  }
}
private enum RatingBadgeSizes { static let icon: CGFloat = 13 }
public typealias LibraryRatingBadge = RatingBadge
