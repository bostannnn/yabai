import CoreCommon
import CoreModel
import FeatureLibrary
import FeatureReaderCore
import Foundation
import PreferencesTestSupport
import Testing

@testable import AppCore

@MainActor struct AppLibraryEdgeCasesAddedTest {
  @Test func addedEqualItemIDsWithNewMetadataRefreshProgressBeforeDownloads() async throws {
    let item = libraryBook()
    let h = try LibraryCatalogHarness([item])
    let d = try LibraryStateDriver(.init(items: [item]), recompute: false)
    h.reader.store.progressByItemIdFlow.set([
      item.id: .init(itemId: item.id, locatorType: .PERCENT, percent: 0.42)
    ])
    let refresh = AppLibraryProgressRefreshCoordinator(
      libraryStateAssembler: h.assembler, readerSessionStore: h.reader.store)
    var refreshed: [ReadableItem]?
    refresh.refresh(scope: d.scope, stateProvider: { d.state }, updateState: d.update) { items in
      #expect(d.state.progressByItemId[item.id]?.label == "Resume at 42%")
      refreshed = items
    }
    let replacement = libraryBook(item.id, "Updated title")
    d.state.items = [replacement]
    try await d.drain()
    #expect(refreshed == [replacement])
    #expect(d.published.count == 1)
  }

  @Test func p2HashAfterEquivalentCatalogRebuildIgnoresSchedulingIdentity() {
    let original = AppUiState(
      selectedSource: .KAVITA, libraries: [comicsLibrary, booksLibrary],
      items: [akiraIssue(1), akiraIssue(2), grimmoryBook, importedBook],
      librarySearchQueriesBySource: [.KAVITA: "Akira", .GRIMMORY: "Book"],
      selectedSeriesKeys: [.KAVITA: "Akira"],
      selectedSourceLibraryTitlesById: [comicsID: "Comics"],
      coldStartOrderedItemIdsBySource: [.GRIMMORY: [grimmoryBook.id]])
    let states: Set = [original]
    var items = original
    items.items = original.items.map { $0 }
    var libraries = original
    libraries.libraries = original.libraries.map { $0 }
    for rebuilt in [items, libraries] {
      #expect(rebuilt == original)
      #expect(rebuilt.hashValue == original.hashValue)
      #expect(states.contains(rebuilt))
      #expect(rebuilt.libraryDerivedStateSignature != original.libraryDerivedStateSignature)
    }
    var reordered = original
    reordered.librarySearchQueriesBySource = [.GRIMMORY: "Book", .KAVITA: "Akira"]
    #expect(reordered == original)
    #expect(states.contains(reordered))
  }

  @Test func equalCatalogSnapshotWithoutImportsKeepsLibrarySignatures() throws {
    let item = libraryBook()
    let h = try LibraryCatalogHarness([item])
    let snapshot = try h.snapshots.initialSnapshot()
    let previous = AppUiState(items: snapshot.items, hydratedSources: snapshot.hydratedSources)
    let next = AppCatalogSnapshotMerge(snapshot).apply(previous)
    #expect(previous.items == next.items)
    #expect(previous.libraryDerivedStateSignature == next.libraryDerivedStateSignature)
    #expect(previous.libraryShelvesStateSignature == next.libraryShelvesStateSignature)
  }

  @Test func addedObservationFailureStopsRemainingHotFlows() async throws {
    let book = libraryBook()
    let h = try LibraryCatalogHarness([book])
    defer { h.scope.cancel() }
    h.reader.store.progressByItemIdFlow.set([
      book.id: .init(itemId: book.id, locatorType: .PERCENT, percent: .nan)
    ])
    let failed = ReaderTestGate()
    let watcher = h.scope.launch { [snapshots = h.snapshots, scope = h.scope] in
      do {
        for try await _ in snapshots.observe(scope: scope) { Issue.record("Unexpected snapshot") }
      } catch LibraryProgressError.invalidPercentage { failed.open() }
    }
    try await libraryWait { failed.opened.value }
    try await watcher.value
    try await drainReaderScope(h.scope)
  }

