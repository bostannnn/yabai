import FeatureLibrary
import SwiftUI
import YabaiUI

private enum ShelfSkeleton {
  static let count = 3
  static let titleWidth: CGFloat = 180
  static let lineWidth: CGFloat = 120
  static let lineHeight: CGFloat = 18
  static let tabWidths: [CGFloat] = [118, 92, 96]
}
public struct ShelfPreviewPlaceholderRow: View {
  let width: CGFloat
  let count: Int
  let supporting: Bool
  public init(
    coverWidth: CGFloat = CGFloat(LibraryCoverSize.Small.cellSizeDp), count: Int = 3,
    showSupportingLine: Bool = true
  ) {
    width = coverWidth
    self.count = max(0, count)
    supporting = showSupportingLine
  }
  public var body: some View {
    HStack(alignment: .top, spacing: LoopReadingLayout.shelfColumnGap) {
      ForEach(0..<count, id: \.self) { _ in
        VStack(alignment: .leading, spacing: AppLayout.countGap) {
          ShelfSkeletonBlock().aspectRatio(CGFloat(LibraryCoverAspectRatio), contentMode: .fit)
          ShelfSkeletonBlock().frame(height: DesignTokens.Typography.labelMedium.lineHeight)
          if supporting {
            ShelfSkeletonBlock().frame(height: DesignTokens.Typography.bodySmall.lineHeight)
          }
          ShelfSkeletonBlock().frame(height: DesignTokens.Typography.labelSmall.lineHeight)
        }.shelfColumn(width: width, count: count)
      }
    }.appSkeletonPulse()
  }
}
public struct LibraryShelvesSlotPlaceholder: View {
  @Environment(\.loopReadingPane) private var pane
  public init() {}
  public var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
      HStack(spacing: AppLayout.sheetLabelTop) {
        VStack(alignment: .leading, spacing: AppLayout.actionGap) {
          ShelfSkeletonBlock().frame(maxWidth: ShelfSkeleton.titleWidth).frame(
            height: ShelfSkeleton.lineHeight)
          ShelfSkeletonBlock().frame(maxWidth: ShelfSkeleton.lineWidth).frame(
            height: ShelfSkeleton.lineHeight)
        }.frame(maxWidth: .infinity, alignment: .leading)
        let jacket = pane ? LoopReadingLayout.smallWidth : LoopReadingLayout.jacketWidth
        ShelfSkeletonBlock().frame(width: jacket, height: jacket / CGFloat(LibraryCoverAspectRatio))
      }.padding(AppLayout.inset).appSkeletonPulse()
      VStack(alignment: .leading, spacing: AppLayout.sheetLabelTop) {
        HStack(spacing: AppLayout.headingGap) {
          ForEach(ShelfSkeleton.tabWidths, id: \.self) { width in
            ShelfSkeletonBlock().frame(width: width, height: AppTabPillDefaults.height)
          }
        }
        ScrollView(.horizontal) {
          ShelfPreviewPlaceholderRow(coverWidth: pane ? LoopReadingLayout.smallWidth : LoopReadingLayout.stripWidth)
        }.scrollDisabled(true)
          .scrollIndicators(.hidden)
      }
    }.accessibilityIdentifier(LibraryShelvesSlotPlaceholderTag)
  }
}

private struct ShelfSkeletonBlock: View {
  @Environment(\.appTheme) private var theme
  var body: some View {
    RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover).fill(
      theme.colors[.surfaceOverlay].color
    ).accessibilityHidden(true)
  }
}
