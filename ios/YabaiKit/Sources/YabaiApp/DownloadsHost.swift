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
      libraryScreenKey(current, shelvesOpen: browser != nil) == origin
    else { return }
    pendingBook = nil
    book.close()
    closeShelf()
    if current.isSeriesBrowseActive { owner.openLibrarySource(current.selectedSource) }
  }
}

struct DownloadsHost: ViewModifier {
  let route: LibraryRoute

  func body(content: Content) -> some View {
    let owner = route.graph.owner
    let items = route.ui.items
    content.modifier(
      DownloadsSheet(
        isPresented: Binding(
          get: { owner.isDownloadsSheetVisible },
          set: {
            if !$0 { owner.hideDownloadsSheet() }
          }), snapshot: owner.downloadsSnapshot, itemsRevision: route.itemsRevision,
        itemResolver: { id in items.first { textEquals($0.id, id) } },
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
        downloadedItems: owner.isDownloadsSheetVisible && owner.downloadsSnapshot.entries.isEmpty
          ? items.filter { route.ui.locallyAvailableRemoteItemIds.contains($0.id) } : []
      ) {
        LibraryBookPageHost(route: route, page: route.downloadBook)
      })
  }
}
