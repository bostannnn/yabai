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
public struct ShelfPreviewCard: View {
  @Environment(\.loopReadingPane) private var pane
  let item: ReadableItem
  let title: String
  let supporting: String?
  let trailing: String?
  let provider: LibraryCoverURLProvider
  let enabled: Bool
  let covers: ShelfCoverLayout
  let progress: Float?
  let downloaded: Bool
  let read: Bool
  let menu: [AppContextAction]
  let action: () -> Void
  public init(
    item: ReadableItem, title: String, supportingText: String? = nil, trailingText: String? = nil,
    coverImageUrlProvider: @escaping LibraryCoverURLProvider, coverLoadingEnabled: Bool = true,
    covers: ShelfCoverLayout = .init(),
    progressFraction: Float? = nil, isDownloaded: Bool = false, isRead: Bool = false,
    contextActions: [AppContextAction] = [], onClick: @escaping () -> Void
  ) {
    self.item = item
    self.title = title
    supporting = supportingText
    trailing = trailingText
    provider = coverImageUrlProvider
    enabled = coverLoadingEnabled
    self.covers = covers
    progress = progressFraction
    downloaded = isDownloaded
    read = isRead
    menu = contextActions
    action = onClick
  }
  public var body: some View {
    LibraryCoverActionCard(
      item: item, title: title, coverImageUrlProvider: { enabled ? provider($0, $1) : nil },
      imageVariant: covers.imageVariant, isDownloaded: downloaded, isRead: read,
      supportingText: covers.showSupportingText ? supporting : nil, trailingText: trailing,
      reserveTrailingLine: true,
      progress: progress, contextActions: menu, onClick: action
    ).frame(width: pane ? nil : covers.width)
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
