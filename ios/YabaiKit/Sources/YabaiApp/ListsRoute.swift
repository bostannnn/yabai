import AppCore
import CoreModel
import FeatureLibrary
import FeatureLists
import FeatureSettings
import SwiftUI
import YabaiUI

/// The route and its screen owners live as long as the frame. Only the visible
/// Lists destination runs page effects. Store observations belong to the graph.
@MainActor @Observable final class ListHosts {
  let graph: YabaiAppGraph
  let route: ListsRoute
  let flight = ListFlight()
  let downloads: AppListDownloads
  let picker = FilesImportState()
  let adding = ListAddingSession()
  var state: ListsRouteState { route.state }
  var searching = false
  var pickedURL: URL?
  var readingOrder: LibraryReadingOrderCard?
  var add: AddPresentation?
  var save: SavePresentation?
  var filters: LibraryFilterSheetState?
  var finished: ListFinishedOverFinished?
  var reader = AppReaderListContextSaver()
  private(set) var screen: ListsScreenState?
  private(set) var page: UserListPageState?
  private(set) var manual: UserListEditorState?
  private(set) var smart: SmartListEditorState?
  private(set) var showing: WhatListsShowsState?
  private(set) var presentation: ListsPresentation?
  private(set) var downloadLine: String?
  var editing: Bool { state.isEditing && (manual != nil || smart != nil) }
  var pagePushed: Bool { state.openListId != nil }
  var editorTitle: String? {
    if case .editor(let title, _, _) = route.bar.mode { return title }
    return nil
  }

  init(library: LibraryRoute) {
    let graph = library.graph
    self.graph = graph
    let owner = graph.owner
    downloads = AppListDownloads(model: graph.lists, scope: graph.applicationScope)
    route = ListsRoute(
      model: graph.lists, app: owner, scope: graph.applicationScope, toast: graph.toasts.show,
      onListItemSelected: owner.onListItemSelected,
      onOpenSeries: owner.openListSeries,
      onOpenBookPage: { [weak library] item in
        library?.requestBook(item.id, source: item.sourceType)
      })
  }

  func showError(_ error: Error) {
    guard !isCancellation(error) else { return }
    graph.toasts.show(.init(text: error.localizedDescription, icon: .error))
  }

  func query(_ value: String) {
    do {
      if let screen { try screen.setQuery(value) } else { state.searchQuery = value }
    } catch { showError(error) }
  }

  func leaveSearch() {
    guard searching else { return }
    searching = false
    query("")
  }

  func open(_ id: String) {
    leaveSearch()
    graph.owner.hideDownloadsSheet()
    // Returning to the edited list must not reinitialize its draft.
    if !state.isEditing || state.openListId.map(textKey) != textKey(id) {
      state.openList(id)
    }
    graph.owner.onTopLevelSelected(.Lists)
  }

  private var actions: ListsScreenActions {
    var actions = route.actions
    let original = actions
    actions.onOpenList = { [weak self] list in
      self?.leaveSearch()
      guard self?.state.isEditing == false else { return }
      original.onOpenList(list)
    }
    actions.onOpenBook = { [weak self] book in
      self?.leaveSearch()
      original.onOpenBook(book)
    }
    actions.onContinue = { [weak self] order in
      self?.leaveSearch()
      original.onContinue(order)
    }
    actions.onEdit = { [weak self] list in
      self?.leaveSearch()
      guard self?.state.isEditing == false else { return }
      original.onEdit(list)
    }
    actions.onSelectionChange = { [weak self] selection in
      if selection != nil { self?.leaveSearch() }
      original.onSelectionChange(selection)
    }
    actions.onShowWhatListsShows = { [weak self] in
      self?.leaveSearch()
      original.onShowWhatListsShows()
    }
    return actions
  }

  @ObservationIgnored private var visit = ListsVisit()

  func update() {
    let ui = graph.owner.uiState
    guard ui.topLevel == .Lists, !ui.isReading else {
      if ui.topLevel != .Lists && !ui.isReading { visit = ListsVisit() }
      route.disappear()
      return
    }
    do {
      let next = try route.update(requestImport: picker.present)
      presentation = next
      let drawer = visit.catalog(next.catalog, open: state.openListSnapshot, stored: next.data.stored,
        stalled: next.data.stalled, finished: next.data.finished.list)
      // The drawer remains mounted even when the route presents a page.
      let order = state.openListId != nil && state.filter == .All && trimmed(state.searchQuery).isEmpty
        ? readingOrderUnderWay(graph.lists.lists, next.data.itemsById, ui.progressByItemId) : next.underWay
      if let screen {
        try screen.update(
          catalog: drawer, underWay: order,
          lookup: next.data.lookup, choices: graph.lists.choices)
      } else {
        screen = try ListsScreenState(
          catalog: drawer, underWay: order,
          lookup: next.data.lookup, choices: graph.lists.choices, route: state,
          actions: actions)
      }
      if state.isWhatListsShowsOpen {
        if let showing {
          showing.update(catalog: next.catalog)
        } else {
          showing = .init(catalog: next.catalog)
        }
      } else {
        showing = nil
      }
      try updatePage(next, ui: ui)
      try updateEditor(next, ui: ui)
    } catch { showError(error) }
  }

