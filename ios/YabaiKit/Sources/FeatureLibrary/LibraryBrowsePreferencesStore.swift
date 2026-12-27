import CoreCommon
import CoreModel

public let defaultLibrarySortMode = LibrarySortMode.LAST_READ
public struct LibraryBrowsePreferences: Hashable, Sendable, ModelCopying {
  public var filtersBySource: ModelOrderedMap<SourceType, LibraryFilterState>
  public var sortsBySource: ModelOrderedMap<SourceType, LibrarySortMode>
  public var sortReversedBySource: ModelOrderedMap<SourceType, Bool>
  public var filterPanelsBySource: ModelOrderedMap<SourceType, [LibraryFilterPanel]>
  public var gridCellSizeDp: Int
  public var fadeReadItems: Bool
  public var seriesUnreadFirst: Bool
  public var coverAsPrinted: Bool
  public init(
    filtersBySource: ModelOrderedMap<SourceType, LibraryFilterState> = [:],
    sortsBySource: ModelOrderedMap<SourceType, LibrarySortMode> = [:],
    sortReversedBySource: ModelOrderedMap<SourceType, Bool> = [:],
    filterPanelsBySource: ModelOrderedMap<SourceType, [LibraryFilterPanel]> = [:],
    gridCellSizeDp: Int = defaultLibraryGridCellSizeDp, fadeReadItems: Bool = false,
    seriesUnreadFirst: Bool = true,
    coverAsPrinted: Bool = false
  ) {
    self.filtersBySource = filtersBySource
    self.sortsBySource = sortsBySource
    self.sortReversedBySource = sortReversedBySource
    self.filterPanelsBySource = filterPanelsBySource
    self.gridCellSizeDp = gridCellSizeDp
    self.fadeReadItems = fadeReadItems
    self.seriesUnreadFirst = seriesUnreadFirst
    self.coverAsPrinted = coverAsPrinted
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.filtersBySource == rhs.filtersBySource && lhs.sortsBySource == rhs.sortsBySource
      && lhs.sortReversedBySource == rhs.sortReversedBySource
      && lhs.filterPanelsBySource == rhs.filterPanelsBySource
      && lhs.gridCellSizeDp == rhs.gridCellSizeDp && lhs.fadeReadItems == rhs.fadeReadItems
      && lhs.seriesUnreadFirst == rhs.seriesUnreadFirst
      && lhs.coverAsPrinted == rhs.coverAsPrinted
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(filtersBySource)
    hasher.combine(sortsBySource)
    hasher.combine(sortReversedBySource)
    hasher.combine(filterPanelsBySource)
    hasher.combine(gridCellSizeDp)
    hasher.combine(fadeReadItems)
    hasher.combine(seriesUnreadFirst)
    hasher.combine(coverAsPrinted)
  }
}

public protocol LibraryBrowsePreferencesStore: Sendable {
  var preferencesFlow: CurrentValueFlow<LibraryBrowsePreferences> { get }
  func setFilters(sourceType: SourceType, filters: LibraryFilterState) async throws
  func setSortMode(sourceType: SourceType, sortMode: LibrarySortMode, reversed: Bool) async throws
  func setFilterPanels(sourceType: SourceType, panels: [LibraryFilterPanel]) async throws
  func setGridCellSizeDp(gridCellSizeDp: Int) async throws
  func setSeriesUnreadFirst(_ unreadFirst: Bool) async throws
  func setFadeReadItems(fadeReadItems: Bool) async throws
  func setCoverAsPrinted(coverAsPrinted: Bool) async throws
}

extension LibraryBrowsePreferencesStore {
  public func setSortMode(sourceType: SourceType, sortMode: LibrarySortMode) async throws {
    try await setSortMode(sourceType: sourceType, sortMode: sortMode, reversed: false)
  }

  // The protocol requirement keeps dispatch dynamic even through an existential.
  public func setCoverAsPrinted(coverAsPrinted: Bool) async throws {
    try await ignoreLibraryCoverAsPrinted(coverAsPrinted: coverAsPrinted)
  }
  public func setCoverAsPrinted(_ coverAsPrinted: Bool) async throws {
    try await setCoverAsPrinted(coverAsPrinted: coverAsPrinted)
  }
}
private func ignoreLibraryCoverAsPrinted(coverAsPrinted: Bool) async throws {}

