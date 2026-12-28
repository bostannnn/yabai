import CoreModel
import Foundation
import Observation

@MainActor @Observable package final class LibraryShelfVisibility {
  package var hidden = false
  package init() {}
}

public struct LibraryScreenInput {
  public var source: SourceType
  public var browseContextKey: String
  public var gridIdentityKey: String?
  public var items: [ReadableItem]
  var seriesGrid: LibrarySeriesGrid?
  package var foldPage: LibraryFoldPage?
  public var isLoadingSource = false
  public var refreshAction: LibraryRefreshAction?
  public var sourceUnreachable = false
  package var onlineCoverSources: Set<SourceType> = []
  public var sourceNotConnected = false
  package var catalogRefreshFailed = false
  public var filters = LibraryFilterState()
  public var filterPanels: [LibraryFilterPanel] = []
  public var filterFacets = LibraryFilterFacets()
  public var filterPool: [ReadableItem] = []
  public var libraryTitlesById = ModelStringMap<String>()
  public var searchPool: [ReadableItem] = []
  public var searchQuery = ""
  public var sortMode = defaultLibrarySortMode
  public var sortReversed = false
  public var gridCellSizeDp = defaultLibraryGridCellSizeDp
  public var showSortControl = true
  public var preferIssueLabels = false
  public var includeSeriesInIssueLabels = false
  public var lockedSortLabel: String?
  public var fadeReadItems = false
  public var catalogKind: LibraryCatalogKind? = .Books
  public var catalogCountKnown = true
  public var totalItemCount: Int?
  package var seriesProgressIdentity: AnyObject?
  public var actionContext = LibraryItemActionContext()
  public var ratings = ModelStringMap<LibraryRatingBadgeState>()
  public var pageCounts = ModelStringMap<Int>()
  public var readingStatusByItemId = ModelStringMap<LibraryReadingStatus>()
  public var selectAnyItem = false
  public var viewSelectableItems: [ReadableItem] = []
  package var scrollContextKey: String?
  public var initialScrollPosition = LibraryScrollPosition()
  public var filterPanelRequest = 0
  package var filterListMode: LibraryFilterListMode?
  package var addingToList: String?
  public var scrollToTopRequest: Int64 = 0
  public var resolveWindowBadgesForVisibleItems = false
  public var windowBadgesNeeded = true
  public init(source: SourceType, browseContextKey: String, items: [ReadableItem] = []) {
    self.source = source
    self.browseContextKey = browseContextKey
    self.items = items
  }
}
public struct LibraryScreenSavedState: Codable, Equatable, Sendable {
  public var openFilterPanel: String?
  public var isFilterSheetOpen: Bool
  public init(openFilterPanel: String? = nil, isFilterSheetOpen: Bool = false) {
    self.openFilterPanel = openFilterPanel
    self.isFilterSheetOpen = isFilterSheetOpen
  }
}
public struct LibraryScreenCallbacks {
  public var onItemSelected: (ReadableItem) -> Void = { _ in }
  package var onCancelAdding: (() -> Void)?
  public var onSelectionModeChanged: (Bool) -> Void = { _ in }
  public var onSelectedIdsChanged: ([String]) -> Void = { _ in }
  // Only user actions count as edits. Restoring, paging and closing can also change selectedIds.
  package var onSelectionEdited: ((ReadableItem, Bool) -> Void)?
  fileprivate var selectableItemsListener: (([ReadableItem]) -> Void)?
  public var onSelectableItemsChanged: ([ReadableItem]) -> Void {
    get { selectableItemsListener ?? { _ in } }
    set { selectableItemsListener = newValue }
  }
  package var onSelectionWindowChanged: (() -> Void)?
  public var onScrollPositionChanged: (LibraryScrollPosition) -> Void = { _ in }
  public var onScrolledChanged: (Bool) -> Void = { _ in }
  public var onCoverViewportScrollingChanged: (Bool) -> Void = { _ in }
  public var onDownloadSelection: ([String]) -> Void = { _ in }
  public var onAddSelectionToList: (([String]) -> Void)?
  public var onMarkSelectionRead: (([String], Bool) -> Void)?
  public var onToast: (String) -> Void = { _ in }
  public var onDeleteImported: ((ReadableItem) -> Void)?
  public var onClearFilters: () -> Void = {}
  public var onClearSearch: (() -> Void)?
  /// Opens the search. The rect is the pressed button's, on the screen.
  public var onSearch: ((CGRect) -> Void)?
  public var onFilterStateChanged: (LibraryFilterState) -> Void = { _ in }
  public var onSaveFiltersAsList: ((LibraryFilterState) -> Void)?
  public var onSortModeChanged: (LibrarySortMode) -> Void = { _ in }
  public var onViewModeChanged: (LibraryViewMode) -> Void = { _ in }
  public var onGridCellSizeDpChanged: (Int) -> Void = { _ in }
  public var onFadeReadItemsChanged: (Bool) -> Void = { _ in }
  public var onCoverAsPrintedChanged: ((Bool) -> Void)?
  public var onImportFile: (() -> Void)?
  public var onConnectServer: (() -> Void)?
  public var onRetrySource: (() -> Void)?
  public var onDownloads: () -> Void = {}
  public var onFilterByTag: ((LibraryBrowseChip) -> Void)?
  public init() {}
}
public struct LibraryScrollCommand: Equatable {
  public let serial: Int
  public let position: LibraryScrollPosition
  public let animated: Bool
  var targetsTopEdge = false
}
@MainActor @Observable public final class LibraryScreenState {
  // The plain loading view can report row zero before the first books arrive.
  @ObservationIgnored package var waitingForFold: LibraryScrollPosition?
  /// The filters the pile's button goes back to, until the list shows them.
  @ObservationIgnored package var backToPile: LibraryFilterState?
  package var isLeaving = false {
    didSet {
      guard isLeaving else { return }
      if let pile = input.foldPage?.pile, pile.isMoving { pile.show(pile.settled) }
      if scrolling {
        scrolling = false
        callbacks.onCoverViewportScrollingChanged(false)
      }
    }
  }
  public private(set) var input: LibraryScreenInput
  public var saved: LibraryScreenSavedState
  public private(set) var paging: LibraryGridPagingWindow?
  @ObservationIgnored private var cachedFilterCovers: LibraryFilterCovers?
  var filterCovers: LibraryFilterCovers? {
    guard !input.filterPool.isEmpty else { return nil }
    if let cachedFilterCovers { return cachedFilterCovers }
    let covers = LibraryFilterCovers(
      pool: input.filterPool,
      progress: { [weak self] in self?.effectiveContext.progressByItemId ?? [:] },
      showing: { [weak self] in Array(self?.renderedItems.prefix(3) ?? []) },
      coverImageUrlProvider: { [weak self] in self?.coverURL($0, $1) },
      onCoverVisible: { [weak self] in self?.onCoverVisible($0, $1) })
    cachedFilterCovers = covers
    return covers
  }
  public let badges = LibraryWindowBadgesState()
  let seriesStacks = LibrarySeriesStacks()
  @ObservationIgnored public var seriesStackResolver: LibrarySeriesStackResolver?
  public let prefetch = LibraryVisibleCoverPrefetcherState()
  public let refresh = LibraryRefreshState()
  package var shelves = LibraryShelfVisibility()
  var shelvesHidden: Bool {
    get { shelves.hidden }
    set { shelves.hidden = newValue }
  }
  package var pileBadges = LibraryWindowBadges()
  public private(set) var selectionMode = false
  public private(set) var selectedIds: [String] = []
  private(set) var selectedIdSet = ModelStringSet()
  public private(set) var scrollPosition = LibraryScrollPosition() {
    didSet {
      if oldValue.index != scrollPosition.index { updateActiveLetter() }
      let away = scrollPosition.index > 0 || scrollPosition.offset > 0
      if scrolled != away { scrolled = away }
      updateBackToTop()
    }
  }
  @ObservationIgnored private var gridColumns = 1
  private(set) var viewportID = UUID()
  private(set) var listAtTop = false
  private(set) var backToTopVisible = false
  private(set) var prefetchChange = ContinuousClock.now
  private(set) var scrolled = false
  public private(set) var scrollCommand: LibraryScrollCommand?
  public private(set) var pendingScrollRestore: LibraryScrollPosition?
  public private(set) var visibleIndices: [Int] = []
  public private(set) var scrolling = false
  public private(set) var scrollingForward = false
  public private(set) var tagSuggestions: [LibrarySearchTagSuggestion] = []
  public private(set) var alphabetSections: [LibraryAlphabetSection] = []
  public private(set) var revision = 0
  @ObservationIgnored private(set) lazy var browseControls = makeBrowseControls()
  var quickBook: ReadableItem?
  public var deleteImportedItem: ReadableItem?
  @ObservationIgnored public var callbacks: LibraryScreenCallbacks
  @ObservationIgnored public var coverURL: LibraryCoverURLProvider = { item, _ in item.coverUrl }
  @ObservationIgnored public var prefetchKey: LibraryCoverURLProvider = { item, _ in item.coverUrl }
  @ObservationIgnored public var onCoverVisible: LibraryCoverVisibleAction = { _, _ in }
  @ObservationIgnored public var badgeResolver:
    (@Sendable ([ReadableItem]) async throws -> LibraryWindowBadges)?
  @ObservationIgnored public var alphabetProvider:
    (@Sendable (LibrarySortMode) -> ModelFlow<[LibraryAlphabetSection]>)?
  @ObservationIgnored private var sortCache: (pagingRevision: Int?, modes: [LibrarySortMode])?
  @ObservationIgnored private var headingCache: (key: HeadingKey, heading: LibraryGridHeading)?
  @ObservationIgnored private var lengthLabels: [LengthKey: String] = [:]
  @ObservationIgnored private(set) var sortComputations = 0
  @ObservationIgnored private(set) var headingComputations = 0
  @ObservationIgnored private let picks = LibraryContextPicks()
  @ObservationIgnored private var commandSerial = 0
  private(set) var tagRevision = 0
  @ObservationIgnored private var previousPagedTopID: [UInt16]?
  @ObservationIgnored private var lastReportedPosition: LibraryScrollPosition?
  @ObservationIgnored private var lastReportedScrolled: Bool?
  public init(
    input: LibraryScreenInput, paging: LibraryGridPagingWindow? = nil,
    saved: LibraryScreenSavedState = .init(), callbacks: LibraryScreenCallbacks = .init()
  ) {
    self.input = input
    self.paging = paging
    self.saved = saved
    self.callbacks = callbacks
    pendingScrollRestore =
      (input.initialScrollPosition.index > 0 || input.initialScrollPosition.offset > 0)
      ? input.initialScrollPosition : nil
    scrollPosition = input.initialScrollPosition
    updateActiveLetter()
    updateBackToTop()
    scrolled = input.initialScrollPosition.index > 0 || input.initialScrollPosition.offset > 0
    refresh.update(source: input.source, action: input.refreshAction)
    picks.record(contextKey: input.browseContextKey, filters: input.filters)
    if input.filterPanelRequest != 0 { openRequestedFilters() }
  }
  public var availableSortModes: [LibrarySortMode] {
    if input.seriesGrid != nil { return [LibrarySeriesOrder.UnreadFirst.mode, LibrarySeriesOrder.Number.mode] }
    // Read input even on a hit so Observation tracks replacements. A paging revision
    // invalidates the window without flattening or comparing its items on each read.
    let mode = input.sortMode
    let window = paging?.revision
    if let sortCache, sortCache.pagingRevision == window { return sortCache.modes }
    let items = renderedItems
    let counts = input.pageCounts
    let modes = LibrarySortMode.allCases.filter { option in
      switch option {
      case .ISSUE_COUNT: mode == option || items.contains { $0.issueCount != nil }
      case .PAGES: mode == option || items.contains { counts.pageCountOf(item: $0) != nil }
      default: true
      }
    }
    sortComputations += 1
    sortCache = (window, modes)
    return modes
  }

