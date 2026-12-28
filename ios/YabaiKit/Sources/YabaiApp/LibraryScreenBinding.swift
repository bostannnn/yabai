import AppCore
import CoreModel
import Dispatch
import FeatureLibrary
import FeatureLists
import FeatureReaderPreferences
import FeatureSettings
import YabaiUI

extension LibraryRoute {
  func itemActions(bookPage: LibraryBookPageState? = nil) -> LibraryItemActionContext {
    let owner = graph.owner
    let availability = ui.remoteDownloadActionAvailability
    let direction = ui.comicReadingDirectionPreferences
    let mode = ui.comicReaderModePreferences
    return book.openingContext(
      .init(
        progressByItemId: ui.displayProgressByItemId,
        locallyAvailableItemIds: ui.locallyAvailableRemoteItemIds,
        downloadableItemIds: availability.downloadableItemIds,
        deletableDownloadedItemIds: availability.deletableDownloadedItemIds,
        downloadingItemIds: availability.activeDownloadingItemIds,
        sourceUnreachable: sourceUnreachable,
        seriesReadingDirectionFor: { [controller = graph.services.direction] in
          controller.effectiveSeriesDirection(item: $0, currentPreferences: direction)
        },
        onSeriesDirectionSelected: { item, value in
          DispatchQueue.main.async { owner.onSeriesDirectionSelected(item, direction: value) }
        },
        seriesReaderModeFor: { [controller = graph.services.mode] in
          controller.effectiveSeriesMode(item: $0, currentPreferences: mode)
        },
        onSeriesReaderModeSelected: { item, value in
          DispatchQueue.main.async { owner.onSeriesReaderModeSelected(item, mode: value) }
        },
        onDownloadItem: { item in DispatchQueue.main.async { owner.onDownloadRemoteItem(item) } },
        onDeleteDownloadedItem: { item in
          DispatchQueue.main.async { owner.onDeleteRemoteLocalFile(item) }
        },
        onSetReadStatus: { item, value in
          DispatchQueue.main.async { owner.onSetReadStatus(item, markAsRead: value) }
        },
        onAddToList: { [weak lists, weak bookPage] item in
          DispatchQueue.main.async { lists?.presentAdd([item], from: bookPage) }
        },
        listsContaining: graph.lists.memberships,
        onOpenList: { [weak lists] id in DispatchQueue.main.async { lists?.open(id) } },
        readingOrderCard: lists.readingOrder))
  }

  func screenInput(_ actions: LibraryItemActionContext) -> LibraryScreenInput {
    let owner = graph.owner
    let source = ui.selectedSource
    let context = ui.libraryBrowseContextKey
    var input = LibraryScreenInput(
      source: source, browseContextKey: context, items: ui.visibleItems)
    input.gridIdentityKey = source.rawValue + ":" + (ui.selectedSeriesKeys[source] ?? "")
    input.actionContext = actions
    input.seriesProgressIdentity = ui.seriesProgressIdentity
    input.ratings = ui.displayRatingByItemId
    input.pageCounts = ui.displayPageCountByItemId
    input.readingStatusByItemId = ui.displayReadingStatusByItemId
    input.fadeReadItems = ui.libraryFadeReadItems
    input.isLoadingSource =
      !ui.isSelectedSourceHydrated || ui.isSelectedLibraryLocalAvailabilityPending
    input.sourceUnreachable = actions.sourceUnreachable
    // Checking can retain the previous connection badge, but fetching requires a positive answer.
    input.onlineCoverSources = Set(ui.sourceConnectivityBySource.compactMap { source, status in
      status == .Online && source != .LOCAL ? source : nil
    })
    input.sourceNotConnected = source != .LOCAL && !ui.connection(source).hasStoredSession
    input.filters = ui.selectedLibraryFilters
    input.filterPanels = ui.selectedLibraryFilterPanels
    input.filterFacets = ui.selectedLibraryFilterFacets
    input.libraryTitlesById = ui.selectedSourceLibraryTitlesById
    input.catalogKind = ui.libraryCatalogKind()
    input.filterPool = input.catalogKind == nil ? [] : ui.sourceItems
    input.catalogCountKnown = ui.isSelectedSourceHydrated
    input.totalItemCount = ui.sourceItems.count
    input.searchPool = ui.sourceItems
    input.searchQuery = ui.selectedLibrarySearchQuery
    input.sortMode = ui.selectedLibrarySortMode
    input.sortReversed = ui.selectedLibrarySortReversed
    input.gridCellSizeDp = ui.libraryGridCellSizeDp
    input.showSortControl = !ui.isSeriesBrowseActive
    input.preferIssueLabels = ui.isSeriesBrowseActive
    input.scrollContextKey = ui.libraryScrollContextKey
    input.initialScrollPosition = owner.libraryScrollPositionFor(ui.libraryScrollContextKey)
    input.scrollToTopRequest = ui.libraryScrollToTopRequest
    input.resolveWindowBadgesForVisibleItems = ui.isSeriesBrowseActive
    input.windowBadgesNeeded = !ui.libraryHasAllBadges
    input.viewSelectableItems = ui.isSeriesBrowseActive ? [] : ui.visibleItems.filter {
      actions.downloadableItemIds.contains($0.id) && !actions.downloadingItemIds.contains($0.id)
    }
    if let server = ui.remoteConnection(source) {
      input.catalogRefreshFailed = server.catalogRefreshFailed && server.isError
    }
    let refresh = ui.libraryRefreshTopBarState()
    if refresh.isVisible {
      input.refreshAction = .init(enabled: refresh.isEnabled, refreshing: refresh.isRefreshing) {
        [weak self] in
        DispatchQueue.main.async { [weak self] in
          let current = owner.uiState
          guard current.selectedSource == source, textEquals(current.libraryBrowseContextKey, context)
          else { return }
          // An unchanged server sync need not invalidate the failed database page.
          if !current.isSeriesBrowseActive, let home = self?.home, home.input.source == source,
            textEquals(home.input.browseContextKey, context)
          {
            home.pagingRetry?()
          }
          owner.refreshSelectedRemoteLibrary()
        }
      }
    }
    listInput(&input)
    return input
  }

