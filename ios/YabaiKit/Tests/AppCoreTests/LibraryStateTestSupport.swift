import CoreModel
import DataLocal
import FeatureDownloads
import FeatureLibrary
import FeatureLibraryShelves
import FeatureReaderCore
import FeatureSettings
import Foundation
import Synchronization
import Testing

@testable import AppCore
@testable import CoreCommon
@testable import DataRepository

let comicsID = SourceType.KAVITA.remoteLibraryId("k-comics")
let comicsLibrary = Library(
  id: comicsID, sourceType: .KAVITA, title: "Comics", remoteId: "k-comics", contentType: .COMICS)
let booksLibrary = Library(
  id: SourceType.GRIMMORY.remoteLibraryId("g-books"), sourceType: .GRIMMORY, title: "Books",
  remoteId: "g-books", contentType: .BOOKS)
let grimmoryBook = ReadableItem(
  id: "grimmory:book:1", sourceType: .GRIMMORY, libraryId: booksLibrary.id, remoteId: "1",
  title: "Grimmory Book", format: .EPUB)
let importedBook = ReadableItem(
  id: "local:book", sourceType: .LOCAL, libraryId: "local-imports", isLocalImport: true,
  title: "The Salt Orchard", format: .EPUB)

func libraryBook(
  _ id: String = "book-1", _ title: String = "Sample Item", _ format: FormatType = .EPUB
) -> ReadableItem {
  ReadableItem(
    id: id, sourceType: .KAVITA, libraryId: comicsID, remoteId: id, title: title, format: format)
}
func libraryIssue(_ key: String = "series-new", id: String = "issue-1") -> ReadableItem {
  ReadableItem(
    id: id, sourceType: .KAVITA, libraryId: comicsID, remoteId: id, remoteFileType: key,
    title: "Akira 1", format: .CBZ,
    comicMetadata: .init(series: "Akira", issueTitle: "Issue 1"))
}
func containerID(_ issue: ReadableItem) throws -> String {
  try seriesContainerId(sourceType: issue.sourceType, seriesKey: #require(issue.seriesGroupKey()))
}
func continuing(_ fraction: Float = 0.35, _ time: Int64 = 25) -> ItemProgressSummary {
  .init(label: "Continue", fraction: fraction, lastReadAtEpochMillis: time)
}
@MainActor func libraryWait(_ predicate: () -> Bool) async throws {
  let deadline = ContinuousClock.now + .seconds(5)
  while !predicate() {
    if ContinuousClock.now >= deadline { throw PersistenceTestError.timeout }
    try await Task.sleep(for: .milliseconds(1))
  }
}

struct LibraryTestCatalog: LibraryRepository, ReadableItemRepository, RemoteCatalogReadiness,
  SettingsPreferencesStore
{
  let libraries: CurrentValueFlow<[Library]>
  let items: CurrentValueFlow<[ReadableItem]>
  let isHydratedFlow = RepositoryStateFlow(true)
  let preferencesFlow = CurrentValueFlow(SettingsPreferences())
  init(_ books: [ReadableItem], _ libraries: [Library] = []) {
    self.libraries = CurrentValueFlow(libraries)
    items = CurrentValueFlow(books)
  }
  func getLibraries() -> [Library] { libraries.value }
  func getItems() -> [ReadableItem] { items.value }
  func observeLibraries() -> ModelFlow<[Library]> { libraries.flow }
  func observeItems() -> ModelFlow<[ReadableItem]> { items.flow }
  func setThemeMode(_ themeMode: ThemeMode) async throws {
    preferencesFlow.set(.init(themeMode: themeMode))
  }
}

final class LibraryTestDocuments: LocalDocumentDataSource, LocalDocumentHydrator {
  func hydrate() async throws { isHydratedFlow.set(true) }
  let isHydratedFlow = CurrentValueFlow(true)
  let importedItemsFlow = CurrentValueFlow<[ReadableItem]>([])
  let importedURL = Mutex<URL?>(nil)
  func getImportedItems() -> [ReadableItem] { importedItemsFlow.value }
  func `import`(url: URL) async throws -> ReadableItem? {
    importedURL.withLock { $0 = url }
    importedItemsFlow.set([importedBook])
    return importedBook
  }
  func removeById(itemId: String) async throws -> Bool {
    guard getImportedItems().contains(where: { textEquals($0.id, itemId) }) else { return false }
    importedItemsFlow.update { $0.removeAll { textEquals($0.id, itemId) } }
    return true
  }
  func getPageCount(item: ReadableItem) -> Int { 0 }
  func getDocumentUri(item: ReadableItem) -> URL? { nil }
}

final class LibraryTestDownloads: RemoteItemDownloadDataSource {
  let sourceType: SourceType
  let stored: Mutex<ModelStringSet>
  let calls = Mutex(0)
  let deleted = Mutex<[String]>([])
  let refuseRemoval = Mutex(false)
  let throwOnRemoval = Mutex(false)
  let holdDeletionUntilLookup = Mutex<ReaderTestGate?>(nil)
  let fail = Mutex(false)
  let gate = ReaderTestGate()
  let started = ReaderTestGate()
  init(_ ids: ModelStringSet = [], source: SourceType = .KAVITA, paused: Bool = false) {
    stored = Mutex(ids)
    sourceType = source
    if !paused { gate.open() }
  }
  func storedDocumentUri(item: ReadableItem) -> URL? {
    defer { holdDeletionUntilLookup.withLock { $0 }?.open() }
    return stored.withLock { $0.contains(item.id) } ? URL(fileURLWithPath: "/downloads/" + item.id) : nil
  }
  let downloads = CurrentValueFlow<[String]?>(nil)
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? {
    guard downloads.value != nil else { return nil }
    downloads.update { $0?.append(item.id) }
    _ = stored.withLock { $0.insert(item.id) }
    return storedDocumentUri(item: item)
  }
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet {
    calls.withLock { $0 += 1 }
    if fail.withLock({ $0 }) { throw PersistenceTestError.expected }
    let result = stored.withLock { ids in ModelStringSet(items.map(\.id).filter(ids.contains)) }
    started.open()
    try await gate.wait()
    return result
  }
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool {
    deleted.withLock { $0.append(item.id) }
    if let gate = holdDeletionUntilLookup.withLock({ $0 }) { try await libraryWait { gate.opened.value } }
    if throwOnRemoval.withLock({ $0 }) { throw PersistenceTestError.expected }
    guard !refuseRemoval.withLock({ $0 }) else { return false }
    stored.withLock { $0.remove(item.id) }
    return true
  }
}

@MainActor final class LibraryStateDriver {
  let scope = TaskScope()
  let coordinator: AppLibraryStateRecomputeCoordinator
  var state: AppUiState
  var published: [AppUiState] = []
  let recompute: Bool
  init(
    _ base: AppUiState, recompute: Bool = true, resolver: (any LibraryShelvesInputResolver)? = nil
  ) throws {
    self.recompute = recompute
    coordinator = AppLibraryStateRecomputeCoordinator(
      libraryDerivedStateComputer: .init(),
      libraryShelvesStateComputer: .init(seriesContinuationResolver: .init()),
      shelvesInputResolver: resolver)
    state = recompute ? try coordinator.initialize(baseState: base) : base
  }
  var publish: LibraryStatePublisher {
    { [self] value in
      state = value
      published.append(value)
    }
  }
  var update: AppUiStateUpdater {
    { [self] transform in
      if !recompute {
        publish(transform(state))
        return
      }
      do {
        try coordinator.updateState(
          currentState: state, transform: transform, scope: scope, publishState: publish)
      } catch { Issue.record(error) }
    }
  }
  func change(_ edit: (inout AppUiState) -> Void) throws {
    try coordinator.updateState(
      currentState: state,
      transform: { old in
        var next = old
        edit(&next)
        return next
      }, scope: scope, publishState: publish)
  }
  func drain() async throws { try await drainReaderScope(scope) }
}

@MainActor final class LibraryCatalogHarness {
  let catalog: LibraryTestCatalog
  let documents = LibraryTestDocuments()
  let reader: ReaderPersistenceHarness
  let downloads: LibraryTestDownloads
  let assembler: AppLibraryStateAssembler
  let snapshots: ObserveAppCatalogSnapshotsUseCase
  let coordinator: AppCatalogStateCoordinator
  let scope = TaskScope()
  init(
    _ items: [ReadableItem], libraries: [Library] = [], stored: ModelStringSet = [],
    paused: Bool = false,
    cache: any RemoteItemLocalStateCache = EmptyRemoteItemLocalStateCache(),
    source: SourceType = .KAVITA
  ) throws {
    catalog = LibraryTestCatalog(items, libraries)
    reader = try ReaderPersistenceHarness()
    downloads = LibraryTestDownloads(stored, source: source, paused: paused)
    assembler = AppLibraryStateAssembler(
      localDocumentRepository: documents, remoteDownloadDataSources: [downloads],
      remoteItemLocalStateCache: cache)
    snapshots = ObserveAppCatalogSnapshotsUseCase(
      settingsPreferencesStore: catalog, libraryRepository: catalog,
      readableItemRepository: catalog,
      remoteCatalogReadiness: catalog, localDocumentRepository: documents,
      readerSessionStore: reader.store, libraryStateAssembler: assembler)
    coordinator = AppCatalogStateCoordinator(
      libraryRepository: catalog, readableItemRepository: catalog,
      localDocumentRepository: documents,
      libraryStateAssembler: assembler, observeAppCatalogSnapshotsUseCase: snapshots,
      readerSessionStore: reader.store,
      remoteCoverController: coverController(TestCoverSource(), scope))
  }
  func observe(_ driver: LibraryStateDriver) async throws -> AppUiState {
    coordinator.observeCatalog(
      scope: scope, stateProvider: { driver.state }, updateState: driver.update)
    try await libraryWait { self.downloads.started.opened.value && !driver.published.isEmpty }
    return try #require(driver.published.first)
  }
  func refresh(_ driver: LibraryStateDriver, shown: AppUiState? = nil) {
    coordinator.refreshDownloadedRemoteItemIdsAsync(
      scope: driver.scope, stateProvider: { shown ?? driver.state },
      updateState: driver.update, items: driver.state.items)
  }
}