  private struct HeadingKey: Equatable {
    let kind: LibraryCatalogKind
    let search: Bool
    let source: SourceType
    let filters: LibraryFilterState
    let counts: ModelOrderedMap<LibraryView, Int>
    let titles: ModelStringMap<String>
    let choosesView: Bool
    let shown: Int?
    let total: Int?
    let locale: Locale
  }

  func gridHeading(locale: Locale = .current) -> LibraryGridHeading? {
    if let series = input.seriesGrid {
      let title = nonblank(input.searchQuery) == nil ? series.kind?.plural : "Results"
      guard let title else { return nil }
      return .init(title: title, count: input.catalogCountKnown
        ? series.items.map { libraryIntegerLabel($0.count, locale: locale) } : nil)
    }
    guard let kind = input.catalogKind else { return nil }
    let countKnown = input.catalogCountKnown
      && (itemCount > 0 || (paging?.failure == nil && catalogRetry == nil))
    let key = HeadingKey(
      kind: kind, search: !trimmed(input.searchQuery).isEmpty, source: input.source,
      filters: input.filters, counts: input.filterFacets.counts.views, titles: input.libraryTitlesById,
      choosesView: input.filterListMode == nil,
      shown: countKnown ? filterShownCount : nil,
      total: countKnown ? input.totalItemCount : nil, locale: locale)
    if let headingCache, headingCache.key == key { return headingCache.heading }
    let heading = libraryGridHeading(
      kind: kind, source: key.source, filters: key.filters, searchActive: key.search,
      choosesView: key.choosesView, viewCounts: key.counts, libraryTitlesById: key.titles,
      shownCount: key.shown, totalCount: key.total, locale: locale)
    headingComputations += 1
    headingCache = (key, heading)
    return heading
  }

