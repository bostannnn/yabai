import AppCore
import CoreCommon
import CoreDatabase
import CoreModel
import DataLocal
import FeatureDownloads
import FeatureLibrary
import FeatureLibraryShelves
import FeatureReaderComics
import FeatureReaderCore
import FeatureSettings
import Foundation
import Testing
@testable import DataRepository

let ownerCBZ = ReadableItem(
  id: "local:akira", sourceType: .LOCAL, libraryId: "local-imports", isLocalImport: true,
  title: "Imported Akira", format: .CBZ, pageCount: 12)

final class OwnerDocuments: LocalDocumentDataSource {
  let failure = CurrentValueFlow<CocoaError.Code?>(nil)
  let isHydratedFlow = CurrentValueFlow(true)
  let importedItemsFlow = CurrentValueFlow<[ReadableItem]>([])
  func getImportedItems() -> [ReadableItem] { importedItemsFlow.value }
  func `import`(url: URL) async throws -> ReadableItem? {
    if let code = failure.value { throw CocoaError(code) }
    guard url.pathExtension == "cbz" else { return nil }
    importedItemsFlow.set([ownerCBZ])
    return ownerCBZ
  }
  func removeById(itemId: String) async throws -> Bool {
    if let code = failure.value { throw CocoaError(code) }
    importedItemsFlow.set([])
    return true
  }
  func getPageCount(item: ReadableItem) -> Int { item.pageCount ?? 0 }
  func getDocumentUri(item: ReadableItem) -> URL? { URL(fileURLWithPath: "/imports/akira.cbz") }
}

final class OwnerPages: ComicPageSource, ComicPageSourceCacheController {
  let trims = CurrentValueFlow<[ReaderMemoryTrimRequest]>([])
  func getPages(item: ReadableItem) -> [ComicPageSpec] {
    (0..<(item.pageCount ?? 0)).map { .init(id: "page-\($0)", pageIndex: $0, contentDescription: "Page \($0 + 1)") }
  }
  func loadPageImage(item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority)
    async throws -> ComicPageLoadResult { .failure("Unused") }
  func clearSourcePageCache(sourceType: SourceType) {}
  let holdTrim = CurrentValueFlow(false)
  func trimReaderMemoryCaches(request: ReaderMemoryTrimRequest) async throws {
    trims.update { $0.append(request) }
    for try await held in holdTrim {
      try Task.checkCancellation()
      if !held { return }
    }
  }
  func clearReaderMemoryCaches() async throws { trims.update { $0.append(.ClearAll) } }
}

struct OwnerBrowse: LibraryBrowsePreferencesStore {
  let events: CurrentValueFlow<[String]>
  let store = CurrentValueFlow(LibraryBrowsePreferences(gridCellSizeDp: 160, fadeReadItems: true))
  var preferencesFlow: CurrentValueFlow<LibraryBrowsePreferences> {
    events.update { $0.append("browse") }
    return store
  }
  func setFilters(sourceType: SourceType, filters: LibraryFilterState) async throws {
    store.update { $0.filtersBySource[sourceType] = filters.isEmpty ? nil : filters }
  }
  func setSortMode(sourceType: SourceType, sortMode: LibrarySortMode, reversed: Bool) async throws {}
  func setFilterPanels(sourceType: SourceType, panels: [LibraryFilterPanel]) async throws {}
  func setGridCellSizeDp(gridCellSizeDp: Int) async throws {}
  func setSeriesUnreadFirst(_ unreadFirst: Bool) async throws {
    preferencesFlow.update { $0.seriesUnreadFirst = unreadFirst }
  }
  func setFadeReadItems(fadeReadItems: Bool) async throws {}
}

struct OwnerTheme: SettingsPreferencesStore {
  let events: CurrentValueFlow<[String]>
  let store = CurrentValueFlow(SettingsPreferences())
  var preferencesFlow: CurrentValueFlow<SettingsPreferences> {
    events.update { $0.append("settings") }
    return store
  }
  func setThemeMode(_ themeMode: ThemeMode) async throws { store.set(.init(themeMode: themeMode)) }
}

final class OwnerProbe: RemoteSourceHealthCheck {
  let events: CurrentValueFlow<[String]>
  let sourceType = SourceType.KAVITA
  let gate = ReaderTestGate()
  let calls = CurrentValueFlow(0)
  let failure = CurrentValueFlow<URLError.Code?>(nil)
  let budget = CurrentValueFlow(true)
  let session: CurrentValueFlow<FixtureSession?>
  init(_ events: CurrentValueFlow<[String]>, session: CurrentValueFlow<FixtureSession?>) {
    self.events = events
    self.session = session
  }
  func consumeStartupProbeBudget() -> Bool {
    events.update { $0.append("probe") }
    return budget.value
  }
  func beginCheck() -> RemoteSourceProbe<RemoteSourceHealthCheckResult> {
    guard session.value != nil else { return .immediate(.notConfigured) }
    return .pending { [self] in
      calls.update { $0 += 1 }
      try await gate.wait()
      if let code = failure.value { throw URLError(code, userInfo: [NSLocalizedDescriptionKey: "Probe interrupted"]) }
      return .online
    }
  }
}