  @ObservationIgnored private var pageBooksKey: ListsPresentation.PageBooksKey?
  @ObservationIgnored private var filterKey: FilterKey?
  private struct FilterKey: Equatable {
    let revision: Int
    let sortings: ModelOrderedMap<SourceType, LibraryTagSorting>?
    let titles: ModelStringMap<String>
  }

  @ObservationIgnored var onPageComputation: (PageComputation) -> Void = { _ in }
  enum PageComputation { case books, facets }

  private func updatePage(_ next: ListsPresentation, ui: AppUiState) throws {
    guard let list = state.openListSnapshot else {
      page = nil
      pageBooksKey = nil
      filters = nil
      filterKey = nil
      downloadLine = nil
      return
    }
    let key = next.pageBooksKey(list)
    if let page = flight.shownPage(for: list.id) ?? page, textEquals(page.list.id, list.id) {
      let books: [UserListBook]
      if key == pageBooksKey {
        books = page.books
      } else {
        onPageComputation(.books)
        books = list.books(next.data.itemsById, ui.progressByItemId)
      }
      try page.update(
        list: list, books: books,
        onDeviceItemIds: ui.locallyAvailableRemoteItemIds, ratingByItemId: next.ratings)
      if self.page !== page { self.page = page }
      route.bar.synchronize(page)
      updateFilters(page)
    } else {
      filters = nil
      filterKey = nil
      onPageComputation(.books)
      page = try next.page(list, route: route) { [weak self] page in self?.openFilters(page) }
    }
    pageBooksKey = key
    downloadLine = try next.downloadLine(list)
  }

  private func updateEditor(_ next: ListsPresentation, ui: AppUiState) throws {
    switch next.content {
    case .smart(let draft):
      manual = nil
      if let smart, smart.draft.listId.map(textKey) == draft.listId.map(textKey),
        smart.servers == next.magicServers
      {
        try smart.update(
          draft: draft, items: ui.items, progressByItemId: ui.progressByItemId,
          onDevice: ui.locallyAvailableRemoteItemIds, shelfNames: next.shelfNames)
      } else {
        smart = try next.smartEditor(draft) { [tags = graph.tags] in
          tags.sortings?.tagKindOf($0) ?? .THEME
        }
      }
    case .manual(let draft, let list):
      smart = nil
      if let manual, textEquals(manual.draft.listId, draft.listId) {
        manual.update(
          draft: draft, entriesById: ModelStringMap(list.entries.map { ($0.itemId, $0) }),
          itemsById: next.data.itemsById)
      } else {
        manual = next.manualEditor(draft, list: list)
      }
    case .page, .lists:
      manual = nil
      smart = nil
    }
  }

  private func openFilters(_ page: UserListPageState) {
    filterKey = nil
    filters = .init(
      panels: page.filterPanels, shownCount: page.shown.count,
      onFilterStateChanged: { [weak self] in self?.narrow($0) },
      onClearFilters: { [weak self] in self?.narrow(.init()) },
      onDismiss: { [weak self] in self?.filters = nil })
    updateFilters(page)
  }

  private func narrow(_ picks: LibraryFilterState) {
    guard let page else { return }
    do {
      try page.setNarrowing(picks)
      updateFilters(page)
    } catch { showError(error) }
  }

  private func updateFilters(_ page: UserListPageState) {
    guard let filters, let presentation else { return }
    let key = FilterKey(revision: page.revision, sortings: graph.tags.sortings, titles: presentation.libraryTitlesById)
    guard key != filterKey else { return }
    onPageComputation(.facets)
    let facets = page.filterFacets { key.sortings?.tagKindOf($0) ?? .THEME }
    filterKey = key
    filters.update(
      panels: page.filterPanels, filters: page.narrowing, facets: facets,
      libraryTitlesById: presentation.libraryTitlesById, shownCount: page.shown.count,
      totalCount: page.books.count)
  }

  func importOrder(_ url: URL) async throws {
    try await graph.lists.importCbl(
      url, library: { graph.owner.uiState.items },
      onCreated: { [state] in state.openList($0) }, toast: graph.toasts.show)
  }

  func cover(_ item: ReadableItem) -> AnyView {
    AnyView(
      VisibleResolvedLibraryCover(
        item: item, coverImageUrlProvider: graph.owner.coverImageUrlFor,
        onCoverVisible: graph.owner.ensureCoverCached))
  }

  /// One for the frame's life: folders compare it by identity.
  @ObservationIgnored private(set) lazy var folderArt: ListFolderArt = {
    let provider: LibraryCoverURLProvider = graph.owner.coverImageUrlFor
    let visible: LibraryCoverVisibleAction = graph.owner.ensureCoverCached
    return ListFolderArt(cover: { item in
      AnyView(VisibleResolvedLibraryCover(item: item, coverImageUrlProvider: provider,
        onCoverVisible: visible, imageVariant: ListFolderArt.variant))
    }, onCoverVisible: visible, tones: provider)
  }()

  func journalCover(_ item: ReadableItem) -> AnyView {
    AnyView(
      VisibleResolvedLibraryCover(
        item: item, coverImageUrlProvider: graph.owner.coverImageUrlFor,
        onCoverVisible: graph.owner.ensureCoverCached, imageVariant: .ShelfRow
      )
      .frame(maxWidth: .infinity))
  }
}