  private struct LengthKey: Hashable {
    let pages: Int
    let seriesCount: String?
    let locale: Locale
  }

  func lengthLabel(for item: ReadableItem, locale: Locale = .current) -> String? {
    guard let pages = input.pageCounts.pageCountOf(item: item) else { return nil }
    let key = LengthKey(pages: pages, seriesCount: item.seriesCountLabel(), locale: locale)
    if let label = lengthLabels[key] { return label }
    let label = libraryLengthLabel(pageCount: pages, seriesCount: key.seriesCount, locale: locale)
    if lengthLabels.count >= 512 { lengthLabels.removeAll(keepingCapacity: true) }
    lengthLabels[key] = label
    return label
  }

  public var renderedItems: [ReadableItem] {
    paging?.loadedItems ?? input.seriesGrid?.selection ?? input.items
  }
  var gridItems: [ReadableItem] {
    guard let series = input.seriesGrid else { return input.items }
    return series.items ?? []
  }
  private(set) var gridMove = 0
  func showGrid(_ items: [ReadableItem], selection: [ReadableItem], kind: LibrarySeriesKind) {
    guard var series = input.seriesGrid else { return }
    if series.items != nil { gridMove &+= 1 }
    series.kind = kind
    series.items = items
    series.selection = selection
    selectionCache = nil
    input.seriesGrid = series
    revision &+= 1
    sanitizeSelection()
  }
  public var itemCount: Int { paging?.itemCount ?? gridItems.count }
  public var loading: Bool {
    (input.seriesGrid != nil && input.seriesGrid?.items == nil) || input.isLoadingSource || paging?.isRefreshing == true
      || (paging?.failure != nil && paging?.isLoading == true && itemCount == 0)
      || (input.refreshAction?.refreshing == true && showsEmptyCatalog)
  }
  public var leadingCount: Int { input.foldPage == nil ? 1 : 2 }
  /// Show all left the words on the grid.
  var searchApplied: Bool { !trimmed(input.searchQuery).isEmpty }
  var pickingBooks: Bool { selectionMode && input.addingToList == nil }
  public var hideTabBar: Bool { pickingBooks }
  public var effectiveContext: LibraryItemActionContext {
    input.actionContext.withWindowBadges(badges.value)
  }
  public var effectiveRatings: ModelStringMap<LibraryRatingBadgeState> {
    badges.value.displayRatingByItemId.overlaidBy(input.ratings)
  }
  func isSelectable(_ item: ReadableItem) -> Bool {
    // Imported books can join lists and have a reading status, even with no download action.
    input.selectAnyItem || (input.source == .LOCAL && item.isLocalImport)
      || (input.actionContext.downloadableItemIds.contains(item.id)
      && !input.actionContext.downloadingItemIds.contains(item.id))
  }
  private struct SelectionWindow {
    let pagingRevision: Int?
    let renderedIds: [String]
    let selectable: [ReadableItem]
    let selectableIds: ModelStringSet
    var all: [ReadableItem]?
  }
  @ObservationIgnored private var selectionCache: SelectionWindow?
  @ObservationIgnored private(set) var selectionComputations = 0

