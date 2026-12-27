import CoreModel
import FeatureLibrary
import FeatureLibraryShelves
import FeatureReaderCore
import FeatureReaderPreferences
import FeatureSettings

public enum TopLevelDestination: String, CaseIterable, Hashable, Sendable {
  case Library, Lists, Journal, Settings
}

public struct AppUiState: Hashable, Sendable {
  public var topLevel: TopLevelDestination
  public var sourceOrder: [SourceType]
  public var lastConnectedSources: ModelOrderedSet<SourceType>?
  public var selectedSource: SourceType
  public var selectedItemId: String? {
    didSet {
      if oldValue.map(textKey) != selectedItemId.map(textKey) { refreshSelectedIndex() }
    }
  }
  // Derived from this value's array and ID only. Copies share the result until either input changes.
  private(set) var selectedIndex: Int?
  private mutating func refreshSelectedIndex() {
    guard let selectedItemId else { selectedIndex = nil; return }
    selectedIndex = items.indices.first { textEquals(items[$0].id, selectedItemId) }
  }
  public var activeReader: FormatType?
  public var selectedReaderOpenMode: ReaderOpenMode
  // Scheduling distinguishes a new catalog from an unchanged copy even for equal contents.
  // These tokens deliberately do not participate in AppUiState value equality or hashing.
  private(set) var librariesIdentity = CatalogListIdentity()
  private(set) var itemsIdentity = CatalogListIdentity()
  public var libraries: [Library] {
    didSet { if !sharesCatalogStorage(oldValue, libraries) { librariesIdentity = CatalogListIdentity() } }
  }
  public var items: [ReadableItem] {
    didSet {
      if !sharesCatalogStorage(oldValue, items) {
        itemsIdentity = CatalogListIdentity()
        refreshSelectedIndex()
      }
    }
  }
  // Kotlin's catalog + imports always creates a new list. Swift may share storage when one
  // operand is empty, but a new snapshot must still invalidate the applied signatures.
  mutating func replaceCatalogItems(_ replacement: [ReadableItem]) {
    let previous = itemsIdentity
    items = replacement
    if itemsIdentity === previous { itemsIdentity = CatalogListIdentity() }
  }
  public var selectedReaderItem: ReadableItem?
  public var libraryFiltersAside: LibraryFiltersAside?
  // Show all suspends the current page's picks. The root's suspension travels with its query.
  var suspendedFilters: ModelOrderedMap<SourceType, LibraryFilterState> = [:]
  public var libraryFiltersBySource: ModelOrderedMap<SourceType, LibraryFilterState>
  public var librarySearchQueriesBySource: ModelOrderedMap<SourceType, String>
  public var librarySortsBySource: ModelOrderedMap<SourceType, LibrarySortMode>
  public var librarySortReversedBySource: ModelOrderedMap<SourceType, Bool>
  public var libraryFilterPanelsBySource: ModelOrderedMap<SourceType, [LibraryFilterPanel]>
  public var libraryGridCellSizeDp: Int
  public var libraryFadeReadItems: Bool
  public var librarySeriesUnreadFirst: Bool
  public var libraryCoverAsPrinted: Bool
  package var seriesProgressIdentity: AnyObject { progressIdentity }
  private(set) var progressIdentity = CatalogListIdentity()
  public var progressByItemId: ModelStringMap<ItemProgressSummary> {
    didSet { progressIdentity = CatalogListIdentity() }
  }
  public var downloadedRemoteItemIds: ModelStringSet
  private(set) var onDeviceIdentity = CatalogListIdentity()
  public var locallyAvailableRemoteItemIds: ModelStringSet {
    didSet { onDeviceIdentity = CatalogListIdentity() }
  }
  public var remoteItemLocalStateItemIds: ModelStringSet
  public var remoteItemLocalAvailabilityScopeIds: ModelStringSet
  public var remoteItemLocalStateKnownSourceLibraryScopeIds: ModelStringSet
  public var isRemoteItemLocalStateKnown: Bool
  public var isRemoteItemLocalStateRefreshing: Bool
  public var downloadingRemoteItemIds: ModelStringSet
  public var hydratedSources: ModelOrderedSet<SourceType>
  public var themeMode: ThemeMode
  public var comicReadingDirectionPreferences: ComicReadingDirectionPreferences
  public var comicReaderModePreferences: ComicReaderModePreferences
  public var connections: ModelOrderedMap<SourceType, RemoteSourceConnectionUiState>
  public var selectedSeriesKeys: ModelOrderedMap<SourceType, String>
  public var sourceItems: [ReadableItem]
  public var selectedLibraryFilterFacets: LibraryFilterFacets
  public var selectedSourceLibraryTitlesById: ModelStringMap<String>
  public var displayProgressByItemId: ModelStringMap<ItemProgressSummary>
  public var displayRatingByItemId: ModelStringMap<LibraryRatingBadgeState>
  public var displayPageCountByItemId: ModelStringMap<Int>
  public var displayReadingStatusByItemId: ModelStringMap<LibraryReadingStatus>
  public var remoteDownloadActionAvailability: RemoteDownloadActionAvailability
  public var libraryHasAllBadges: Bool
  public var visibleItems: [ReadableItem]
  public var libraryBrowseContextKey: String
  public var coldStartOrderedItemIdsBySource: ModelOrderedMap<SourceType, [String]>
  public var libraryScrollToTopRequest: Int64
  public var libraryShelvesState: LibraryShelvesState
  public var journalSnapshot: JournalSnapshot
  public var progressSyncNotice: AppProgressSyncNotice?
  public var pendingRemoteSyncSummary: AppPendingRemoteSyncSummary
  public var sourceConnectivityBySource: ModelOrderedMap<SourceType, SourceConnectivityState>
  public var readerCompletionState: AppReaderCompletionState?
  public var readerListContext: AppReaderListContext?

