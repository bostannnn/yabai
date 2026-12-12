import AppCore
import CoreModel
import FeatureLibrary
import FeatureLibraryShelves
import SwiftUI

extension LibraryRoute {
  func requestBook(_ id: String, source: SourceType, downloads: Bool = false) {
    pendingBook = (id, downloads)
    graph.owner.openLibrarySource(source)
    update(graph.owner.uiState)
  }

  func updateBooks() {
    if let pendingBook,
      let item = ui.sourceItems.first(where: { textEquals($0.id, pendingBook.id) })
        ?? ui.items.first(where: { textEquals($0.id, pendingBook.id) })
    {
      (pendingBook.downloads ? downloadBook : book).open(item)
      self.pendingBook = nil
    }
    if book.isPresented { configure(book) }
    if downloadBook.isPresented { configure(downloadBook) }
  }

  func configure(_ page: LibraryBookPageState) {
    let owner = graph.owner
    let items = ui.libraryShelvesState.allItems()
    page.update(
      sourceItems: ui.sourceItems, items: ui.items, shelfItems: items, actionContext: itemActions(bookPage: page))
    guard let item = page.item else { return }
    page.coverURL = owner.coverImageUrlFor
    page.onDeleteImported = owner.onDeleteImportedItem
    page.onOpen = { [weak self] item in
      self?.closeShelf()
      owner.hideDownloadsSheet()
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
