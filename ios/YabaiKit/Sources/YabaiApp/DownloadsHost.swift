import AppCore
import CoreModel
import FeatureDownloads
import FeatureLibrary
import SwiftUI

extension LibraryRoute {
  func browseFromDownloads(_ origin: LibraryScreenKey) {
    // A drag dismissal does not navigate. A tap can finish after a new route or reader opens.
    let owner = graph.owner
    let current = owner.routeState
    guard current.topLevel == .Library, current.activeReader == nil, current.selectedItemId == nil,
      libraryScreenKey(current) == origin
    else { return }
    pendingBook = nil
    book.close()
    if current.isSeriesBrowseActive { owner.openLibrarySource(current.selectedSource) }
  }
}

// Keep only offsets so a closed sheet does not retain an old catalog. Build on first use.
@MainActor final class DownloadItemIndex {
  private var revision: Int?
  private var offsets = ModelStringMap<Int>()

  func item<C: RandomAccessCollection>(_ id: String, in items: C, revision: Int) -> ReadableItem?
    where C.Element == ReadableItem, C.Index == Int
  {
    if self.revision != revision {
      offsets = ModelStringMap(items.indices.lazy.map { (items[$0].id, $0) },
                               uniquingKeysWith: { first, _ in first })
      self.revision = revision
    }
    guard let offset = offsets[id], items.indices.contains(offset) else { return nil }
    return items[offset]
  }
}

struct DownloadsHost: ViewModifier {
  @State private var index = DownloadItemIndex()
  let route: LibraryRoute

  func body(content: Content) -> some View {
    let owner = route.graph.owner
    let items = route.ui.items
    let revision = route.itemsRevision
    content.modifier(
      DownloadsSheet(
        isPresented: Binding(
          get: { owner.isDownloadsSheetVisible },
          set: {
            if !$0 { owner.hideDownloadsSheet() }
          }), snapshot: owner.downloadsSnapshot, itemsRevision: revision,
        itemResolver: { [index] id in index.item(id, in: items, revision: revision) },
        coverImageUrlProvider: owner.coverImageUrlFor, onCoverVisible: owner.ensureCoverCached,
        onDismiss: {
          owner.hideDownloadsSheet()
          route.downloadBook.close()
          if route.pendingBook?.downloads == true { route.pendingBook = nil }
        },
        onCancel: owner.cancelDownload, onRemove: owner.removeDownload,
        onRetry: owner.retryDownload,
        onClearCompleted: owner.clearCompletedDownloads, onReadEntry: owner.openDownloadedEntry,
        onOpenBookPage: { route.requestBook($0, source: $1, downloads: true) },
        onBrowseLibrary: { [origin = route.key] in route.browseFromDownloads(origin) },
        downloadedItemIds: route.ui.downloadedRemoteItemIds, onDownload: owner.onDownloadRemoteItems,
        availabilityKnown: route.ui.isRemoteItemLocalStateKnown,
        downloadedItems: owner.isDownloadsSheetVisible && owner.downloadsSnapshot.entries.isEmpty
          ? items.filter { route.ui.locallyAvailableRemoteItemIds.contains($0.id) } : []
      ) {
        LibraryBookPageHost(route: route, page: route.downloadBook)
      })
  }
}
