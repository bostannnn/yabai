@testable import AppCore
import CoreModel
import FeatureDownloads
import FeatureLibrary
import FeatureNavigation
import FeatureReaderCore
import Foundation
import Testing

@MainActor struct AppStartupLibraryStateTest {
  private let graph = AppViewModelTestSupport()
  private let book = sampleItem(id: "book-1", title: "Cached Local Book", format: .EPUB)

  @Test("cached kavita catalog appears before startup hydration completes")
  func cachedCatalog() throws {
    defer { graph.clearViewModel() }
    let item = sampleItem(id: "book-1", format: .CBZ).copy { $0.pageCount = 10 }
    let model = try graph.createViewModel(
      sampleItems: [item],
      readerSessionStore: .init(initialProgress: [
        item.id: .init(itemId: item.id, locatorType: .PAGE, page: 3, updatedAtEpochMillis: 100)
      ]),
      remoteCatalogReadiness: .init(initialHydrated: false, hydrateOnBootstrap: false),
      readableItemRepository: .init(items: [item]))
    let state = model.uiState
    #expect(!state.isSelectedSourceHydrated)
    #expect(state.visibleItems.count == 1)
    #expect(state.libraryShelvesState.continueReading.only?.item.id == item.id)
    #expect(state.libraryShelvesState.hasContent)
    #expect(!state.libraryShelvesState.isLoading)
  }

  private func start(
    cached: ReadableItem, uncached: ReadableItem? = nil, scan: any RemoteItemDownloadDataSource,
    readiness: FakeRemoteCatalogReadiness = .init()
  ) throws -> AppViewModel {
    let cache = InMemoryRemoteItemLocalStateCache()
    cache.store(items: [cached], state: .init(
      downloadedItemIds: [cached.id], locallyAvailableItemIds: [cached.id]))
    let filters = LibraryFilterState(libraries: uncached.map { [$0.libraryId] } ?? [], fileLocations: [.LOCAL])
    return try graph.createViewModel(
      sampleItems: [cached] + (uncached.map { [$0] } ?? []),
      sourceNavigationPreferencesStore: FakeSourceNavigationPreferencesStore(
        initialPreferences: .init(sourceOrder: [.KAVITA])),
      libraryBrowsePreferencesStore: FakeLibraryBrowsePreferencesStore(
        initialPreferences: .init(filtersBySource: [.KAVITA: filters])),
      remoteDownloadDataSources: [scan], remoteCatalogReadiness: readiness, remoteItemLocalStateCache: cache)
  }

  @Test("stale cached local availability shows local filter results immediately on startup")
  func staleAvailability() throws {
    defer { graph.clearViewModel() }
    let scan = BlockingStoredDocumentScanDataSource(freshStoredItemIds: [])
    defer { scan.release() }
    let model = try start(cached: book, scan: scan)
    let state = model.uiState
    #expect(state.isRemoteItemLocalStateKnown)
    #expect(!state.isSelectedLibraryLocalAvailabilityPending)
    #expect(state.visibleItems.map(\.id) == [book.id])
  }

  @Test("partial cached local availability keeps uncached selected library pending on startup")
  func partialAvailability() throws {
    defer { graph.clearViewModel() }
    let cached = sampleItem(id: "cached-book", title: "Cached Local Book", format: .EPUB).copy {
      $0.libraryId = SourceType.KAVITA.remoteLibraryId("cached-library")
    }
    let uncached = sampleItem(id: "uncached-book", title: "Uncached Book", format: .EPUB).copy {
      $0.libraryId = SourceType.KAVITA.remoteLibraryId("uncached-library")
    }
    let scan = BlockingStoredDocumentScanDataSource(freshStoredItemIds: [cached.id, uncached.id])
    defer { scan.release() }
    let model = try start(cached: cached, uncached: uncached, scan: scan)
    let state = model.uiState
    #expect(!state.isRemoteItemLocalStateKnown)
    #expect(state.isSelectedLibraryLocalAvailabilityPending)
    #expect(state.visibleItems.isEmpty)
  }

  @Test("failed startup availability refresh keeps stale local filter results")
  func failedRefresh() async throws {
    defer { graph.clearViewModel() }
    let scan = FailingStoredDocumentScanDataSource()
    let model = try start(cached: book, scan: scan, readiness: .init(initialHydrated: false))
    // The download snapshot can finish a scan before the first catalog replay starts its own.
    try await waitForUiState {
      model.uiState.isSelectedSourceHydrated && scan.failed.value && !model.uiState.isRemoteItemLocalStateRefreshing
    }
    let state = model.uiState
    #expect(state.isRemoteItemLocalStateKnown)
    #expect(!state.isRemoteItemLocalStateRefreshing)
    #expect(!state.isSelectedLibraryLocalAvailabilityPending)
    #expect(state.visibleItems.map(\.id) == [book.id])
  }
}

private struct BlockingStoredDocumentScanDataSource: RemoteItemDownloadDataSource {
  let sourceType = SourceType.KAVITA
  let freshStoredItemIds: ModelStringSet
  private let gate = TestGate()
  func release() { gate.open() }
  func storedDocumentUri(item: ReadableItem) -> URL? { nil }
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? { nil }
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet {
    try await gate.wait()
    return freshStoredItemIds
  }
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool { false }
}

private struct FailingStoredDocumentScanDataSource: RemoteItemDownloadDataSource {
  let sourceType = SourceType.KAVITA
  let failed = CurrentValueFlow(false)
  func storedDocumentUri(item: ReadableItem) -> URL? { nil }
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? { nil }
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet {
    failed.set(true)
    throw TestFailure("Unable to scan local availability.")
  }
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool { false }
}
