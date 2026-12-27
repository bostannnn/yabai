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
  let shelves: Bool
  var depth: Int { (seriesKey == nil ? 0 : 1) + (shelves ? 1 : 0) }
}

enum LibraryTransition { case forward, backward, fadeThrough }

func libraryScreenKey(_ ui: AppUiState, shelvesOpen: Bool) -> LibraryScreenKey {
  .init(
    source: ui.selectedSource, seriesKey: ui.selectedSeriesKeys[ui.selectedSource].map(textKey),
    shelves: shelvesOpen)
}

func libraryScreenTransition(_ from: LibraryScreenKey, _ to: LibraryScreenKey) -> LibraryTransition
{
  guard from.source == to.source, from.depth != to.depth else { return .fadeThrough }
  return to.depth > from.depth ? .forward : .backward
}

extension AppUiState {
  func libraryHeader() -> LibraryHeader? {
    guard trimmed(selectedLibrarySearchQuery).isEmpty, isSeriesBrowseActive,
      let title = selectedLibraryContextTitle
    else { return nil }
    return .init(
      title: title,
      summary: librarySeriesSummary(
        issues: visibleItems, progressByItemId: displayProgressByItemId, onDevice: locallyAvailableRemoteItemIds))
  }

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
  let shelves: LibraryShelvesTopSlotState
  private(set) var home: LibraryScreenState?
  private(set) var series: LibrarySeriesPageState?
  private(set) var pendingSeries: LibraryScreenState?
  private(set) var browser: LibraryShelfItemsBrowserState?
  private(set) var itemsRevision = 0
  private(set) var sourceUnreachable = false
  private(set) var ui: AppUiState
  private(set) var key: LibraryScreenKey
  var viewMode = LibraryViewMode.Grid
  var pendingBook: PendingBookPage?
  private var badges = LibraryWindowBadges()
  var savedBrowser: LibraryShelfItemsSavedState?

  init(graph: YabaiAppGraph, files: FilesImportState, start: SourceStartRoute) {
    self.graph = graph
    self.files = files
    self.start = start
    ui = graph.owner.uiState
    key = libraryScreenKey(graph.owner.uiState, shelvesOpen: false)
    let zone = LibraryShelvesZoneState(state: graph.owner.uiState.libraryShelvesState)
    shelves = .init(shouldReserveSlot: false, zone: zone)
    zone.onItemSelected = graph.owner.onItemSelected
    zone.onDeleteImportedItem = graph.owner.onDeleteImportedItem
    zone.onBrowseShelf = { [weak self] in self?.showShelf($0) }
    zone.canSelectItem = { [weak self] in self?.home?.canSelect($0) == true }
    zone.onSelectItem = { [weak self] in self?.home?.startSelection(item: $0) }
    update(ui)
  }

  func update(_ next: AppUiState) {
    lists.adding.reconcile(lists, ui: next, screen: series?.screen ?? pendingSeries ?? home)
    if ui.items != next.items { itemsRevision &+= 1 }
    if !textEquals(ui.libraryBrowseContextKey, next.libraryBrowseContextKey) {
      if home?.selectionMode == true { home?.closeSelection() }
      if series?.screen.selectionMode == true { series?.screen.closeSelection() }
      closeShelf()
      savedBrowser = nil
    }
    if next.topLevel != .Library { closeShelf() }
    if ui.libraryShelvesState.allItems() != next.libraryShelvesState.allItems() { badges = .init() }
    if ui.selectedSource != next.selectedSource { lists.readingOrder = nil }
    let before = home?.input.foldPage == nil ? nil : home?.scrollPosition
    if ui.activeReader != nil && next.activeReader == nil { piles.bookIsClosed(in: ui.selectedSource) }
    let nextKey = libraryScreenKey(next, shelvesOpen: browser != nil)
    if libraryScreenTransition(key, nextKey) == .fadeThrough && key != nextKey {
      series = nil
      pendingSeries = nil
      home = nil
    }
    key = nextKey
    // A probe is pending, so keep the previous answer only for this source.
    if ui.selectedSource != next.selectedSource || next.selectedSourceConnectivity != .Checking {
      sourceUnreachable = next.selectedSource != .LOCAL && next.selectedSourceConnectivity == .Offline
    }
    ui = next
    let context = itemActions()
    updateShelves(context)
    var input = screenInput(context)
    if !next.isSeriesBrowseActive {
      input.foldPage = piles.current
      input.hasTopContent = piles.current != nil || (input.hasTopContent && !input.items.isEmpty)
      if home == nil, piles.current != nil {
        input.initialScrollPosition = libraryFoldStart(saved: input.initialScrollPosition, before: before, startsUp: false)
      }
    }
    if next.isSeriesBrowseActive, let id = next.selectedSeriesKeys[next.selectedSource] {
      let issues = next.items.filter {
        $0.sourceType == next.selectedSource && $0.belongsToSeries(id)
      }
      let container =
        next.sourceItems.first { $0.isSeriesContainer() && $0.remoteId.map(textKey) == textKey(id) }
        ?? (try? buildSeriesContainer(
          sourceType: next.selectedSource, seriesKey: id, issues: issues))
      if let container {
        pendingSeries = nil
        let issue = librarySeriesNextIssue(
          issues: next.visibleItems, progressByItemId: next.displayProgressByItemId)
        let estimate = issue.flatMap { readingTime($0.item) }
        if let series {
          series.update(series: container, issues: issues, input: input, timeLeftMillis: estimate)
        } else {
          series = .init(
            series: container, issues: issues, screen: makeScreen(input, paging: nil),
            timeLeftMillis: estimate)
        }
      } else {
        // A restored series key can arrive before its issues. Keep native Back
        // and the loading or empty grid available while the catalog catches up.
        series = nil
        if let pendingSeries {
          pendingSeries.update(input)
        } else {
          pendingSeries = makeScreen(input, paging: nil)
        }
      }
    } else {
      series = nil
      pendingSeries = nil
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
    }
    if let screen = series?.screen ?? pendingSeries ?? home {
      if screen.input.selectAnyItem { lists.adding.seed(screen, tip: tip) }
      else if screen.selectionMode { screen.restoreSelection(screen.selectedIds) }
    }
    updateBooks()
  }

