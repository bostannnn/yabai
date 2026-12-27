import AppCore
import CoreModel
import FeatureDownloads
import FeatureLibrary
import SwiftUI
import YabaiUI
import FeatureLibraryShelves
import FeatureSettings

func pileToShow(_ now: LibraryPile, firstSync: Bool, kept: LibraryPile?) -> LibraryPile {
  if !now.books.isEmpty || !now.isLoading { return now }
  if firstSync { return LibraryPile() }
  return kept ?? now
}

extension AppUiState {
  var isEmptyCatalogSyncing: Bool {
    sourceItems.isEmpty && !isSeriesBrowseActive && trimmed(selectedLibrarySearchQuery).isEmpty
      && selectedLibraryFilters.isEmpty && selectedSourceConnectivity != .Offline
      && libraryRefreshTopBarState().isRefreshing
  }
}

/// One home per source, independent of the lifetime of its tab and grid.
@MainActor final class LibraryPileRoute {
  private var pages: [SourceType: LibraryFoldPage] = [:]
  private var kept: [SourceType: LibraryPile] = [:]
  private(set) var current: LibraryFoldPage?

  func bookIsClosed(in source: SourceType) {
    pages[source]?.bookIsClosed()
  }

  func update(_ ui: AppUiState, actions: LibraryItemActionContext, read: @escaping (ReadableItem) -> Void) {
    let source = ui.selectedSource
    let firstSync = ui.isEmptyCatalogSyncing
    let loading = !ui.isSelectedSourceHydrated || firstSync
    let connected = source == .LOCAL || ui.connection(source).hasStoredSession
    let searching = !trimmed(ui.selectedLibrarySearchQuery).isEmpty
    let pile: LibraryPile
    if ui.isSeriesBrowseActive {
      current = nil
      return
    } else if searching {
      pile = kept[source] ?? .init(isLoading: true)
    } else if ui.sourceItems.isEmpty && (!loading || !connected) {
      current = nil
      kept[source] = nil
      pages[source] = nil
      return
    } else {
      let shelves = ui.libraryShelvesState
      let now = libraryPileOf(entries: shelves.pile, order: actions.readingOrderCard,
                              isLoading: loading || shelves.isLoading) { entry in
        let id = entry.item.id
        let progress = ui.displayProgressByItemId[id] ?? entry.progress
        return LibraryPileBook(entry: entry, progress: progress, pageCount: ui.displayPageCountByItemId[id],
          timeLeftMillis: progress.flatMap { try? ui.journalSnapshot.readingTimeLeftMillis(id, fraction: $0.fraction) })
      }
      pile = pileToShow(now, firstSync: firstSync, kept: kept[source])
      if !pile.isLoading { kept[source] = pile }
    }
    let page = pages[source] ?? LibraryFoldPage()
    pages[source] = page
    page.read = read
    page.details = actions.onOpenItemPage
    page.update(pile)
    current = page
  }
}

struct DownloadsButton: View {
  let state: DownloadsButtonState
  let open: () -> Void
  private var button: LoopDownloadsButton {
    LoopDownloadsButton(
      activeCount: state.activeCount, progress: state.progress, hasFailed: state.hasFailed,
      action: open)
  }
  var label: String { button.label }
  var body: some View { button }
}
