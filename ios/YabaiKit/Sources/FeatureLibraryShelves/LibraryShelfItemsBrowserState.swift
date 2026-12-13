import CoreModel
import FeatureLibrary
import Foundation
import Observation
import YabaiUI

public struct LibraryShelfItemsSavedState: Codable, Equatable, Sendable {
  public var kind: String
  public var search: LibraryShelfBrowserSearchSavedState
  public var view: LibraryShelfBrowserSavedForm
  public init(kind: String, search: LibraryShelfBrowserSearchSavedState, view: LibraryShelfBrowserSavedForm) {
    self.kind = kind; self.search = search; self.view = view
  }
}
@MainActor @Observable public final class LibraryShelfItemsBrowserState {
  public private(set) var shelves: LibraryShelvesState
  public private(set) var kind: LibraryShelfBrowserKind
  public private(set) var browseContextKey: String
  public private(set) var viewState: LibraryShelfBrowserViewState
  public let search: LibraryShelfBrowserSearchState
  public let options: LibraryBrowseControlsState
  public let prefetch = ShelfBrowserVisibleCoverPrefetcher()
  public private(set) var gridCellSizeDp: Int
  public private(set) var actionContext: LibraryItemActionContext
  public private(set) var scrollReset = 0
  public private(set) var revision = 0
  public private(set) var visibleIndices: [Int] = []
  public private(set) var scrolling = false
  var direction = ShelfBrowserCoverPrefetchScrollDirection.Idle
  public private(set) var switchedAtMillis: Int64?
  var allEntries: [LibraryShelfBrowserEntry] = []
  private(set) var entries: [LibraryShelfBrowserEntry] = []
  private(set) var availableSortModes: [ShelfBrowserSortMode] = []
  @ObservationIgnored public var onBack: () -> Void
  @ObservationIgnored public var onItemSelected: (ReadableItem) -> Void
  @ObservationIgnored public var onKindSelected: (LibraryShelfBrowserKind) -> Void = { _ in }
  @ObservationIgnored public var onGridCellSizeDpChanged: (Int) -> Void = { _ in }
  @ObservationIgnored public var onSearchQueryChanged: (String) -> Void = { _ in }
  @ObservationIgnored public var onCoverViewportScrollingChanged: (Bool) -> Void = { _ in }
  @ObservationIgnored public var onSelectItem: ((ReadableItem) -> Void)?
  @ObservationIgnored public var onDeleteImported: ((ReadableItem) -> Void)?
  public var deleteImportedItem: ReadableItem?
  @ObservationIgnored public var coverURL: LibraryCoverURLProvider = { item, _ in item.coverUrl }
  @ObservationIgnored public var prefetchKey: LibraryCoverURLProvider = { item, _ in item.coverUrl }
  @ObservationIgnored public var onCoverVisible: LibraryCoverVisibleAction = { _, _ in }
  @ObservationIgnored public var sleep: LibraryScreenSleep = libraryScreenSleep
  @ObservationIgnored public var nowMillis: () -> Int64 = { Int64(Date().timeIntervalSince1970 * 1000) }
  @ObservationIgnored public var uptimeMillis: () -> Int64 = { Int64(ProcessInfo.processInfo.systemUptime * 1000) }
  @ObservationIgnored private var lastOffset: CGFloat = 0
  public init(shelves: LibraryShelvesState, kind: LibraryShelfBrowserKind, browseContextKey: String = "shelves",
              gridCellSizeDp: Int = LibraryCoverSize.Small.cellSizeDp,
              actionContext: LibraryItemActionContext = .init(), saved: LibraryShelfItemsSavedState? = nil,
              onBack: @escaping () -> Void = {}, onItemSelected: @escaping (ReadableItem) -> Void = { _ in }) throws {
    self.shelves = shelves; self.kind = kind; self.browseContextKey = browseContextKey
    self.gridCellSizeDp = sanitizeLibraryGridCellSizeDp(value: gridCellSizeDp)
    self.actionContext = actionContext; self.onBack = onBack; self.onItemSelected = onItemSelected
    if let saved {
      guard let restored = LibraryShelfBrowserKind(rawValue: saved.kind) else { throw LibraryShelfBrowserRestoreError.unknownKind(saved.kind) }
      self.kind = restored
      viewState = try .restore(saved.view)
    } else { viewState = .init() }
    search = .init(context: browseContextKey, saved: saved?.search ?? .init())
    options = .init(label: "", selected: false, optionSections: [], gridCellSizeDp: gridCellSizeDp,
      fadeReadItems: false, showFadeReadItems: false, onOptionSelected: { _, _ in },
      onGridCellSizeDpChanged: { _ in }, onFadeReadItemsChanged: { _ in })
    allEntries = try shelves.browserState(self.kind).browserEntries(nowEpochMillis: nowMillis())
    options.onOptionSelected = { [weak self] section, option in self?.selectOption(section: section, option: option) }
    options.onGridCellSizeDpChanged = { [weak self] in self?.setGridSize($0) }
    search.onChanged = { [weak self] value in
      guard let self else { return }; refreshEntries(); resetScroll(); onSearchQueryChanged(value)
    }
    refreshEntries(); synchronizeOptions()
  }
  public var saved: LibraryShelfItemsSavedState { .init(kind: kind.rawValue, search: search.saved, view: viewState.save()) }
  public var tabs: [(LibraryShelfBrowserKind, Int)] { shelves.browserTabs(selected: kind) }
  var sortMode: ShelfBrowserSortMode {
    let mode = viewState.sortMode(kind)
    return availableSortModes.contains(mode) ? mode : .ShelfOrder
  }
  public var showsList: Bool { viewState.showsList(kind) }
  public var visibleItems: [ReadableItem] { entries.map(\.item) }
  public var coverVariant: LibraryCoverImageVariant { shelfBrowserCoverImageVariant(showListView: showsList, gridCellSizeDp: gridCellSizeDp) }
  public var usesOptionsSheet: Bool { !showsList }
  public func update(shelves: LibraryShelvesState, actionContext: LibraryItemActionContext, browseContextKey: String,
                     gridCellSizeDp: Int) throws {
    let previousSort = sortMode
    let nextEntries = try shelves.browserState(kind).browserEntries(nowEpochMillis: nowMillis())
    if !textEquals(self.browseContextKey, browseContextKey) {
      viewState = .init(); resetScroll()
    }
    self.browseContextKey = browseContextKey; self.shelves = shelves; self.actionContext = actionContext
    allEntries = nextEntries
    opened()
    refreshEntries()
    let size = sanitizeLibraryGridCellSizeDp(value: gridCellSizeDp)
    if size != self.gridCellSizeDp || previousSort != sortMode { resetScroll() }
    self.gridCellSizeDp = size; revision += 1; refreshEntries(); synchronizeOptions()
  }
  public func selectKind(_ kind: LibraryShelfBrowserKind) throws {
    guard kind != self.kind else { return }
    let next = try shelves.browserState(kind).browserEntries(nowEpochMillis: nowMillis())
    self.kind = kind; allEntries = next; switchedAtMillis = uptimeMillis()
    refreshEntries(); resetScroll(); synchronizeOptions(); onKindSelected(kind)
  }
  public func setSearchQuery(_ query: String) {
    guard !textEquals(search.query, query) else { return }
    search.setQuery(query)
  }
  public func back() {
    if search.consumesBack { setSearchQuery("") }
    else { closed(); onBack() }
  }
  /// Mounting or updating an open browser starts its search lifecycle; overlays do not close it.
  public func opened() { search.update(context: browseContextKey, isOpen: true) }
  public func closed() { search.update(context: browseContextKey, isOpen: false); options.dismiss(); dispose() }
  public func selectOption(section: String, option: String) {
    let previousSort = sortMode
    let previouslyShowedList = showsList
    if textEquals(section, SortSectionId), let mode = availableSortModes.first(where: { textEquals($0.rawValue, option) }) {
      viewState.setSortMode(kind, mode)
    } else if textEquals(section, LayoutSectionId) {
      viewState.setShowsList(kind, textEquals(option, ListOptionId))
    } else { return }
    refreshEntries()
    if previousSort != sortMode || previouslyShowedList != showsList { resetScroll() }
    synchronizeOptions()
  }
  public func setGridSize(_ value: Int) {
    let size = sanitizeLibraryGridCellSizeDp(value: value)
    guard size != gridCellSizeDp else { return }
    gridCellSizeDp = size; resetScroll(); synchronizeOptions(); onGridCellSizeDpChanged(size)
  }
  var marqueesEnabled: Bool { !options.saved.expanded && deleteImportedItem == nil }