  @Test func addedFirstSnapshotReleasesAllSubscriptions() async throws {
    let h = try LibraryCatalogHarness([libraryBook()])
    defer { h.scope.cancel() }
    _ = try await h.snapshots.observe(scope: h.scope).first { @Sendable _ in true }
    try await drainReaderScope(h.scope)
  }

  @Test func addedPercentRoundingPageFallbackAndExplicitUnreadReset() throws {
    let comic = libraryIssue()
    let book = libraryBook()
    let summaries = try buildProgressSummaries(
      items: [comic, book, importedBook, grimmoryBook],
      progressByItemId: [
        comic.id: .init(itemId: comic.id, locatorType: .PAGE, page: 33),
        book.id: .init(itemId: book.id, locatorType: .PERCENT, percent: 0.125),
        importedBook.id: .init(
          itemId: importedBook.id, locatorType: .PERCENT, percent: 0, isExplicitUnreadReset: true),
        grimmoryBook.id: .init(itemId: grimmoryBook.id, locatorType: .PAGE, isFinished: true),
      ],
      sessionByItemId: [:],
      localPageCountProvider: { item in
        #expect(item.id == comic.id)
        return 12
      })
    #expect(summaries[comic.id]?.label == "Resume on page 12 of 12")
    #expect(summaries[book.id]?.label == "Resume at 13%")
    #expect(summaries[importedBook.id] == nil)
    #expect(summaries[grimmoryBook.id]?.label == "Finished")
    #expect(summaries[grimmoryBook.id]?.pageCount == nil)
  }

  @Test func addedVersionOneCacheScopesAndCorruptEntries() throws {
    let suite = temporarySuiteName()
    defer { removeTemporarySuite(suite) }
    let preferences = UserDefaultsStartupPreferences(suiteName: suite)
    let cache = SharedPreferencesRemoteItemLocalStateCache(preferences: preferences)
    let item = libraryBook()
    let scope = item.remoteItemLocalStateSourceLibraryScopeId()
    let key = "scope:" + scope.sha256Hex()
    func write(_ ids: [String]) throws {
      let data = try JSONSerialization.data(withJSONObject: [
        "version": 1, "sourceLibraryScopeIds": ids, "itemIds": [item.id],
        "availabilityScopeIds": [item.id], "downloadedItemIds": [item.id, "gone"],
        "locallyAvailableItemIds": [item.id, "gone"],
      ])
      preferences.putStringApplied(String(decoding: data, as: UTF8.self), forKey: key)
    }
    try write([scope, scope])
    let value = cache.load(items: [item])
    #expect(value?.downloadedItemIds == [item.id])
    #expect(value?.locallyAvailableItemIds == [item.id])
    try write([scope, "other"])
    #expect(cache.load(items: [item]) == nil)
    preferences.putStringApplied("{", forKey: key)
    #expect(cache.load(items: [item]) == nil)
  }

  @Test func addedRetainedViewsEvictLeastRecentlyUsedAcrossLiteralSearchKeys() {
    let retained = AppLibraryRetainedPresentations()
    var state = AppUiState(selectedSource: .KAVITA)
    for query in ["é", "e\u{301}", "Akira", "Salt"] {
      state.librarySearchQueriesBySource[.KAVITA] = query
      state.libraryBrowseContextKey = query
      retained.retain(state)
    }
    state.librarySearchQueriesBySource[.KAVITA] = "é"
    #expect(retained.presentationFor(state) != nil)
    state.librarySearchQueriesBySource[.KAVITA] = "Orchard"
    retained.retain(state)
    state.librarySearchQueriesBySource[.KAVITA] = "e\u{301}"
    #expect(retained.presentationFor(state) == nil)
    state.librarySearchQueriesBySource[.KAVITA] = "é"
    #expect(retained.presentationFor(state) != nil)
  }
}
