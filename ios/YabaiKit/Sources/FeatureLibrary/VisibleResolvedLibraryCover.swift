import CoreModel
import SwiftUI
import YabaiUI

extension EnvironmentValues {
  @Entry var libraryOnlineCoverSources: Set<SourceType> = []
}

public struct VisibleResolvedLibraryCover: View {
  @Environment(\.libraryOnlineCoverSources) private var online
  @Environment(\.libraryCoverGeneration) private var generation
  let item: ReadableItem
  let provider: LibraryCoverURLProvider
  let visible: LibraryCoverVisibleAction
  let variant: LibraryCoverImageVariant
  let enabled: Bool
  let downloaded: Bool
  let read: Bool
  let showReadBadge: Bool
  public init(
    item: ReadableItem, coverImageUrlProvider: @escaping LibraryCoverURLProvider,
    onCoverVisible: @escaping LibraryCoverVisibleAction,
    imageVariant: LibraryCoverImageVariant = .Grid,
    enabled: Bool = true, isDownloaded: Bool = false, isRead: Bool = false, showReadBadge: Bool = true
  ) {
    self.item = item
    provider = coverImageUrlProvider
    visible = onCoverVisible
    variant = imageVariant
    self.enabled = enabled
    downloaded = isDownloaded
    read = isRead
    self.showReadBadge = showReadBadge
  }
  public var body: some View {
    ResolvedLibraryCover(
      item: item, coverImageUrlProvider: provider, imageVariant: variant, isDownloaded: downloaded,
      isRead: read, showReadBadge: showReadBadge
    )
    .task(latest: VisibilityKey(item: item, variant: variant, generation: generation, enabled: enabled))
    { if enabled { visible(item, variant) } }
    .onLatest(of: online.contains(item.sourceType)) { _, reachable in
      if reachable && enabled && nonblank(provider(item, variant)) == nil { visible(item, variant) }
    }
  }
  private struct VisibilityKey: Hashable {
    let item: ReadableItem
    let variant: LibraryCoverImageVariant
    let generation: Int64
    let enabled: Bool
  }
}
