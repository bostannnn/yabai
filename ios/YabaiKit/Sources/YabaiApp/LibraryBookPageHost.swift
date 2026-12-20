import AppCore
import CoreModel
import FeatureLibrary
import FeatureLibraryShelves
import SwiftUI

struct PendingBookPage {
  let id: String
  let source: SourceType
  let downloads: Bool

  func matches(_ ui: AppUiState) -> Bool {
    ui.topLevel == .Library && ui.selectedSource == source && ui.activeReader == nil
      && !ui.isSeriesBrowseActive
  }
}

extension LibraryRoute {
  func requestBook(_ id: String, source: SourceType, downloads: Bool = false) {
    pendingBook = nil
    graph.owner.openLibrarySource(source)
    // The source switch may be waiting for shelves. Never resolve a new
    // request against the previous screen's copy of the combined catalog.
    update(graph.owner.uiState)
    pendingBook = PendingBookPage(id: id, source: source, downloads: downloads)
    if pendingBook?.matches(ui) == true { updateBooks() }
  }

  func updateBooks() {
    if let pendingBook {
      let page = pendingBook.downloads ? downloadBook : book
      if !pendingBook.matches(ui) || page.isPresented {
        self.pendingBook = nil
      } else {
        let matches = { (item: ReadableItem) in
          item.sourceType == pendingBook.source && textEquals(item.id, pendingBook.id)
        }
        if let item = ui.sourceItems.first(where: matches) ?? ui.items.first(where: matches) {
          page.open(item)
          self.pendingBook = nil
        }
      }
    }
    if book.isPresented { configure(book) }
    if downloadBook.isPresented { configure(downloadBook) }
  }

  func configure(_ page: LibraryBookPageState) {
    let owner = graph.owner
    var items = ui.libraryShelvesState.allItems()
    // Inside a series, sourceItems contains issues only. The series page owns the
    // freshly derived container, including when a related issue is on top of it.
    if let current = series?.series, page.stack.contains(where: { textEquals($0.id, current.id) }) {
      items.insert(current, at: 0)
    }
    page.update(
      sourceItems: ui.sourceItems, items: ui.items, shelfItems: items, actionContext: itemActions(bookPage: page))
    guard let item = page.item else { return }
    page.coverURL = owner.coverImageUrlFor
    page.onDownloads = owner.showDownloadsSheet
    page.onDeleteImported = owner.onDeleteImportedItem
    page.onOpen = { [weak self] item in
      self?.closeShelf()
      owner.hideDownloadsSheet()
      if let current = self?.series?.series, textEquals(current.id, item.id) { return }
      owner.onItemSelected(item)
    }
    page.canFilterByTag = { chip in
      chip.filterPanel.map(owner.uiState.selectedLibraryFilterPanels.contains) == true
    }
    page.onFilterByTag = { [weak self] chip in
      let ui = owner.uiState
      guard
        let filters = libraryBookPageTagFilter(
          chip: chip, filters: ui.selectedLibraryFilters, panels: ui.selectedLibraryFilterPanels)
      else { return }
      self?.closeShelf()
      owner.hideDownloadsSheet()
      self?.applyFilters(filters)
    }
    let container = libraryBookPageHostModel(
      itemId: item.id, sourceItems: ui.sourceItems,
      items: ui.items, shelfItems: items)?.seriesContainer
    let action = libraryBookPageSeriesAction(
      book: item, seriesContainer: container, filters: ui.selectedLibraryFilters,
      panels: ui.selectedLibraryFilterPanels, isSeriesBrowseActive: ui.isSeriesBrowseActive)
    page.onSeeAllInSeries = action.map { action in
      { [weak self] _ in
        owner.hideDownloadsSheet()
        switch action {
        case .open(let series):
          self?.closeShelf()
          owner.onItemSelected(series)
        case .filter(let filters): self?.applyFilters(filters)
        }
      }
    }
  }
}

struct LibraryBookPageHost: View {
  let route: LibraryRoute
  let page: LibraryBookPageState
  var body: some View {
    LibraryBookPage(state: page, nestedSheet: AnyView(AddToListPresenter(lists: route.lists, book: page)))
      .onChange(of: page.item.map { textKey($0.id) }, initial: true) {
        if page.isPresented { route.configure(page) }
      }
  }
}