  public init(
    topLevel: TopLevelDestination = .Library,
    sourceOrder: [SourceType] = SourceType.allCases,
    lastConnectedSources: ModelOrderedSet<SourceType>? = nil,
    selectedSource: SourceType = SourceType.allCases.first ?? .LOCAL,
    selectedItemId: String? = nil,
    activeReader: FormatType? = nil,
    selectedReaderOpenMode: ReaderOpenMode = .Default,
    libraries: [Library] = [],
    items: [ReadableItem] = [],
    selectedReaderItem: ReadableItem? = nil,
    libraryFiltersAside: LibraryFiltersAside? = nil,
    libraryFiltersBySource: ModelOrderedMap<SourceType, LibraryFilterState> = [:],
    librarySearchQueriesBySource: ModelOrderedMap<SourceType, String> = [:],
    librarySortsBySource: ModelOrderedMap<SourceType, LibrarySortMode> = [:],
    librarySortReversedBySource: ModelOrderedMap<SourceType, Bool> = [:],
    libraryFilterPanelsBySource: ModelOrderedMap<SourceType, [LibraryFilterPanel]> = [:],
    libraryGridCellSizeDp: Int = defaultLibraryGridCellSizeDp,
    libraryFadeReadItems: Bool = false,
    librarySeriesUnreadFirst: Bool = true,
    libraryCoverAsPrinted: Bool = false,
    progressByItemId: ModelStringMap<ItemProgressSummary> = [:],
    downloadedRemoteItemIds: ModelStringSet = [],
    locallyAvailableRemoteItemIds: ModelStringSet = [],
    remoteItemLocalStateItemIds: ModelStringSet = [],
    remoteItemLocalAvailabilityScopeIds: ModelStringSet = [],
    remoteItemLocalStateKnownSourceLibraryScopeIds: ModelStringSet = [],
    isRemoteItemLocalStateKnown: Bool = false,
    isRemoteItemLocalStateRefreshing: Bool = false,
    downloadingRemoteItemIds: ModelStringSet = [],
    hydratedSources: ModelOrderedSet<SourceType> = [],
    themeMode: ThemeMode = .system,
    comicReadingDirectionPreferences: ComicReadingDirectionPreferences = ComicReadingDirectionPreferences(),
    comicReaderModePreferences: ComicReaderModePreferences = ComicReaderModePreferences(),
    connections: ModelOrderedMap<SourceType, RemoteSourceConnectionUiState> = ModelOrderedMap(
      SourceType.allCases.filter { $0 != .LOCAL }.map { ($0, RemoteSourceConnectionUiState(source: $0)) }
    ),
    selectedSeriesKeys: ModelOrderedMap<SourceType, String> = [:],
    sourceItems: [ReadableItem] = [],
    selectedLibraryFilterFacets: LibraryFilterFacets = LibraryFilterFacets(),
    selectedSourceLibraryTitlesById: ModelStringMap<String> = [:],
    displayProgressByItemId: ModelStringMap<ItemProgressSummary> = [:],
    displayRatingByItemId: ModelStringMap<LibraryRatingBadgeState> = [:],
    displayPageCountByItemId: ModelStringMap<Int> = [:],
    displayReadingStatusByItemId: ModelStringMap<LibraryReadingStatus> = [:],
    remoteDownloadActionAvailability: RemoteDownloadActionAvailability = RemoteDownloadActionAvailability(),
    libraryHasAllBadges: Bool = false,
    visibleItems: [ReadableItem] = [],
    libraryBrowseContextKey: String = "",
    coldStartOrderedItemIdsBySource: ModelOrderedMap<SourceType, [String]> = [:],
    libraryScrollToTopRequest: Int64 = 0,
    libraryShelvesState: LibraryShelvesState = LibraryShelvesState(),
    journalSnapshot: JournalSnapshot = JournalSnapshot(),
    progressSyncNotice: AppProgressSyncNotice? = nil,
    pendingRemoteSyncSummary: AppPendingRemoteSyncSummary = AppPendingRemoteSyncSummary(),
    sourceConnectivityBySource: ModelOrderedMap<SourceType, SourceConnectivityState> = [:],
    readerCompletionState: AppReaderCompletionState? = nil,
    readerListContext: AppReaderListContext? = nil
  ) {
    self.topLevel = topLevel
    self.sourceOrder = sourceOrder
    self.lastConnectedSources = lastConnectedSources
    self.selectedSource = selectedSource
    self.selectedItemId = selectedItemId
    self.activeReader = activeReader
    self.selectedReaderOpenMode = selectedReaderOpenMode
    self.libraries = libraries
    self.items = items
    self.selectedReaderItem = selectedReaderItem
    self.libraryFiltersAside = libraryFiltersAside
    self.libraryFiltersBySource = libraryFiltersBySource
    self.librarySearchQueriesBySource = librarySearchQueriesBySource
    self.librarySortsBySource = librarySortsBySource
    self.librarySortReversedBySource = librarySortReversedBySource
    self.libraryFilterPanelsBySource = libraryFilterPanelsBySource
    self.libraryGridCellSizeDp = libraryGridCellSizeDp
    self.libraryFadeReadItems = libraryFadeReadItems
    self.librarySeriesUnreadFirst = librarySeriesUnreadFirst
    self.libraryCoverAsPrinted = libraryCoverAsPrinted
    self.progressByItemId = progressByItemId
    self.downloadedRemoteItemIds = downloadedRemoteItemIds
    self.locallyAvailableRemoteItemIds = locallyAvailableRemoteItemIds
    self.remoteItemLocalStateItemIds = remoteItemLocalStateItemIds
    self.remoteItemLocalAvailabilityScopeIds = remoteItemLocalAvailabilityScopeIds
    self.remoteItemLocalStateKnownSourceLibraryScopeIds = remoteItemLocalStateKnownSourceLibraryScopeIds
    self.isRemoteItemLocalStateKnown = isRemoteItemLocalStateKnown
    self.isRemoteItemLocalStateRefreshing = isRemoteItemLocalStateRefreshing
    self.downloadingRemoteItemIds = downloadingRemoteItemIds
    self.hydratedSources = hydratedSources
    self.themeMode = themeMode
    self.comicReadingDirectionPreferences = comicReadingDirectionPreferences
    self.comicReaderModePreferences = comicReaderModePreferences
    self.connections = connections
    self.selectedSeriesKeys = selectedSeriesKeys
    self.sourceItems = sourceItems
    self.selectedLibraryFilterFacets = selectedLibraryFilterFacets
    self.selectedSourceLibraryTitlesById = selectedSourceLibraryTitlesById
    self.displayProgressByItemId = displayProgressByItemId
    self.displayRatingByItemId = displayRatingByItemId
    self.displayPageCountByItemId = displayPageCountByItemId
    self.displayReadingStatusByItemId = displayReadingStatusByItemId
    self.remoteDownloadActionAvailability = remoteDownloadActionAvailability
    self.libraryHasAllBadges = libraryHasAllBadges
    self.visibleItems = visibleItems
    self.libraryBrowseContextKey = libraryBrowseContextKey
    self.coldStartOrderedItemIdsBySource = coldStartOrderedItemIdsBySource
    self.libraryScrollToTopRequest = libraryScrollToTopRequest
    self.libraryShelvesState = libraryShelvesState
    self.journalSnapshot = journalSnapshot
    self.progressSyncNotice = progressSyncNotice
    self.pendingRemoteSyncSummary = pendingRemoteSyncSummary
    self.sourceConnectivityBySource = sourceConnectivityBySource
    self.readerCompletionState = readerCompletionState
    self.readerListContext = readerListContext
    refreshSelectedIndex()
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    samePresentation(lhs, rhs)
      && lhs.progressByItemId == rhs.progressByItemId
      && lhs.journalSnapshot == rhs.journalSnapshot
      && lhs.pendingRemoteSyncSummary == rhs.pendingRemoteSyncSummary
  }