struct OwnerNetwork: AppNetworkConnectivityMonitor, RemoteServerAddressPreference {
  let current = CurrentValueFlow(AppNetworkState(isAvailable: false))
  var networkStateFlow: ModelFlow<AppNetworkState> { current.flow }
  func preferPrimaryAddresses() async throws {}
}

final class OwnerGrid: LibraryGridPager, ColdStartLibraryOrderStore, ColdStartCatalogSeeder {
  let events: CurrentValueFlow<[String]>
  let base: RecordingLibraryGridPager
  let restores: [String]
  let seed = CurrentValueFlow<[String]>([])
  init(_ events: CurrentValueFlow<[String]>, restores: [String]) throws {
    self.events = events
    self.restores = restores
    base = try RecordingLibraryGridPager()
  }
  func save(sourceType: SourceType, orderedItemIds: [String]) {}
  func restore(sourceType: SourceType) -> [String] {
    events.update { $0.append("restore") }
    return restores
  }
  func seedItemsByIds(sourceType: SourceType, orderedItemIds: [String]) async throws {
    seed.set(orderedItemIds)
  }
  func gridRootsPagingData(source: SourceType, sortMode: LibrarySortMode, filters: LibraryFilterState)
    -> LibraryGridRootsPaging {
    base.gridRootsPagingData(source: source, sortMode: sortMode, filters: filters)
  }
  func alphabetSections(source: SourceType, sortMode: LibrarySortMode) -> ModelFlow<[LibraryAlphabetSection]> {
    base.alphabetSections(source: source, sortMode: sortMode)
  }
  func orderedGridRootIds(source: SourceType, sortMode: LibrarySortMode, limit: Int) async throws -> [String] {
    try await base.orderedGridRootIds(source: source, sortMode: sortMode, limit: limit)
  }
  func rebuildGridRootsIfEmpty() async throws { events.update { $0.append("grid") } }
}

struct OwnerScheduler: DownloadWorkScheduler {
  let scheduled = CurrentValueFlow<[String]>([])
  func scheduleEntry(entryId: String) { scheduled.update { $0.append(entryId) } }
  func cancelEntry(entryId: String) {}
}

struct OwnerJournal: JournalRepository {
  let writes = CurrentValueFlow(JournalSnapshot())
  let fullRequests = CurrentValueFlow(0)
  let full = CurrentValueFlow(JournalSnapshot())
  let cancelWrites = CurrentValueFlow(false)
  let failedProgressIds = CurrentValueFlow<ModelStringSet>([])
  let pauseUnread = CurrentValueFlow(false)
  func takeBackFinishesSince(itemId: String, sinceEpochMillis: Int64) async throws {
    if pauseUnread.value {
      firstSave.open()
      try await releaseSave.wait()
    }
  }
  let attempts = CurrentValueFlow(0)
  func observeSnapshot() -> ModelFlow<JournalSnapshot> { writes.flow }
  func observeSnapshotForCatalog(catalogItems: ModelFlow<[ReadableItem]>) -> ModelFlow<JournalSnapshot> {
    fullRequests.update { $0 += 1 }
    return full.flow
  }
  func recordReaderProgress(input: JournalProgressInput) async throws {
    attempts.update { $0 += 1 }
    if cancelWrites.value { throw URLError(.cancelled) }
    if failedProgressIds.value.contains(input.item.id) { throw CocoaError(.fileWriteUnknown) }
  }
  func saveJournalEntry(item: ReadableItem, rating: Int?, reviewText: String) async throws {}
  let firstSave = ReaderTestGate()
  let releaseSave = ReaderTestGate()
  let savedText = CurrentValueFlow<String?>(nil)
  func saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) async throws {
    if reviewText == "first" {
      firstSave.open()
      try await releaseSave.wait()
    }
    savedText.set(reviewText)
  }
  func deleteItemJournal(itemId: String) async throws { savedText.set(nil) }
}

struct OwnerShelves: LibraryShelvesInputResolver {
  let sessions: any ReaderSessionStore
  let inputs = CurrentValueFlow<[Bool]>([])
  func resolve(state: AppUiState) async throws -> LibraryShelvesInput? {
    let hasProgress = !sessions.progressByItemIdFlow.value.isEmpty
    inputs.update { $0.append(hasProgress) }
    guard hasProgress else { return nil }
    return .init(selectedSource: .KAVITA, items: [akiraIssue(1), akiraIssue(2)],
                 progressByItemId: [akiraIssue(1).id: continuing()])
  }
}