  private var selectionWindow: SelectionWindow {
    // Observe both inputs even on a hit. A page may arrive before pagingWindowChanged runs.
    let pagingRevision = paging?.revision
    let current = input
    if let selectionCache, selectionCache.pagingRevision == pagingRevision { return selectionCache }
    let rendered = renderedItems
    let available = current.selectAnyItem ? rendered : rendered.filter { isSelectable($0) }
    let window = SelectionWindow(
      pagingRevision: pagingRevision, renderedIds: rendered.map(\.id), selectable: available,
      selectableIds: ModelStringSet(available.lazy.map(\.id)))
    selectionComputations += 1
    selectionCache = window
    return window
  }
  public var selectableItems: [ReadableItem] { selectionWindow.selectable }
  public var allSelectableItems: [ReadableItem] {
    let window = selectionWindow
    guard paging != nil else { return window.selectable }
    if let all = window.all { return all }
    let all = libraryDownloadSelectableItems(
      screenSelectableItems: window.selectable, viewDownloadableItems: input.viewSelectableItems,
      isPaged: true)
    selectionCache?.all = all
    return all
  }
  private struct Rail {
    let items: [ReadableItem]
    let mode: LibrarySortMode
    let starts: ModelStringMap<Int>
    let letters, reversed: [String]
  }
  @ObservationIgnored private var cachedRail: Rail?
  @ObservationIgnored private(set) var railBookReads = 0
  private var rail: Rail {
    let items = input.items
    let mode = input.sortMode
    // Keep both arrays alive during the identity check. An edit copies the shared buffer.
    if let cachedRail, cachedRail.mode == mode, cachedRail.items.count == items.count,
      items.withUnsafeBufferPointer({ current in
        cachedRail.items.withUnsafeBufferPointer { $0.baseAddress == current.baseAddress }
      })
    { return cachedRail }
    var starts = ModelStringMap<Int>()
    for (offset, item) in items.enumerated() {
      railBookReads += 1
      if let letter = item.sortFilterLetter(sortMode: mode), starts[letter] == nil {
        starts[letter] = offset
      }
    }
    let letters = alphabetNavigationSections(sectionKeys: starts.keys)
    let rail = Rail(items: items, mode: mode, starts: starts, letters: letters, reversed: letters.reversed())
    cachedRail = rail
    return rail
  }
  public var letters: [String] {
    if paging != nil { return alphabetSections.map(\.letter) }
    return input.sortReversed ? rail.reversed : rail.letters
  }
  public var railVisible: Bool {
    input.showSortControl && input.sortMode.usesAlphabetRail && trimmed(input.searchQuery).isEmpty
      && !letters.isEmpty
  }
  public private(set) var activeLetter: String?

