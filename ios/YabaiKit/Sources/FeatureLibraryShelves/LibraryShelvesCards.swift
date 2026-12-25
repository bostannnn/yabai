import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

public struct ShelfCoverLayout: Hashable, Sendable {
  public var width: CGFloat
  public var imageVariant: LibraryCoverImageVariant
  public var showSupportingText: Bool
  public init(
    width: CGFloat = CGFloat(LibraryCoverSize.Small.cellSizeDp),
    imageVariant: LibraryCoverImageVariant = .Grid, showSupportingText: Bool = true
  ) {
    self.width = width
    self.imageVariant = imageVariant
    self.showSupportingText = showSupportingText
  }
}
extension View {
  /// Keep jacket width stable as the shelf count changes.
  @ViewBuilder func shelfColumn(width: CGFloat, pane: Bool = false, count: Int = 3, largeText: Bool = false) -> some View {
    if pane {
      self
    } else if width == LoopReadingLayout.stripWidth {
      containerRelativeFrame(.horizontal) { available, _ in
        shelfJacketWidth(available: available, count: count, largeText: largeText)
      }
    } else {
      frame(width: width)
    }
  }
}

func shelfJacketWidth(available: CGFloat, count: Int, largeText: Bool = false) -> CGFloat {
  let gap = LoopReadingLayout.shelfColumnGap
  if largeText { return min(CGFloat(LibraryCoverSize.Large.cellSizeDp), max(0, (available - gap) / 2)) }
  // The next jacket peeks in at the edge. Never shrink a short shelf to fit three.
  let limit = count <= 1 ? available : (available - gap) / 2
  return min(LoopReadingLayout.stripWidth, max(CGFloat(LibraryCoverSize.Small.cellSizeDp), limit))
}

public struct ShelfPreviewCard: View {
  @Environment(\.loopReadingPane) private var pane
  @Environment(\.dynamicTypeSize) private var type
  let item: ReadableItem
  let title: String
  let supporting: String?
  let trailing: String?
  let provider: LibraryCoverURLProvider
  let enabled: Bool
  let covers: ShelfCoverLayout
  var shelfCount = 3
  let progress: Float?
  let outOfReach: Bool
  let downloaded: Bool
  let read: Bool
  let menu: [AppContextAction]
  let action: () -> Void
  public init(
    item: ReadableItem, title: String, supportingText: String? = nil, trailingText: String? = nil,
    coverImageUrlProvider: @escaping LibraryCoverURLProvider, coverLoadingEnabled: Bool = true,
    covers: ShelfCoverLayout = .init(), shelfCount: Int = 3,
    progressFraction: Float? = nil, isDownloaded: Bool = false, isRead: Bool = false, outOfReach: Bool = false,
    contextActions: [AppContextAction] = [], onClick: @escaping () -> Void
  ) {
    self.item = item
    self.title = title
    supporting = supportingText
    trailing = trailingText
    provider = coverImageUrlProvider
    enabled = coverLoadingEnabled
    self.covers = covers
    self.shelfCount = shelfCount
    progress = progressFraction
    self.outOfReach = outOfReach
    downloaded = isDownloaded
    read = isRead
    menu = contextActions
    action = onClick
  }
  public var body: some View {
    LibraryCoverActionCard(
      item: item, title: title, coverImageUrlProvider: { enabled ? provider($0, $1) : nil },
      imageVariant: covers.imageVariant, isDownloaded: downloaded, isRead: read, outOfReach: outOfReach,
      supportingText: covers.showSupportingText ? supporting : nil, trailingText: trailing,
      reserveTrailingLine: true, progress: progress, shelfPreview: !pane, contextActions: menu, onClick: action
    ).shelfColumn(width: covers.width, pane: pane, count: shelfCount, largeText: type.isAccessibilitySize)
  }
}
public struct ShelfCover: View {
  let item: ReadableItem
  let provider: LibraryCoverURLProvider
  let visible: LibraryCoverVisibleAction
  let enabled: Bool
  let notify: Bool
  let variant: LibraryCoverImageVariant
  let downloaded: Bool
  let read: Bool
  public init(
    item: ReadableItem, coverImageUrlProvider: @escaping LibraryCoverURLProvider,
    onCoverVisible: @escaping LibraryCoverVisibleAction,
    coverLoadingEnabled: Bool = true, notifyVisibleOnCompose: Bool = true,
    imageVariant: LibraryCoverImageVariant = .ShelfRow,
    isDownloaded: Bool = false, isRead: Bool = false
  ) {
    self.item = item
    provider = coverImageUrlProvider
    visible = onCoverVisible
    enabled = coverLoadingEnabled
    notify = notifyVisibleOnCompose
    variant = imageVariant
    downloaded = isDownloaded
    read = isRead
  }
  public var body: some View {
    VisibleResolvedLibraryCover(
      item: item, coverImageUrlProvider: { enabled ? provider($0, $1) : nil },
      onCoverVisible: visible,
      imageVariant: variant, enabled: enabled && notify, isDownloaded: downloaded, isRead: read)
  }
}