  // While covered, the library retains its derived presentation. The completion sheet
  // needs live journal entries, and any change to the actual presentation must pass.
  package func isReaderProgressUpdate(from previous: Self) -> Bool {
    activeReader != nil && hasSelectedItem && readerCompletionState == nil
      && Self.samePresentation(previous, self)
  }

  private static func samePresentation(_ lhs: Self, _ rhs: Self) -> Bool {
    lhs.topLevel == rhs.topLevel
      && lhs.sourceOrder == rhs.sourceOrder
      && lhs.lastConnectedSources == rhs.lastConnectedSources
      && lhs.selectedSource == rhs.selectedSource
      && lhs.selectedItemId.map(textKey) == rhs.selectedItemId.map(textKey)
      && lhs.activeReader == rhs.activeReader
      && lhs.selectedReaderOpenMode == rhs.selectedReaderOpenMode
      && lhs.isRemoteItemLocalStateKnown == rhs.isRemoteItemLocalStateKnown
      && lhs.isRemoteItemLocalStateRefreshing == rhs.isRemoteItemLocalStateRefreshing
      && lhs.libraryHasAllBadges == rhs.libraryHasAllBadges
      && lhs.hydratedSources == rhs.hydratedSources
      && lhs.themeMode == rhs.themeMode
      && (lhs.librariesIdentity === rhs.librariesIdentity || lhs.libraries == rhs.libraries)
      && (lhs.itemsIdentity === rhs.itemsIdentity || lhs.items == rhs.items)
      && lhs.selectedReaderItem == rhs.selectedReaderItem
      && lhs.libraryFiltersAside == rhs.libraryFiltersAside
      && lhs.suspendedFilters == rhs.suspendedFilters
      && lhs.libraryFiltersBySource == rhs.libraryFiltersBySource
      && lhs.librarySearchQueriesBySource.count == rhs.librarySearchQueriesBySource.count
      && lhs.librarySearchQueriesBySource.allSatisfy { key, value in
        rhs.librarySearchQueriesBySource[key].map { textEquals(value, $0) } == true
      }
      && lhs.librarySortsBySource == rhs.librarySortsBySource
      && lhs.librarySortReversedBySource == rhs.librarySortReversedBySource
      && lhs.libraryFilterPanelsBySource == rhs.libraryFilterPanelsBySource
      && lhs.libraryGridCellSizeDp == rhs.libraryGridCellSizeDp
      && lhs.libraryFadeReadItems == rhs.libraryFadeReadItems
      && lhs.librarySeriesUnreadFirst == rhs.librarySeriesUnreadFirst
      && lhs.libraryCoverAsPrinted == rhs.libraryCoverAsPrinted
      && lhs.downloadedRemoteItemIds == rhs.downloadedRemoteItemIds
      && lhs.locallyAvailableRemoteItemIds == rhs.locallyAvailableRemoteItemIds
      && lhs.remoteItemLocalStateItemIds == rhs.remoteItemLocalStateItemIds
      && lhs.remoteItemLocalAvailabilityScopeIds == rhs.remoteItemLocalAvailabilityScopeIds
      && lhs.remoteItemLocalStateKnownSourceLibraryScopeIds == rhs.remoteItemLocalStateKnownSourceLibraryScopeIds
      && lhs.downloadingRemoteItemIds == rhs.downloadingRemoteItemIds
      && lhs.comicReadingDirectionPreferences == rhs.comicReadingDirectionPreferences
      && lhs.comicReaderModePreferences == rhs.comicReaderModePreferences
      && lhs.connections == rhs.connections
      && lhs.selectedSeriesKeys.count == rhs.selectedSeriesKeys.count
      && lhs.selectedSeriesKeys.allSatisfy { key, value in
        rhs.selectedSeriesKeys[key].map { textEquals(value, $0) } == true
      }
      && lhs.sourceItems == rhs.sourceItems
      && lhs.selectedLibraryFilterFacets == rhs.selectedLibraryFilterFacets
      && lhs.selectedSourceLibraryTitlesById.count == rhs.selectedSourceLibraryTitlesById.count
      && lhs.selectedSourceLibraryTitlesById.allSatisfy { key, value in
        rhs.selectedSourceLibraryTitlesById[key].map { textEquals(value, $0) } == true
      }
      && lhs.displayProgressByItemId == rhs.displayProgressByItemId
      && lhs.displayRatingByItemId == rhs.displayRatingByItemId
      && lhs.displayPageCountByItemId == rhs.displayPageCountByItemId
      && lhs.displayReadingStatusByItemId == rhs.displayReadingStatusByItemId
      && lhs.remoteDownloadActionAvailability == rhs.remoteDownloadActionAvailability
      && lhs.visibleItems == rhs.visibleItems
      && textEquals(lhs.libraryBrowseContextKey, rhs.libraryBrowseContextKey)
      && lhs.coldStartOrderedItemIdsBySource.count == rhs.coldStartOrderedItemIdsBySource.count
      && lhs.coldStartOrderedItemIdsBySource.allSatisfy { key, ids in
        rhs.coldStartOrderedItemIdsBySource[key].map { ids.elementsEqual($0, by: textEquals) } == true
      }
      && lhs.libraryScrollToTopRequest == rhs.libraryScrollToTopRequest
      && lhs.libraryShelvesState == rhs.libraryShelvesState
      && lhs.progressSyncNotice == rhs.progressSyncNotice
      && lhs.sourceConnectivityBySource == rhs.sourceConnectivityBySource
      && lhs.readerCompletionState == rhs.readerCompletionState
      && lhs.readerListContext == rhs.readerListContext
  }