  func setGridColumns(_ count: Int) {
    gridColumns = count
    updateBackToTop()
  }

  private func updateBackToTop() {
    let visible = shouldShowLibraryBackToTop(
      firstVisibleItemIndex: scrollPosition.index, firstVisibleItemScrollOffset: listOffset,
      leadingContentItemCount: leadingCount, columnCount: gridColumns)
    if backToTopVisible != visible { backToTopVisible = visible }
  }

  private func updateActiveLetter() {
    let letter = currentLetter()
    if activeLetter.map(textKey) != letter.map(textKey) { activeLetter = letter }
  }

  private func currentLetter() -> String? {
    let index = input.foldPage != nil && scrollPosition.index == 1 ? 0 : scrollPosition.index - leadingCount
    if paging != nil { return alphabetSections.last { $0.itemOffset <= index }?.letter }
    guard input.items.indices.contains(index) else { return nil }
    return input.items[index].sortFilterLetter(sortMode: input.sortMode)
  }
  public func item(at index: Int) -> ReadableItem? {
    if let paging { return paging.item(at: index) }
    let items = gridItems
    return items.indices.contains(index) ? items[index] : nil
  }
  package func update(_ next: LibraryScreenInput, paging: LibraryGridPagingWindow?) {
    if self.paging !== paging {
      self.paging = paging
      sortCache = nil
      previousPagedTopID = nil
      alphabetSections = []
    }
    update(next)
  }
  public func update(_ next: LibraryScreenInput) {
    let previous = input
    let oldLeading = leadingCount
    let top = listStart
    if sortCache != nil && (previous.sortMode != next.sortMode || previous.sortReversed != next.sortReversed
      || previous.pageCounts != next.pageCounts || (paging == nil && previous.items != next.items))
    {
      sortCache = nil
    }
    if cachedFilterCovers != nil && previous.filterPool != next.filterPool { cachedFilterCovers = nil }
    if !tagSuggestions.isEmpty { tagRevision += 1; tagSuggestions = [] }
    if previous.seriesProgressIdentity !== next.seriesProgressIdentity
      || (next.seriesProgressIdentity == nil
          && previous.actionContext.progressByItemId != next.actionContext.progressByItemId) {
      seriesStacks.invalidate()
    }
    selectionCache = nil
    input = next
    updateActiveLetter()
    updateBackToTop()
    revision += 1
    refresh.update(source: next.source, action: next.refreshAction)
    let contextChanged = !textEquals(previous.browseContextKey, next.browseContextKey)
    if contextChanged || previous.gridIdentityKey.map(textKey) != next.gridIdentityKey.map(textKey)
    {
      viewportID = UUID()
      previousPagedTopID = nil
      lastReportedPosition = nil
      lastReportedScrolled = nil
      visibleIndices = []
      scrollingForward = false
      scrolling = false
      let start = startPosition(before: scrollPosition, picks: picks)
      scrollPosition = start
      callbacks.onCoverViewportScrollingChanged(false)
      // The pile and its heading exist before any page loads. A viewport report must
      // not cancel their move while the new browse context is being attached.
      let immediate = start.index == .zero || (next.foldPage != nil && start == .init(index: libraryFoldListRow))
      pendingScrollRestore = immediate ? nil : start
      if immediate { requestScroll(start) }
      prefetch.reset(context: next.browseContextKey)
    }
    picks.record(contextKey: next.browseContextKey, filters: next.filters)
    if next.filterPanelRequest != previous.filterPanelRequest && next.filterPanelRequest != 0 {
      openRequestedFilters()
    }
    if next.scrollToTopRequest > previous.scrollToTopRequest
      || (previous.seriesGrid != nil && previous.seriesGrid?.unreadFirst != next.seriesGrid?.unreadFirst) {
      pendingScrollRestore = nil
      requestScroll(top)
    }
    if !contextChanged && next.sortMode == .DATE_ADDED && next.showSortControl,
      let old = previous.items.first?.id, let new = next.items.first?.id, !textEquals(old, new)
    {
      requestScroll(top)
    }
    let added = leadingCount - oldLeading
    if added > 0, let before = waitingForFold {
      waitingForFold = nil
      let start = libraryFoldStart(saved: next.initialScrollPosition, before: before, startsUp: false)
      scrollPosition = start
      pendingScrollRestore = start.index > 0 ? start : nil
    } else if added > 0 && pendingScrollRestore == nil && scrollPosition.index <= added
      && scrollPosition.offset == 0
    {
      requestScroll(.init())
    }
    sanitizeSelection()
  }
  public func pagingWindowChanged() {
    if let paging, input.showSortControl, input.sortMode == .DATE_ADDED {
      let next = paging.pages.first(where: { !$0.data.isEmpty })?.data.first.map { textKey($0.id) }
      if let previousPagedTopID, let next, previousPagedTopID != next {
        requestScroll(listStart)
      }
      previousPagedTopID = next
    } else {
      previousPagedTopID = nil
    }
    sanitizeSelection()
  }
  public func sanitizeSelection() {
    // Browsing has no picks to reconcile. List mode still needs a signal for late pages.
    if selectionMode || !selectedIds.isEmpty || callbacks.selectableItemsListener != nil {
      let window = selectionWindow
      let available = window.selectable
      if !selectedIds.isEmpty {
        let sanitized = sanitizeLibraryDownloadSelection(
          selectedIds: selectedIds, renderedIds: ModelStringSet(window.renderedIds),
          selectableIds: window.selectableIds, isPaged: paging != nil)
        if sanitized != selectedIds { setSelected(sanitized) }
      }
      callbacks.selectableItemsListener?(available)
      if available.isEmpty && selectionMode && paging == nil && input.addingToList == nil { closeSelection() }
    }
    if input.selectAnyItem { callbacks.onSelectionWindowChanged?() }
  }
  package func canSelect(_ item: ReadableItem) -> Bool {
    // Same union as allSelectableItems, without materializing the full catalog for a pile book.
    guard isSelectable(item) || paging != nil else { return false }
    let matches: (ReadableItem) -> Bool = { textEquals($0.id, item.id) }
    guard let paging else { return renderedItems.contains(where: matches) }
    return (isSelectable(item) && paging.pages.contains { $0.data.contains(where: matches) })
      || input.viewSelectableItems.contains(where: matches)
  }
  public func startSelection(item: ReadableItem? = nil) {
    if let item, !canSelect(item) { return }
    if let item, input.selectAnyItem { callbacks.onSelectionEdited?(item, true) }
    selectionMode = true
    callbacks.onSelectionModeChanged(true)
    setSelected(item.map { [$0.id] } ?? [])
    sanitizeSelection()
  }
  /// Restore the scaffold's selection, including IDs beyond the loaded paging window.
  package func restoreSelection(_ ids: [String]) {
    let available = ModelStringSet(allSelectableItems.map(\.id))
    guard !available.isEmpty || input.addingToList != nil else { closeSelection(); return }
    selectionMode = true
    setSelected(ids.filter(available.contains))
  }
  public func closeSelection() {
    selectionMode = false
    setSelected([])
    callbacks.onSelectionModeChanged(false)
  }
  private func setSelected(_ ids: [String]) {
    selectedIdSet = ModelStringSet(ids)
    selectedIds = ids
    callbacks.onSelectedIdsChanged(ids)
  }
  public func tap(_ item: ReadableItem) {
    if selectionMode { toggle(item) } else { callbacks.onItemSelected(item) }
  }
  public func toggle(_ item: ReadableItem) {
    let window = selectionWindow
    guard window.selectableIds.contains(item.id) else { return }
    let updated = selectedIdSet.toggle(item.id)
    if input.selectAnyItem { callbacks.onSelectionEdited?(item, updated.contains(item.id)) }
    setSelected(
      orderLibraryDownloadSelection(
        selectedIds: updated,
        renderedIds: window.renderedIds, isPaged: paging != nil))
  }
  public func selectAll() {
    let items = allSelectableItems
    if input.selectAnyItem, let edit = callbacks.onSelectionEdited {
      for item in items { edit(item, true) }
    }
    setSelected(items.map(\.id))
  }
  public enum SelectionAction {
    case download, addToList
    case markRead(Bool)
  }
  public func performSelection(_ action: SelectionAction) {
    guard !selectedIds.isEmpty else { return }
    let ids = selectedIds
    switch action {
    case .download:
      guard input.source != .LOCAL else { return }
      callbacks.onDownloadSelection(ids)
    case .addToList: callbacks.onAddSelectionToList?(ids)
    case .markRead(let read):
      callbacks.onMarkSelectionRead?(ids, read)
      callbacks.onToast(
        ids.count == 1
          ? "Marked as \(read ? "finished" : "unread")"
          : "\(ids.count) books marked as \(read ? "finished" : "unread")")
    }
    closeSelection()
  }
  // Sheet and dock are interchangeable presenters for the same editing session.
  private let filterTags = LibraryFilterTagIndex()
  private let filterFacets = LibraryFacetIndex()
  @ObservationIgnored private var currentFilters: LibraryFilterSheetState?
  var filterSession: LibraryFilterSheetState {
    if let currentFilters { return currentFilters }
    let session = LibraryFilterSheetState(
      panels: input.filterPanels, filters: input.filters, facets: input.filterFacets,
      libraryTitlesById: input.libraryTitlesById, shownCount: filterShownCount, totalCount: input.totalItemCount,
      source: input.source, initialPanel: saved.openFilterPanel.flatMap(LibraryFilterPanel.init(rawValue:)),
      listMode: input.filterListMode,
      onFilterStateChanged: { [weak self] in self?.callbacks.onFilterStateChanged($0) },
      onClearFilters: { [weak self] in self?.callbacks.onClearFilters() },
      onDismiss: { [weak self] in self?.dismissFilters() },
      onSaveAsList: callbacks.onSaveFiltersAsList.map { _ in
        { [weak self] in
          guard let self else { return }
          callbacks.onSaveFiltersAsList?(input.filters)
        }
      })
    session.tagIndex = filterTags
    session.facetIndex = filterFacets
    currentFilters = session
    return session
  }
  private func openRequestedFilters() {
    openFilters(input.filterListMode == nil ? saved.openFilterPanel.flatMap(LibraryFilterPanel.init(rawValue:)) : nil)
  }
  public func openFilters(_ panel: LibraryFilterPanel?) {
    saved.openFilterPanel = panel?.rawValue
    saved.isFilterSheetOpen = true
    currentFilters?.open(at: panel)
  }
  func toggleFilters() {
    if !saved.isFilterSheetOpen { openFilters(nil) }
    else if let currentFilters { currentFilters.dismiss() }
    else { dismissFilters() }
  }
  public func dismissFilters() {
    currentFilters = nil
    saved.isFilterSheetOpen = false
  }
  public func reportViewport(position: LibraryScrollPosition, visible: [Int], scrolling: Bool) {
    guard !isLeaving else { return }
    if listAtTop != (position.index > 0) { listAtTop = position.index > 0 }
    let oldForward = scrollingForward
    if position != scrollPosition {
      scrollingForward =
        position.index > scrollPosition.index
        || (position.index == scrollPosition.index && position.offset > scrollPosition.offset)
    }
    if scrolling && pendingScrollRestore != nil { pendingScrollRestore = nil }
    if visibleIndices != visible || scrollingForward != oldForward || self.scrolling != scrolling {
      prefetchChange = .now
    }
    if scrollPosition != position { scrollPosition = position }
    if visibleIndices != visible { visibleIndices = visible }
    if self.scrolling != scrolling {
      self.scrolling = scrolling
      callbacks.onCoverViewportScrollingChanged(scrolling)
    }
    if pendingScrollRestore == nil && lastReportedPosition != position {
      callbacks.onScrollPositionChanged(position)
      lastReportedPosition = position
    }
    let scrolled = position.index > 0 || position.offset > 0
    if lastReportedScrolled != scrolled {
      callbacks.onScrolledChanged(scrolled)
      lastReportedScrolled = scrolled
    }
    paging?.setFirstVisibleIndex(max(0, position.index - leadingCount))
  }
  public func restoreIfReady() async throws {
    guard let saved = pendingScrollRestore, paging?.failure == nil else { return }
    switch libraryScrollRestoreStep(
      saved: saved, gridItemCount: leadingCount + itemCount,
      isLoading: loading || paging?.isLoading == true, canLoadMore: paging?.canLoadMore == true)
    {
    case .ScrollToSaved:
      requestScroll(saved)
      pendingScrollRestore = nil
    case .LoadMore: if let paging, itemCount > 0 { try await paging.access(itemCount - 1) }
    case .GiveUp: pendingScrollRestore = nil
    case .Wait: break
    }
  }
  public func requestScroll(_ position: LibraryScrollPosition, animated: Bool = false) {
    commandSerial += 1
    scrollCommand = .init(serial: commandSerial, position: position, animated: animated)
  }
  package func requestScrollToTop() {
    // A reselect supersedes restoration, including while more pages are loading.
    pendingScrollRestore = nil
    commandSerial += 1
    scrollCommand = .init(serial: commandSerial, position: .init(), animated: false, targetsTopEdge: true)
  }
  public func backToTop() {
    if selectionMode || input.foldPage != nil { requestScrollToTop() }
    else { requestScroll(.init(), animated: scrollPosition.index <= 80) }
  }
  public func jump(to letter: String) {
    let offset: Int?
    if paging != nil {
      offset = alphabetSections.first { textEquals($0.letter, letter) }?.itemOffset
    } else {
      offset = rail.starts[letter]
    }
    if let offset { requestScroll(.init(index: leadingCount + offset)) }
  }
  public func observeAlphabet() async throws {
    guard paging != nil, input.sortMode.usesAlphabetRail, let alphabetProvider else {
      alphabetSections = []
      updateActiveLetter()
      return
    }
    for try await sections in alphabetProvider(input.sortMode) {
      try Task.checkCancellation()
      alphabetSections = sections
      updateActiveLetter()
    }
  }
  func chooseSuggestion(_ chip: LibraryBrowseChip, version: Int) {
    guard version == tagRevision, chip.filterPanel != nil,
          tagSuggestions.contains(where: { $0.chip == chip }) else { return }
    callbacks.onFilterByTag?(chip)
  }

