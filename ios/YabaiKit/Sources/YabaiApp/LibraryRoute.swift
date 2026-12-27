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

enum LibraryTransition { case forward, backward, fadeThrough }

func libraryScreenKey(_ ui: AppUiState) -> LibraryScreenKey {
  .init(
    source: ui.selectedSource, seriesKey: ui.selectedSeriesKeys[ui.selectedSource].map(textKey))
}

func libraryScreenTransition(_ from: LibraryScreenKey, _ to: LibraryScreenKey) -> LibraryTransition
{
  guard from.source == to.source, from.depth != to.depth else { return .fadeThrough }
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
  let files: FilesImportState
  let start: SourceStartRoute
  let tip = LibrarySelectionTip()
  let book = LibraryBookPageState()
  let downloadBook = LibraryBookPageState()
  let piles = LibraryPileRoute()
  private(set) var home: LibraryScreenState?
  private(set) var series: LibrarySeriesPageState?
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
    if libraryScreenTransition(key, nextKey) == .fadeThrough && key != nextKey {
      series = nil
      home = nil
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
      input.foldPage = piles.current
      if home == nil, piles.current != nil {
        input.initialScrollPosition = libraryFoldStart(saved: input.initialScrollPosition, before: before, startsUp: false)
      }
    }
    if next.isSeriesBrowseActive, let id = next.selectedSeriesKeys[next.selectedSource] {
      let visit = series ?? LibrarySeriesPageState(
        key: id, screen: makeScreen(input, paging: nil), scope: graph.ownerScope)
      series = visit
      visit.update(issues: next.sourceItems, input: input, unreadFirst: next.librarySeriesUnreadFirst) {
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
      if let home, home.input.source == next.selectedSource {
        home.update(input, paging: paging)
      } else {
        home = makeScreen(input, paging: paging)
      }
      home?.pileBadges = badges
    }
    if let screen = series?.screen ?? home {
      if screen.input.selectAnyItem { lists.adding.seed(screen, tip: tip) }
      else if screen.selectionMode { screen.restoreSelection(screen.selectedIds) }
    }
    updateBooks()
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

struct LibraryHost: View {
  let frame: PhoneFrame
  private var route: LibraryRoute { frame.library }
  let showAddSource: Bool
  let onSourceOrder: () -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var slots: LibraryScreenSlots {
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
      LibraryTopBar(route: route, screen: screen, showAddSource: showAddSource,
                    onSourceOrder: onSourceOrder).tools(pane: pane)
    }
    return slots
  }

  var body: some View {
    AppBackground {
      if let home = route.home {
        LibraryScreen(state: home, slots: slots)
          .id(ObjectIdentifier(home))
          .modifier(LibraryTopBar(route: route, screen: home, showAddSource: showAddSource, onSourceOrder: onSourceOrder))
          .modifier(SelectionBar(route: route, screen: home, clearSearch: route.clearSearch))
          .transition(reduceMotion ? .identity : .phoneFadeThrough)
      } else {
        Rectangle().opacity(.zero)
      }
    }
    .animation(reduceMotion ? nil : AppMotion.effects, value: route.ui.selectedSource)
    .navigationDestination(
      isPresented: Binding(
        get: { route.ui.isSeriesBrowseActive }, set: { if !$0 { route.leaveSeries() } })
    ) {
      Group {
        if let series = route.series {
          LibraryScreen(state: series.screen, slots: slots)
            .modifier(LibraryTopBar(route: route, screen: series.screen, showAddSource: showAddSource,
                                    onSourceOrder: onSourceOrder))
            .modifier(SelectionBar(route: route, screen: series.screen, clearSearch: route.clearSearch,
                                   back: { route.leaveSeries() }))
            .id(ObjectIdentifier(series))
        }
      }
      .modifier(ReaderDestination(frame: frame, tab: .library, inSeries: true))
    }
    .task(id: route.ui.selectedSource) {
      route.graph.owner.prepareCoverSource(route.ui.selectedSource)
    }
  }
}