  private func readingTime(_ item: ReadableItem) -> Int64? {
    guard let progress = ui.displayProgressByItemId[item.id] else { return nil }
    return try? ui.journalSnapshot.readingTimeLeftMillis(item.id, fraction: progress.fraction)
  }

  func resolveShelfBadges(_ items: [ReadableItem]) async throws {
    let resolved =
      items.isEmpty
      ? LibraryWindowBadges() : try await graph.owner.resolvePagedWindowBadges(rootItems: items)
    try Task.checkCancellation()
    guard items == ui.libraryShelvesState.allItems() else { return }
    badges = resolved
    updateShelves(itemActions())
  }

  func updateShelves(_ context: LibraryItemActionContext) {
    piles.update(ui, actions: context, read: graph.owner.onItemSelected)
    let actions = context.withWindowBadges(badges)
    shelves.update(shouldReserveSlot: ui.shouldReserveLibraryShelvesSlot)
    shelves.zone.update(
      browseContextKey: ui.libraryBrowseContextKey, state: ui.libraryShelvesState,
      actionContext: actions)
    do {
      try browser?.update(
        shelves: ui.libraryShelvesState, actionContext: actions,
        browseContextKey: ui.libraryBrowseContextKey + ":shelves",
        gridCellSizeDp: ui.libraryGridCellSizeDp)
    } catch { graph.toasts.show(.init(text: error.localizedDescription, icon: .error)) }
  }

  func showShelf(_ kind: LibraryShelfBrowserKind) {
    let owner = graph.owner
    do {
      var saved = savedBrowser
      saved?.kind = kind.rawValue
      let browser = try LibraryShelfItemsBrowserState(
        shelves: ui.libraryShelvesState, kind: kind,
        browseContextKey: ui.libraryBrowseContextKey + ":shelves",
        gridCellSizeDp: ui.libraryGridCellSizeDp, actionContext: shelves.zone.actionContext,
        saved: saved,
        onBack: { [weak self] in self?.closeShelf() },
        onItemSelected: { [weak self] item in
          self?.closeShelf()
          owner.onItemSelected(item)
        })
      browser.coverURL = owner.coverImageUrlFor
      browser.prefetchKey = owner.coverPrefetchKeyFor
      browser.onCoverVisible = owner.ensureCoverCached
      browser.onCoverViewportScrollingChanged = owner.onLibraryViewportScrollingChanged
      browser.onGridCellSizeDpChanged = owner.onLibraryGridCellSizeChanged
      browser.onDeleteImported = owner.onDeleteImportedItem
      browser.opened()
      self.browser = browser
      key = libraryScreenKey(ui, shelvesOpen: true)
    } catch { graph.toasts.show(.init(text: error.localizedDescription, icon: .error)) }
  }

  func closeShelf() {
    guard let browser else { return }
    browser.closed()
    savedBrowser = browser.saved
    self.browser = nil
    key = libraryScreenKey(ui, shelvesOpen: false)
  }

  func seriesPage(_ series: LibrarySeriesPageState, openSearch: @escaping () -> Void = {}) -> LibrarySeriesPage {
    LibrarySeriesPage(
      state: series, connectivity: connectionBadge.map { AnyView($0) },
      downloads: downloadsButton, clearSearch: clearSearch,
      openSearch: { [weak self, weak series, seriesKey = key.seriesKey] in
        guard let self, let series, self.series === series else { return }
        let current = graph.owner.routeState
        guard current.topLevel == .Library, current.activeReader == nil,
              current.selectedSource == series.series.sourceType, current.isSeriesBrowseActive,
              current.selectedSeriesKeys[current.selectedSource].map(textKey) == seriesKey else { return }
        openSearch()
      })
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
  @Environment(\.loopRailVisible) private var railed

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
      AnyView(LibraryTopBar(route: route, screen: screen, showAddSource: showAddSource,
                            onSourceOrder: onSourceOrder).tools(pane: pane))
    }
    return slots
  }

  var body: some View {
    AppBackground {
      if let home = route.home {
        LibraryScreen(state: home, slots: slots)
          .id(ObjectIdentifier(home))
          #if os(iOS)
          .background {
            if home.input.foldPage != nil && frame.tab == .library && !route.ui.isSeriesBrowseActive
              && !route.ui.isReading && frame.libraryMarqueesEnabled && !railed {
              LibraryStatusBar()
            }
          }
          #endif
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
          route.seriesPage(series) { frame.select(.search) }
            .modifier(SelectionBar(route: route, screen: series.screen, clearSearch: route.clearSearch))
            .id(route.key.seriesKey)
            .transition(reduceMotion ? .identity : .phoneFadeThrough)
        } else if let pending = route.pendingSeries {
          LibraryScreen(state: pending)
            .appTopBar(actions: {
              if pending.selectionMode { LibrarySelectionTopBar(state: pending) }
              else { route.connectionBadge }
            })
            .modifier(SelectionBar(route: route, screen: pending))
        }
      }
      .modifier(ReaderDestination(frame: frame, tab: .library, inSeries: true))
    }
    .task(id: route.ui.selectedSource) {
      route.graph.owner.prepareCoverSource(route.ui.selectedSource)
    }
  }
}
