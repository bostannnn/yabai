import AppCore
import CoreModel
import FeatureLibrary
import FeatureLibraryShelves
import FeatureSettings
import SwiftUI
import YabaiUI

struct LibraryScreenKey: Hashable, Sendable {
  let source: SourceType
  let seriesKey: [UInt16]?
  var depth: Int { seriesKey == nil ? 0 : 1 }
}

enum LibraryTransition { case forward, backward, fadeThrough, within }

func libraryScreenKey(_ ui: AppUiState) -> LibraryScreenKey {
  .init(
    source: ui.selectedSource, seriesKey: ui.selectedSeriesKeys[ui.selectedSource].map(textKey))
}

func libraryScreenTransition(_ from: LibraryScreenKey, _ to: LibraryScreenKey, motion: Bool = true)
  -> LibraryTransition
{
  if from.source != to.source { return motion ? .within : .fadeThrough }
  guard from.depth != to.depth else { return .fadeThrough }
  return to.depth > from.depth ? .forward : .backward
}

extension AppUiState {
  func libraryCatalogKind() -> LibraryCatalogKind? {
    isSeriesBrowseActive ? nil : FeatureLibrary.libraryCatalogKind(items: sourceItems)
  }
}

@MainActor @Observable final class LibraryRoute {
  let graph: YabaiAppGraph
  @ObservationIgnored lazy var lists = ListHosts(library: self)
  @ObservationIgnored var openSearch: ((CGRect) -> Void)?
  let files: FilesImportState
  let start: SourceStartRoute
  let tip = LibrarySelectionTip()
  let book = LibraryBookPageState()
  let downloadBook = LibraryBookPageState()
  let piles = LibraryPileRoute()
  var pileReturn = LibraryPileReturn()
  let stage = LibraryStage()
  var home: LibraryScreenState? { stage.shown?.screen }
  private(set) var series: LibrarySeriesPageState? {
    willSet { if newValue !== series { series?.downloads.dismiss() } }
  }
  let shelves = LibraryShelfVisibility()
  private(set) var itemsRevision = 0
  private(set) var sourceUnreachable = false
  private(set) var ui: AppUiState
  private(set) var key: LibraryScreenKey
  var viewMode = LibraryViewMode.Grid
  var pendingBook: PendingBookPage?
  private var badges = LibraryWindowBadges()

  init(graph: YabaiAppGraph, files: FilesImportState, start: SourceStartRoute) {
    self.graph = graph
    self.files = files
    self.start = start
    ui = graph.owner.uiState
    key = libraryScreenKey(graph.owner.uiState)
    update(ui)
  }

  func update(_ next: AppUiState) {
    lists.adding.reconcile(lists, ui: next, screen: series?.screen ?? home)
    if ui.items != next.items { itemsRevision &+= 1 }
    if !textEquals(ui.libraryBrowseContextKey, next.libraryBrowseContextKey) {
      if home?.selectionMode == true { home?.closeSelection() }
      if series?.screen.selectionMode == true { series?.screen.closeSelection() }
    }
    if ui.libraryShelvesState.allItems() != next.libraryShelvesState.allItems() { badges = .init() }
    if ui.selectedSource != next.selectedSource { lists.readingOrder = nil }
    let before = home?.input.foldPage == nil ? nil : home?.scrollPosition
    if ui.activeReader != nil && next.activeReader == nil {
      if let series { series.page.bookIsClosed() }
      else { piles.bookIsClosed(in: ui.selectedSource) }
    }
    let nextKey = libraryScreenKey(next)
    let changedSource = nextKey.source != key.source
    let previousServers = ui.navigationConnectedServers
    let currentServers = next.navigationConnectedServers
    let removed = stage.pages.contains { page in
      let source = page.source
      return (ui.sourceOrder.contains(source) && !next.sourceOrder.contains(source))
        || (previousServers.contains(source) && !currentServers.contains(source))
    }
    let canPush = !removed && series == nil && !next.isSeriesBrowseActive
      && ui.topLevel == .Library && next.topLevel == .Library
      && ui.activeReader == nil && next.activeReader == nil && !book.isPresented
    if next.isSeriesBrowseActive { stage.finish() }
    if changedSource && next.isSeriesBrowseActive { stage.clear() }
    if key != nextKey && (changedSource || libraryScreenTransition(key, nextKey) == .fadeThrough) {
      series = nil
    }
    key = nextKey
    // A probe is pending, so keep the previous answer only for this source.
    if ui.selectedSource != next.selectedSource || next.selectedSourceConnectivity != .Checking {
      sourceUnreachable = next.selectedSource != .LOCAL && next.selectedSourceConnectivity == .Offline
    }
    ui = next
    let context = itemActions()
    piles.update(ui, actions: context, read: graph.owner.onItemSelected)
    var input = screenInput(context)
    if !next.isSeriesBrowseActive {
      // An unknown or empty catalog has only paper. A populated catalog with
      // nothing in progress still has its short, quiet header.
      input.foldPage = next.sourceItems.isEmpty && piles.current?.books.isEmpty != false ? nil : piles.current
      if stage.page(for: next.selectedSource) == nil, input.foldPage != nil {
        input.initialScrollPosition = libraryFoldStart(saved: input.initialScrollPosition, before: before, startsUp: false)
      }
    }
    if next.isSeriesBrowseActive, let id = next.selectedSeriesKeys[next.selectedSource] {
      let visit = series ?? LibrarySeriesPageState(
        key: id, screen: makeScreen(input, paging: nil), scope: graph.ownerScope)
      series = visit
      visit.update(issues: next.sourceItems, input: input, unreadFirst: next.librarySeriesUnreadFirst,
                   queued: next.seriesFilesKnown ? next.downloadingRemoteItemIds : nil) {
        [journal = next.journalSnapshot] item, progress in
        try? journal.readingTimeLeftMillis(item.id, fraction: progress.fraction)
      }
    } else {
      series = nil
      let paging =
        LibraryPagingFeature.isPageable(next)
        ? graph.owner.libraryGridPagingData(
          source: next.selectedSource, sortMode: next.selectedLibrarySortMode,
          filters: next.selectedLibraryFilters) : nil
      let screen: LibraryScreenState
      if let existing = stage.page(for: next.selectedSource) {
        screen = existing.screen
        screen.update(input, paging: paging)
      } else {
        screen = makeScreen(input, paging: paging)
        if input.foldPage == nil && input.isLoadingSource { screen.waitingForFold = before }
      }
      screen.pileBadges = badges
      stage.show(screen, order: next.sourceOrder, animated: canPush)
    }
    if let screen = series?.screen ?? home {
      if screen.input.selectAnyItem { lists.adding.seed(screen, tip: tip) }
      else if screen.selectionMode { screen.restoreSelection(screen.selectedIds) }
    }
    updateBooks()
    if book.isPresented { stage.finish() }
  }

