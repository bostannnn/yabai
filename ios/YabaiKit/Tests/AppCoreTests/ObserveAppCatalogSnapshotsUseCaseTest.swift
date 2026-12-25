import CoreCommon
import CoreModel
import FeatureReaderCore
import Foundation
import PreferencesTestSupport
import Testing

@testable import AppCore

@MainActor struct ObserveAppCatalogSnapshotsUseCaseTest {
  private let book = libraryBook("epub-1")
  private func stored(_ items: [ReadableItem], known: Bool = true) -> RemoteItemLocalState {
    let ids = ModelStringSet(items.map(\.id))
    return .init(
      downloadedItemIds: ids, locallyAvailableItemIds: ids,
      knownSourceLibraryScopeIds: known ? items.remoteItemLocalStateSourceLibraryScopeIds() : [])
  }
  @Test("observed snapshot includes cached remote local state without scanning downloads")
  func observedSnapshotIncludesCachedRemoteLocalStateWithoutScanningDownloads() async throws {
    let cache = InMemoryRemoteItemLocalStateCache()
    cache.store(items: [book], state: stored([book], known: false))
    let h = try LibraryCatalogHarness([book], cache: cache, source: .GRIMMORY)
    defer { h.scope.cancel() }
    let value = try await h.snapshots.observe(scope: h.scope).first { @Sendable _ in true }
    let snapshot = try #require(value)
    #expect(snapshot.downloadedRemoteItemIds == [book.id])
    #expect(snapshot.locallyAvailableRemoteItemIds == [book.id])
    #expect(snapshot.includesRemoteItemLocalState)
    #expect(h.downloads.calls.withLock { $0 } == 0)
  }
  @Test("cached remote local state is scoped to source library and filtered to current ids")
  func cachedRemoteLocalStateIsScopedToSourceLibraryAndFilteredToCurrentIds() {
    var other = book
    other.id = "epub-other-library"
    other.libraryId = SourceType.KAVITA.remoteLibraryId("other-library")
    var another = book
    another.id = "grimmory-1"
    another.sourceType = .GRIMMORY
    another.libraryId = SourceType.GRIMMORY.remoteLibraryId("k-comics")
    let cache = InMemoryRemoteItemLocalStateCache()
    cache.store(items: [book], state: stored([book], known: false))
    #expect(cache.load(items: [book, other, another]) == stored([book]))
    #expect(cache.load(items: [other]) == nil)
    #expect(cache.load(items: [another]) == nil)
    var next = book
    next.id = "epub-2"
    #expect(
      cache.load(items: [next])
        == RemoteItemLocalState(
          downloadedItemIds: [], locallyAvailableItemIds: [],
          knownSourceLibraryScopeIds: [book.remoteItemLocalStateSourceLibraryScopeId()]))
  }
  @Test("shared preferences cache persists source library entries independently")
  func sharedPreferencesCachePersistsSourceLibraryEntriesIndependently() {
    let suffix = UUID().uuidString
    var first = libraryBook("epub-" + suffix)
    first.libraryId = SourceType.KAVITA.remoteLibraryId("k-comics-" + suffix)
    var second = libraryBook("pdf-" + suffix, "Sample Item", .PDF)
    second.libraryId = SourceType.KAVITA.remoteLibraryId("k-books-" + suffix)
    let suite = temporarySuiteName()
    let prefs = UserDefaultsStartupPreferences(suiteName: suite)
    defer { removeTemporarySuite(suite) }
    let combined = stored([first, second])
    SharedPreferencesRemoteItemLocalStateCache(preferences: prefs).store(
      items: [first, second], state: combined)
    let cache = SharedPreferencesRemoteItemLocalStateCache(preferences: prefs)
    #expect(cache.load(items: [first]) == stored([first]))
    #expect(cache.load(items: [second]) == stored([second]))
    #expect(cache.load(items: [first, second]) == combined)
  }
  @Test("fresh remote local availability scan updates cache")
  func freshRemoteLocalAvailabilityScanUpdatesCache() async throws {
    let cache = InMemoryRemoteItemLocalStateCache()
    let h = try LibraryCatalogHarness([book], stored: [book.id], cache: cache)
    let fresh = try await h.assembler.loadRemoteItemLocalState(items: [book])
    #expect(fresh == stored([book]))
    #expect(cache.load(items: [book]) == fresh)
  }
  @Test("late reader hydration restores progress without another catalog change")
  func lateReaderHydrationRestoresProgress() async throws {
    let h = try LibraryCatalogHarness([book])
    let driver = try LibraryStateDriver(.init(), recompute: false)
    defer { h.scope.cancel(); driver.scope.cancel() }
    let store = h.reader.store
    store.isHydratedFlow.set(false)
    let initial = try await h.observe(driver)
    #expect(initial.progressByItemId.isEmpty)
    store.progressByItemIdFlow.set([
      book.id: .init(itemId: book.id, locatorType: .PERCENT, percent: 0.25, syncState: .CLEAN)
    ])
    store.isHydratedFlow.set(true)
    try await libraryWait { driver.state.progressByItemId[book.id]?.fraction == 0.25 }
    #expect(driver.state.items.map(\.id) == [book.id])
  }


  @Test("A catalog published before reader hydration picks up restored progress")
  func readerHydratesAfterCatalog() async throws {
    let book = libraryBook("pdf-1", "Field Notes", .PDF)
    let h = try LibraryCatalogHarness([book], source: .GRIMMORY)
    defer { h.scope.cancel() }
    h.reader.store.isHydratedFlow.set(false)
    var iterator = h.snapshots.observe(scope: h.scope).makeAsyncIterator()
    let initial = try await iterator.next()
    #expect(initial?.progressByItemId[book.id] == nil)
    h.reader.store.progressByItemIdFlow.set([
      book.id: .init(itemId: book.id, locatorType: .PAGE, page: 1, percent: 0.5, syncState: .CLEAN)
    ])
    h.reader.store.sessionByItemIdFlow.set([book.id: .init(itemId: book.id, pageCount: 4)])
    h.reader.store.isHydratedFlow.set(true)
    // End the producer so a missing refresh will fail without hanging the run.
    let timeout = Task {
      try await Task.sleep(for: .seconds(5))
      h.scope.cancel()
    }
    defer { timeout.cancel() }
    let restored = try await iterator.next()
    #expect(restored?.progressByItemId[book.id]?.fraction == 0.5)
  }

  @Test("progress changes do not rebuild catalog snapshots")
  func progressChangesDoNotRebuildCatalogSnapshotsEvenAfterThemeEmission() async throws {
    let h = try LibraryCatalogHarness([book], source: .GRIMMORY)
    defer { h.scope.cancel() }
    _ = try await h.snapshots.observe(scope: h.scope).first { @Sendable _ in true }
    #expect(h.downloads.calls.withLock { $0 } == 0)
    var iterator = h.snapshots.observe(scope: h.scope).makeAsyncIterator()
    let initial = try await iterator.next()
    #expect(initial != nil)
    h.reader.store.progressByItemIdFlow.set([
      book.id: .init(itemId: book.id, locatorType: .PAGE, page: 4, syncState: .CLEAN)
    ])
    // The theme change is the only permitted emission, even if a progress producer runs later.
    h.catalog.preferencesFlow.set(.init(themeMode: .paper))
    let next = try await iterator.next()
    #expect(next?.themeMode == .paper)
    // Keep the subscription open beyond the theme delivery, then drain every buffered value
    // after stopping the producer. Cancelling the consumer would discard those values.
    try await Task.sleep(for: .milliseconds(100))
    h.scope.cancel()
    try await drainReaderScope(h.scope)
    var additionalEmissions = 0
    do {
      while try await iterator.next() != nil { additionalEmissions += 1 }
    } catch is CancellationError {
      try Task.checkCancellation()
    }
    #expect(additionalEmissions == 0)
    #expect(h.downloads.calls.withLock { $0 } == 0)
  }
}