  public func hash(into hasher: inout Hasher) {
    hasher.combine(topLevel)
    hasher.combine(sourceOrder)
    hasher.combine(lastConnectedSources)
    hasher.combine(selectedSource)
    hasher.combine(selectedItemId.map(textKey))
    hasher.combine(activeReader)
    hasher.combine(selectedReaderOpenMode)
    hasher.combine(libraries)
    hasher.combine(items)
    hasher.combine(selectedReaderItem)
    hasher.combine(libraryFiltersAside)
    hasher.combine(suspendedFilters)
    hasher.combine(libraryFiltersBySource)
    hasher.combine(
      ModelOrderedMap(librarySearchQueriesBySource.map { ($0.key, textKey($0.value)) }))
    hasher.combine(librarySortsBySource)
    hasher.combine(librarySortReversedBySource)
    hasher.combine(libraryFilterPanelsBySource)
    hasher.combine(libraryGridCellSizeDp)
    hasher.combine(libraryFadeReadItems)
    hasher.combine(librarySeriesUnreadFirst)
    hasher.combine(libraryCoverAsPrinted)
    hasher.combine(progressByItemId)
    hasher.combine(downloadedRemoteItemIds)
    hasher.combine(locallyAvailableRemoteItemIds)
    hasher.combine(remoteItemLocalStateItemIds)
    hasher.combine(remoteItemLocalAvailabilityScopeIds)
    hasher.combine(remoteItemLocalStateKnownSourceLibraryScopeIds)
    hasher.combine(isRemoteItemLocalStateKnown)
    hasher.combine(isRemoteItemLocalStateRefreshing)
    hasher.combine(downloadingRemoteItemIds)
    hasher.combine(hydratedSources)
    hasher.combine(themeMode)
    hasher.combine(comicReadingDirectionPreferences)
    hasher.combine(comicReaderModePreferences)
    hasher.combine(connections)
    hasher.combine(seriesKeysForPresentation)
    hasher.combine(sourceItems)
    hasher.combine(selectedLibraryFilterFacets)
    hasher.combine(
      ModelStringMap(selectedSourceLibraryTitlesById.map { ($0.key, textKey($0.value)) }))
    hasher.combine(displayProgressByItemId)
    hasher.combine(displayRatingByItemId)
    hasher.combine(displayPageCountByItemId)
    hasher.combine(displayReadingStatusByItemId)
    hasher.combine(remoteDownloadActionAvailability)
    hasher.combine(libraryHasAllBadges)
    hasher.combine(visibleItems)
    hasher.combine(textKey(libraryBrowseContextKey))
    hasher.combine(
      ModelOrderedMap(coldStartOrderedItemIdsBySource.map { ($0.key, $0.value.map(textKey)) }))
    hasher.combine(libraryScrollToTopRequest)
    hasher.combine(libraryShelvesState)
    hasher.combine(journalSnapshot)
    hasher.combine(progressSyncNotice)
    hasher.combine(pendingRemoteSyncSummary)
    hasher.combine(sourceConnectivityBySource)
    hasher.combine(readerCompletionState)
    hasher.combine(readerListContext)
  }
}
