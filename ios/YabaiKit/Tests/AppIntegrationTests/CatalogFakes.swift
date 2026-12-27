import AppCore
import CoreCommon
import CoreDatabase
import CoreModel
import DataLocal
import FeatureLibrary
import FeatureNavigation
import FeatureSettings
import Foundation
import Synchronization
@testable import DataRepository

struct FakeLibraryRepository: LibraryRepository {
  private let state: CurrentValueFlow<[Library]>
  init(libraries: [Library] = []) { state = .init(libraries) }
  func getLibraries() -> [Library] { state.value }
  func observeLibraries() -> ModelFlow<[Library]> { state.flow }
  func emitLibraries(_ libraries: [Library]) { state.set(libraries) }
}

struct FakeReadableItemRepository: ReadableItemRepository, ReadableItemLookup {
  private let state: CurrentValueFlow<[ReadableItem]>
  init(items: [ReadableItem] = []) { state = .init(items) }
  func getItems() -> [ReadableItem] { state.value }
  func observeItems() -> ModelFlow<[ReadableItem]> { state.flow }
  func emitItems(_ items: [ReadableItem]) { state.set(items) }
  func getItemById(itemId: String) async throws -> ReadableItem? {
    getItems().first { textEquals($0.id, itemId) }
  }
  func getItemsByIds(itemIds: [String]) async throws -> [ReadableItem] {
    let ids = ModelStringSet(itemIds)
    return getItems().filter { ids.contains($0.id) }
  }
  // Kotlin's resolvers apply the series key to this full candidate set.
  func getSeriesMemberItems(item: ReadableItem) async throws -> [ReadableItem] { getItems() }
  func getMemberItemsForRoots(source: SourceType, rootIds: [String]) async throws -> [ReadableItem] {
    getItems().filter { $0.sourceType == source }
  }
}

struct FakeRemoteCatalogReadiness: RemoteCatalogReadiness, RemoteCatalogHydrator {
  let isHydratedFlow: RepositoryStateFlow<Bool>
  private let hydrateOnBootstrap: Bool
  init(initialHydrated: Bool = true, hydrateOnBootstrap: Bool = true) {
    isHydratedFlow = .init(initialHydrated)
    self.hydrateOnBootstrap = hydrateOnBootstrap
  }
  func hydrate() async throws { if hydrateOnBootstrap { emit(true) } }
  func emit(_ hydrated: Bool) { isHydratedFlow.set(hydrated) }
}

final class FakeLocalDocumentRepository: LocalDocumentDataSource, LocalDocumentHydrator {
  let isHydratedFlow = CurrentValueFlow(true)
  let importedItemsFlow: CurrentValueFlow<[ReadableItem]>
  private let importResult: ReadableItem?
  private let expectedImportUri: URL?
  // Kotlin shares the mutable collections but each repository publishes its own snapshots.
  final class Storage: Sendable {
    fileprivate let items: Mutex<[ReadableItem]>
    fileprivate let counts: Mutex<ModelStringMap<Int>>
    fileprivate let urls: Mutex<ModelStringMap<URL>>
    init(importedItems: [ReadableItem] = [], pageCounts: ModelStringMap<Int> = [:],
         importedDocumentUris: ModelStringMap<URL> = [:]) {
      items = Mutex(importedItems)
      counts = Mutex(pageCounts)
      urls = Mutex(importedDocumentUris)
    }
  }
  private let storage: Storage
  var pageCounts: ModelStringMap<Int> {
    get { storage.counts.withLock { $0 } }
    set { storage.counts.withLock { $0 = newValue } }
  }
  var importedDocumentUris: ModelStringMap<URL> {
    get { storage.urls.withLock { $0 } }
    set { storage.urls.withLock { $0 = newValue } }
  }

  convenience init(importResult: ReadableItem? = nil, importedItems: [ReadableItem] = [],
                   pageCounts: ModelStringMap<Int> = [:], importedDocumentUris: ModelStringMap<URL> = [:],
                   expectedImportUri: URL? = nil) {
    self.init(importResult: importResult, storage: .init(importedItems: importedItems, pageCounts: pageCounts,
              importedDocumentUris: importedDocumentUris), expectedImportUri: expectedImportUri)
  }
  init(importResult: ReadableItem? = nil, storage: Storage, expectedImportUri: URL? = nil) {
    self.importResult = importResult
    self.expectedImportUri = expectedImportUri
    self.storage = storage
    importedItemsFlow = .init(storage.items.withLock { $0 })
  }
  func hydrate() async throws {}
  func getImportedItems() -> [ReadableItem] { storage.items.withLock { $0 } }
  func `import`(url: URL) async throws -> ReadableItem? {
    if let expectedImportUri, !textEquals(url.absoluteString, expectedImportUri.absoluteString) { return nil }
    guard let item = importResult else { return nil }
    storage.items.withLock { items in
      items.removeAll { textEquals($0.id, item.id) }
      items.append(item)
      storage.urls.withLock { $0[item.id] = url }
      importedItemsFlow.set(items)
    }
    return item
  }
  func removeById(itemId: String) async throws -> Bool {
    storage.items.withLock { items in
      guard items.contains(where: { textEquals($0.id, itemId) }) else { return false }
      items.removeAll { textEquals($0.id, itemId) }
      storage.counts.withLock { $0[itemId] = nil }
      storage.urls.withLock { $0[itemId] = nil }
      importedItemsFlow.set(items)
      return true
    }
  }
  func getPageCount(item: ReadableItem) -> Int { pageCounts[item.id] ?? 0 }
  func getDocumentUri(item: ReadableItem) -> URL? { importedDocumentUris[item.id] }
}