  func makeScreen(
    _ input: LibraryScreenInput, paging: LibraryGridPagingWindow?
  ) -> LibraryScreenState {
    let owner = graph.owner
    let screen = LibraryScreenState(input: input, paging: paging)
    screen.shelves = shelves
    graph.bindLibraryProviders(to: screen)
    var callbacks = LibraryScreenCallbacks()
    callbacks.onItemSelected = owner.onItemSelected
    callbacks.onCoverViewportScrollingChanged = owner.onLibraryViewportScrollingChanged
    callbacks.onScrollPositionChanged = { [weak screen] position in
      if let screen {
        owner.onLibraryScrollPositionChanged(screen.input.scrollContextKey ?? screen.input.browseContextKey, position: position)
      }
    }
    callbacks.onSelectionModeChanged = { [tip] in if $0 { tip.markSelected() } }
    let picked: ([String]) -> [ReadableItem] = { [weak screen] ids in
      let keys = ModelStringSet(ids)
      return screen?.allSelectableItems.filter { keys.contains($0.id) } ?? []
    }
    callbacks.onCancelAdding = { [weak self, weak screen] in
      if let screen { self?.cancelAdding(screen) }
    }
    callbacks.onSelectionEdited = { [weak self] item, picked in
      self?.lists.adding.edit(item, picked: picked)
    }
    callbacks.onSelectionWindowChanged = { [weak self, weak screen] in
      if let self, let screen, screen.input.selectAnyItem {
        self.lists.adding.seed(screen, tip: self.tip)
      }
    }
    callbacks.onAddSelectionToList = { [weak lists] ids in lists?.presentAdd(picked(ids)) }
    callbacks.onSaveFiltersAsList = { [weak lists] in lists?.askToSave($0) }
    callbacks.onDownloadSelection = { owner.onDownloadRemoteItems(picked($0)) }
    callbacks.onMarkSelectionRead = { owner.onSetReadStatus(picked($0), markAsRead: $1) }
    // The owner supplies the read-status toast after the write.
    callbacks.onDeleteImported = owner.onDeleteImportedItem
    callbacks.onFilterStateChanged = { [weak self] in self?.applyFilters($0) }
    callbacks.onClearFilters = { [weak self] in
      let current = owner.uiState
      if !current.isSeriesBrowseActive {
        self?.pileReturn.picked(source: current.selectedSource, before: current.selectedLibraryFilters, now: .init())
      }
      owner.clearLibraryFilters()
    }
    callbacks.onClearSearch = { owner.onLibrarySearchQueryChanged("") }
    callbacks.onSearch = { [weak self] in self?.openSearch?($0) }
    callbacks.onSortModeChanged = owner.onLibrarySortModeChanged
    callbacks.onViewModeChanged = { [weak self] in self?.viewMode = $0 }
    callbacks.onGridCellSizeDpChanged = owner.onLibraryGridCellSizeChanged
    callbacks.onFadeReadItemsChanged = owner.onLibraryFadeReadItemsChanged
    callbacks.onCoverAsPrintedChanged = owner.onLibraryCoverAsPrintedChanged
    callbacks.onImportFile = files.present
    callbacks.onRetrySource = { [weak screen] in
      guard let screen, owner.uiState.selectedSource == screen.input.source,
        textEquals(owner.uiState.libraryBrowseContextKey, screen.input.browseContextKey)
      else { return }
      owner.retrySelectedSourceConnection()
    }
    callbacks.onDownloads = owner.showDownloadsSheet
    callbacks.onConnectServer = { [start, source = input.source] in
      start.request = .init(mode: .addSource, server: source == .LOCAL ? nil : source)
    }
    if input.showSortControl {
      callbacks.onFilterByTag = { [weak self] chip in
        let ui = owner.uiState
        if chip.filterPanel != nil {
          self?.applyFilters(ui.selectedLibraryFilters.filteringBy(chip))
          owner.onLibrarySearchQueryChanged("")
        }
      }
    }
    screen.callbacks = callbacks
    return screen
  }
}