  package func resetScroll() {
    scrollReset += 1; revision += 1; visibleIndices = []; lastOffset = 0
    viewState.scrolled = false; direction = .Idle
  }
  public func reportViewport(indices: [Int], offset: CGFloat, scrolling: Bool) {
    if offset != lastOffset { direction = offset > lastOffset ? .Forward : .Backward }
    lastOffset = offset; visibleIndices = indices; viewState.scrolled = offset > 0
    if self.scrolling != scrolling { self.scrolling = scrolling; onCoverViewportScrollingChanged(scrolling) }
  }
  public func dispose() { prefetch.cancel(); scrolling = false; onCoverViewportScrollingChanged(false) }
  private func refreshEntries() {
    availableSortModes = shelfBrowserSortModes(kind: kind, items: shelves.browserState(kind).books)
    entries = allEntries.searchedBy(search.query).sortedFor(sortMode)
  }
  func synchronizeOptions() {
    options.label = sortMode.label(kind)
    options.selected = sortMode != .ShelfOrder || showsList || gridCellSizeDp != defaultLibraryGridCellSizeDp
    options.optionSections = [
      .init(id: SortSectionId, title: "Sort", options: availableSortModes.map { .init(id: $0.rawValue, label: $0.label(kind), selected: $0 == sortMode) }),
      .init(id: LayoutSectionId, title: "Layout", options: [
        .init(id: GridOptionId, label: "Grid", selected: !showsList), .init(id: ListOptionId, label: "List", selected: showsList)])]
    options.showGridSizeOptions = !showsList
    options.updateView(gridCellSizeDp: gridCellSizeDp, fadeReadItems: false, coverAsPrinted: false)
  }
  public func contextActions(for item: ReadableItem) -> [AppContextAction] {
    libraryItemMenuEntries(item: item, context: actionContext,
      canSelect: onSelectItem != nil && actionContext.downloadableItemIds.contains(item.id) && !actionContext.downloadingItemIds.contains(item.id),
      canDeleteImported: onDeleteImported != nil).enumerated().map { index, entry in
      .init(id: String(index), title: entry.title, enabled: entry.enabled,
        destructive: entry.action == .deleteImported || entry.action == .deleteDownload, dividerBefore: entry.dividerBefore) { [weak self] in
          guard let self else { return }
          performLibraryItemMenuAction(entry.action, item: item, context: actionContext,
            onDeleteImported: { deleteImportedItem = $0 }, onSelect: { onSelectItem?($0) })
        }
      }
  }
  public var emptyTitle: String {
    if search.consumesBack { return "Nothing matches “\(trimmed(search.query))”" }
    switch kind { case .ContinueReading: return "Nothing in progress"; case .NextInSeries: return "Up next is empty"; case .RecentlyFinished: return "Nothing finished yet" }
  }
  public var emptyBody: String {
    if search.consumesBack { return "See all searches titles, authors and series." }
    switch kind {
    case .ContinueReading: return "Books you've started show up here."
    case .NextInSeries: return "The next issue of a series you're reading shows up here."
    case .RecentlyFinished: return "Books you finish show up here."
    }
  }
}