struct FakeAppActiveRouteStore: AppActiveRouteStore {
  private let saved: CurrentValueFlow<AppActiveRouteSnapshot?>
  init(initialSnapshot: AppActiveRouteSnapshot? = nil) { saved = .init(initialSnapshot) }
  var snapshot: AppActiveRouteSnapshot? { saved.value }
  func restore() -> AppActiveRouteSnapshot? { snapshot }
  func save(snapshot: AppActiveRouteSnapshot) { saved.set(snapshot) }
}

struct FakeSourceNavigationPreferencesStore: SourceNavigationPreferencesStore {
  let preferencesFlow: CurrentValueFlow<SourceNavigationPreferences>
  init(initialPreferences: SourceNavigationPreferences = .init()) { preferencesFlow = .init(initialPreferences) }
  func setSourceOrder(sourceOrder: [SourceType]) async throws { preferencesFlow.set(.init(sourceOrder: sourceOrder)) }
}

struct FakeSettingsPreferencesStore: SettingsPreferencesStore {
  let preferencesFlow: CurrentValueFlow<SettingsPreferences>
  init(initialPreferences: SettingsPreferences = .init()) { preferencesFlow = .init(initialPreferences) }
  func setThemeMode(_ themeMode: ThemeMode) async throws { preferencesFlow.set(.init(themeMode: themeMode)) }
}

struct FakeLibraryBrowsePreferencesStore: LibraryBrowsePreferencesStore {
  let preferencesFlow: CurrentValueFlow<LibraryBrowsePreferences>
  init(initialPreferences: LibraryBrowsePreferences = .init()) { preferencesFlow = .init(initialPreferences) }
  func setFilters(sourceType: SourceType, filters: LibraryFilterState) async throws {
    preferencesFlow.update { $0.filtersBySource[sourceType] = filters.isEmpty ? nil : filters }
  }
  func setSortMode(sourceType: SourceType, sortMode: LibrarySortMode, reversed: Bool) async throws {
    preferencesFlow.update {
      $0.sortsBySource[sourceType] = sortMode == defaultLibrarySortMode ? nil : sortMode
      $0.sortReversedBySource[sourceType] = reversed ? true : nil
    }
  }
  func setFilterPanels(sourceType: SourceType, panels: [LibraryFilterPanel]) async throws {
    let resolved = resolveLibraryFilterPanels(sourceType: sourceType, preferredPanels: panels)
    preferencesFlow.update {
      $0.filterPanelsBySource[sourceType] = resolved == defaultVisibleLibraryFilterPanels(sourceType) ? nil : resolved
    }
  }
  func setGridCellSizeDp(gridCellSizeDp: Int) async throws {
    preferencesFlow.update { $0.gridCellSizeDp = sanitizeLibraryGridCellSizeDp(value: gridCellSizeDp) }
  }
  func setSeriesUnreadFirst(_ unreadFirst: Bool) async throws {
    preferencesFlow.update { $0.seriesUnreadFirst = unreadFirst }
  }
  func setFadeReadItems(fadeReadItems: Bool) async throws { preferencesFlow.update { $0.fadeReadItems = fadeReadItems } }
}

struct EmptyGrid: LibraryGridPager, ColdStartLibraryOrderStore, ColdStartCatalogSeeder {
  private let repository: DatabaseRemoteCatalogRepository
  init() throws {
    repository = .init(remoteCatalogDao: RemoteCatalogDao(database: try UnifiedReaderDatabaseFactory.inMemory()))
  }
  func gridRootsPagingData(source: SourceType, sortMode: LibrarySortMode, filters: LibraryFilterState)
    -> LibraryGridRootsPaging {
    repository.gridRootsPagingData(source: source, sortMode: sortMode, filters: filters)
  }
  func alphabetSections(source: SourceType, sortMode: LibrarySortMode) -> ModelFlow<[LibraryAlphabetSection]> {
    CurrentValueFlow<[LibraryAlphabetSection]>([]).flow
  }
  func orderedGridRootIds(source: SourceType, sortMode: LibrarySortMode, limit: Int) async throws -> [String] { [] }
  func rebuildGridRootsIfEmpty() async throws {}
  func save(sourceType: SourceType, orderedItemIds: [String]) {}
  func restore(sourceType: SourceType) -> [String] { [] }
  func seedItemsByIds(sourceType: SourceType, orderedItemIds: [String]) async throws {}
}

struct NoStartupTasks: AppStartupTasks {
  func initialize() async throws {}
}

struct NoAddressPreference: RemoteServerAddressPreference {
  func preferPrimaryAddresses() async throws {}
}