  public func updateSuggestions(sorting: LibraryTagSorting) async throws {
    tagRevision += 1
    let ticket = tagRevision
    guard callbacks.onFilterByTag != nil, !trimmed(input.searchQuery).isEmpty else {
      tagSuggestions = []
      return
    }
    tagSuggestions = []
    let version = revision
    let suggestions = try await Self.suggestions(input.searchPool, input.searchQuery, sorting, input.filterPanels)
    try Task.checkCancellation()
    if ticket == tagRevision && version == revision { tagSuggestions = suggestions }
  }
  @concurrent private static func suggestions(
    _ items: [ReadableItem], _ query: String, _ sorting: LibraryTagSorting, _ panels: [LibraryFilterPanel]
  ) async throws -> [LibrarySearchTagSuggestion] {
    try librarySearchTagSuggestions(items, query, sorting, panels: panels)
  }
  public func dispose() {
    if !isLeaving { callbacks.onCoverViewportScrollingChanged(false) }
  }
}

// Serialize access to the panel's partial index across queries and openings of the same catalog.
package actor LibraryPanelSearch {
  private let computer = LibraryDerivedStateComputer()
  private var index = LibrarySearchIndex.Incremental([])
  package private(set) var indexBuilds = 0
  package init() {}

  package func compute(_ input: LibraryDerivedStateInput) throws -> LibraryDerivedState {
    try Task.checkCancellation()
    var request = input
    // Ask only for source rows and progress. The panel never displays the grid's sorted list.
    request.pagedGridActive = true
    var result = try computer.computeQuick(request)
    try Task.checkCancellation()
    if index.items != result.sourceItems {
      index = .init(result.sourceItems)
      indexBuilds += 1
    }
    if nonblank(input.selectedLibrarySearchQuery) != nil {
      let order: LibraryItemComparator? =
        input.isSeriesBrowseActive ? { canonicalSeriesIssueComparator($0, $1) } : nil
      result.visibleItems = try index.matches(query: input.selectedLibrarySearchQuery, tieBreaker: order)
    } else {
      result.visibleItems = []
    }
    return result
  }
}