  func resolveShelfBadges(_ items: [ReadableItem]) async throws {
    let resolved =
      items.isEmpty
      ? LibraryWindowBadges() : try await graph.owner.resolvePagedWindowBadges(rootItems: items)
    try Task.checkCancellation()
    guard items == ui.libraryShelvesState.allItems() else { return }
    badges = resolved
    home?.pileBadges = badges
  }

  @discardableResult func leaveSeries() -> Task<Void, Error>? {
    guard ui.isSeriesBrowseActive else { return nil }
    let source = ui.selectedSource
    let seriesKey = key.seriesKey
    return graph.applicationScope.launch { @MainActor [owner = graph.owner] in
      try Task.checkCancellation()
      let current = owner.routeState
      guard current.topLevel == .Library, current.activeReader == nil,
        current.selectedSource == source, current.isSeriesBrowseActive,
        current.selectedSeriesKeys[source].map(textKey) == seriesKey
      else { return }
      try await owner.onBackPressed()
    }
  }
}

extension PhoneFrame {
  fileprivate var librarySlots: LibraryScreenSlots {
    let route = library
    var slots = LibraryScreenSlots()
    slots.filterSheet = { screen in
      AnyView(LibraryFilterSheetHost(screen: screen,
        dialog: AnyView(SaveFiltersDialog(lists: route.lists, inFilters: true))))
    }
    slots.dockedPanel = { screen in
      AnyView(LibraryFilterSheetHost(screen: screen,
        dialog: AnyView(SaveFiltersDialog(lists: route.lists, inFilters: true)), docked: true))
    }
    slots.foldTools = { screen, pane in
      LibraryTopBar(route: route, screen: screen, showAddSource: self.showAddSource,
                    onSourceOrder: self.openSourceOrder).tools(pane: pane)
    }
    return slots
  }
}

struct LibraryHost: View {
  let frame: PhoneFrame
  private var route: LibraryRoute { frame.library }

  var body: some View {
    AppBackground {
      if let home = route.home {
        LibraryStageView(stage: route.stage, slots: frame.librarySlots) { screen, pane in
          LibraryTopBar(route: route, screen: screen, showAddSource: frame.showAddSource,
                        onSourceOrder: frame.openSourceOrder).homeBar(pane: pane)
        }
        .modifier(SelectionBar(route: route, screen: home, searching: frame.search != nil, clearSearch: route.clearSearch))
      } else {
        Rectangle().opacity(.zero)
      }
    }
    .modifier(LibrarySearchLayer(frame: frame, series: false))
    .onChange(of: frame.tab) { _, tab in if tab != .library { route.stage.finish() } }
    .onChange(of: route.book.isPresented) { _, open in if open { route.stage.finish() } }
    .task(latest: route.ui.selectedSource) {
      route.graph.owner.prepareCoverSource(route.ui.selectedSource)
    }
  }
}

struct LibrarySeriesHost: View {
  let frame: PhoneFrame
  @State private var held = HeldPage<LibrarySeriesPageState>()

  var body: some View {
    let route = frame.library
    if let series = held.latest(route.series) {
      LibraryScreen(state: series.screen, slots: frame.librarySlots)
        .modifier(LibraryTopBar(route: route, screen: series.screen, showAddSource: frame.showAddSource,
                                onSourceOrder: frame.openSourceOrder))
        .modifier(SelectionBar(route: route, screen: series.screen, searching: frame.search != nil,
                               clearSearch: route.clearSearch, back: { route.leaveSeries() }))
        .modifier(LibrarySearchLayer(frame: frame, series: true))
        .id(ObjectIdentifier(series))
    }
  }
}
