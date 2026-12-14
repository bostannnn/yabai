import CoreModel
import FeatureReaderCore
import Testing
@testable import AppCore

@MainActor struct PendingCatalogTests {
  @Test func resolvableIDsFollowFirstCatalogOffsets() {
    let catalog = PendingCatalog([libraryBook("z"), libraryBook("a")])
    #expect(Array(catalog.resolvable(["a", "z"])) == ["z", "a"])
  }

  @Test func flushFollowsCatalogThenSelectionThenRetainedInsertionOrder() async throws {
    let books = ["z", "a", "m", "y", "b"].map { libraryBook($0) }
    let h = PendingHarness(books[0], items: [books[0], books[1], books[0]])
    defer { h.scope.cancel() }
    for book in books.dropFirst() {
      h.store.saveProgress(item: book, locator: .init(locatorType: .PAGE, page: 1),
                           syncState: .DIRTY, pageCount: 20, updatedAtEpochMillis: 50)
    }
    for book in [books[3], books[2], books[1], books[4]] {
      h.coordinator.retainProgressItem(item: book)
    }
    try await h.coordinator.flushPendingProgress(
      catalogItems: h.catalog.getItems(), selectedItem: books[2], scope: h.scope,
      onSyncFailures: { _ in }).value
    #expect(h.sync.invocations == [["z", "a", "m", "y", "b"]])
  }
}

extension PendingCatalogTests {
  @Test func catalogKeepsFirstDuplicateAndIncludesNonPendingSources() {
    let a = pendingComic
    let b = pendingBook
    let duplicate = b.copy { $0.id = a.id }
    let catalog = PendingCatalog([a, duplicate])
    let ui = AppUiState(selectedItemId: a.id, items: [duplicate])
    #expect(catalog.missingSelection(in: ui) == nil)
    let selected = catalog.resolve([a.id], selected: b, retained: [a.id: duplicate])
    #expect(selected.books.values == [a])
    #expect(Array(selected.sources) == [.KAVITA, .GRIMMORY])
    let hidden = catalog.resolve([a.id], selected: duplicate, retained: [:])
    #expect(Array(hidden.sources) == [.KAVITA])
    #expect(catalog.resolvable([a.id, b.id]) == [a.id])
  }

  @Test func nextProgressChangeUsesReplacementMetadata() async throws {
    let h = PendingHarness(connection: .Offline)
    defer { h.scope.cancel() }
    h.observe()
    try await h.advance1600()
    let renamed = h.item.copy { $0.title = "Renamed" }
    h.catalog.items.set([renamed])
    // A changed pending ID forces delivery of a new catalog before the next page.
    h.catalog.items.set([])
    try await h.advance1600()
    h.catalog.items.set([renamed])
    try await h.advance1600()
    h.save(page: 6, at: 456)
    try await h.advance1600()
    let group = try h.singleGroup()
    #expect(group.items.first?.itemTitle == "Renamed")
  }
}