public final class UserDefaultsLibraryBrowsePreferencesStore: LibraryBrowsePreferencesStore {
  public let preferencesFlow: CurrentValueFlow<LibraryBrowsePreferences>
  private let latestPreferences: CurrentValueFlow<LibraryBrowsePreferences>
  private let dataStore: any PreferencesDataStore
  private let startupPreferences: any StartupPreferences
  public init(
    dataStore: any PreferencesDataStore = UserDefaultsPreferencesDataStore(
      suiteName: "unified_reader_library_browse_preferences"),
    startupPreferences: any StartupPreferences = UserDefaultsStartupPreferences(
      suiteName: "unified_reader_library_browse_startup_preferences"),
    scope: TaskScope, ioRetryDelayMillis: Int64 = 1_000
  ) {
    self.dataStore = dataStore
    self.startupPreferences = startupPreferences
    let snapshot = loadStartupLibraryBrowsePreferences(startupPreferences: startupPreferences)
    preferencesFlow = CurrentValueFlow(snapshot)
    latestPreferences = CurrentValueFlow(snapshot)
    let flow = preferencesFlow
    let latest = latestPreferences
    scope.launch {
      let receive: @Sendable (LibraryBrowsePreferences) -> Void = { preferences in
        latest.set(preferences)
        writeStartupLibraryBrowsePreferences(
          startupPreferences: startupPreferences, preferences: preferences)
        flow.set(preferences)
      }
      while true {
        do {
          for try await snapshot in dataStore.data {
            try Task.checkCancellation()
            receive(snapshot.toLibraryBrowsePreferences())
          }
          try Task.checkCancellation()
          return
        } catch {
          try Task.checkCancellation()
          guard error is PreferencesIOError else { throw error }
          receive(loadStartupLibraryBrowsePreferences(startupPreferences: startupPreferences))
          if ioRetryDelayMillis > 0 { try await Task.sleep(for: .milliseconds(ioRetryDelayMillis)) }
        }
      }
    }
  }
  public func setFilters(sourceType: SourceType, filters: LibraryFilterState) async throws {
    try await dataStore.edit { $0.writeFilterState(sourceType: sourceType, filters: filters) }
    let updated = latestPreferences.value.copy {
      $0.filtersBySource = $0.filtersBySource.updatedFilters(
        sourceType: sourceType, filters: filters)
    }
    latestPreferences.set(updated)
    writeStartupLibraryBrowsePreferences(
      startupPreferences: startupPreferences, preferences: updated)
  }
  public func setSortMode(sourceType: SourceType, sortMode: LibrarySortMode, reversed: Bool) async throws {
    try await dataStore.edit { $0.writeSortMode(sourceType: sourceType, sortMode: sortMode, reversed: reversed) }
    let updated = latestPreferences.value.copy {
      $0.sortReversedBySource[sourceType] = reversed ? true : nil
      $0.sortsBySource = $0.sortsBySource.updatedSortMode(
        sourceType: sourceType, sortMode: sortMode)
    }
    latestPreferences.set(updated)
    writeStartupLibraryBrowsePreferences(
      startupPreferences: startupPreferences, preferences: updated)
  }
  public func setFilterPanels(sourceType: SourceType, panels: [LibraryFilterPanel]) async throws {
    try await dataStore.edit { $0.writeFilterPanels(sourceType: sourceType, panels: panels) }
    let updated = latestPreferences.value.copy {
      $0.filterPanelsBySource = $0.filterPanelsBySource.updatedFilterPanels(
        sourceType: sourceType, panels: panels)
    }
    latestPreferences.set(updated)
    writeStartupLibraryBrowsePreferences(
      startupPreferences: startupPreferences, preferences: updated)
  }
  public func setGridCellSizeDp(gridCellSizeDp: Int) async throws {
    let gridCellSizeDp = sanitizeLibraryGridCellSizeDp(value: gridCellSizeDp)
    try await dataStore.edit { $0.writeGridCellSizeDp(gridCellSizeDp: gridCellSizeDp) }
    let updated = latestPreferences.value.copy { $0.gridCellSizeDp = gridCellSizeDp }
    latestPreferences.set(updated)
    writeStartupLibraryBrowsePreferences(
      startupPreferences: startupPreferences, preferences: updated)
  }
  public func setSeriesUnreadFirst(_ unreadFirst: Bool) async throws {
    try await dataStore.edit { $0.writeSeriesUnreadFirst(unreadFirst) }
    let updated = latestPreferences.value.copy { $0.seriesUnreadFirst = unreadFirst }
    latestPreferences.set(updated)
    writeStartupLibraryBrowsePreferences(startupPreferences: startupPreferences, preferences: updated)
  }
  public func setFadeReadItems(fadeReadItems: Bool) async throws {
    try await dataStore.edit { $0.writeFadeReadItems(fadeReadItems: fadeReadItems) }
    let updated = latestPreferences.value.copy { $0.fadeReadItems = fadeReadItems }
    latestPreferences.set(updated)
    writeStartupLibraryBrowsePreferences(
      startupPreferences: startupPreferences, preferences: updated)
  }
  public func setCoverAsPrinted(coverAsPrinted: Bool) async throws {
    try await dataStore.edit { $0.writeCoverAsPrinted(coverAsPrinted: coverAsPrinted) }
    let updated = latestPreferences.value.copy { $0.coverAsPrinted = coverAsPrinted }
    latestPreferences.set(updated)
    writeStartupLibraryBrowsePreferences(
      startupPreferences: startupPreferences, preferences: updated)
  }
}
internal let LIBRARY_BROWSE_PREFERENCES_DATASTORE_NAME = "unified_reader_library_browse_preferences"
internal let LIBRARY_BROWSE_STARTUP_PREFERENCES_NAME =
  "unified_reader_library_browse_startup_preferences"
internal let LIBRARY_BROWSE_PREFERENCES_IO_RETRY_DELAY_MILLIS: Int64 = 1_000
