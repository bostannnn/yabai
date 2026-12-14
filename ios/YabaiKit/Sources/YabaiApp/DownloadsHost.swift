import AppCore
import CoreModel
import FeatureDownloads
import FeatureLibrary
import SwiftUI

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
        onOpenBookPage: { route.requestBook($0, source: $1, downloads: true) }
      ) {
        LibraryBookPageHost(route: route, page: route.downloadBook)
      })
  }
}
