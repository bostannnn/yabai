import CoreModel
import Dispatch
import FeatureReaderCore
import Testing

@testable import AppCore

/// Says when a catalog snapshot has been read: its books are already collected when it asks this cache.
private final class SnapshotReadSignal: RemoteItemLocalStateCache {
  private let reads = DispatchSemaphore(value: 0)
  func load(items: [ReadableItem]) -> RemoteItemLocalState? {
    reads.signal()
    return nil
  }
  func store(items: [ReadableItem], state: RemoteItemLocalState) {}
  /// Holds the calling thread. On the main actor that keeps the snapshot just read from being published.
  func waitForRead() -> Bool { reads.wait(timeout: .now() + 10) == .success }
}

@MainActor struct CatalogImportOrderTests {
  /// Reads a snapshot, changes the imports and publishes that change, all before the snapshot can land.
  /// Returns every state published after the change.
  private func statesAfterChange(
    from old: [ReadableItem], to new: [ReadableItem], selected: ReadableItem?
  ) async throws -> [AppUiState] {
    let signal = SnapshotReadSignal()
    let h = try LibraryCatalogHarness([grimmoryBook], cache: signal)
    h.documents.importedItemsFlow.set(old)
    let driver = try LibraryStateDriver(.init(selectedSource: .LOCAL), recompute: false)
    defer {
      h.scope.cancel()
      driver.scope.cancel()
    }
    h.coordinator.observeCatalog(
      scope: h.scope, stateProvider: { driver.state }, updateState: driver.update)
    // No suspension from here to the update: the snapshot with the old imports waits for the main actor.
    try #require(signal.waitForRead())
    #expect(driver.published.isEmpty)
    h.documents.importedItemsFlow.set(new)
    try h.coordinator.updateLibraryState(
      currentState: driver.state, updateState: driver.update, selectedSource: .LOCAL,
      selectedItemId: selected?.id, activeReader: selected?.format)
    #expect(driver.state.items == [grimmoryBook] + new)
    let changed = driver.published.count
    // Only a snapshot sets the hydrated sources, so the old one has landed after this.
    try await libraryWait { !driver.state.hydratedSources.isEmpty }
    return Array(driver.published.dropFirst(changed))
  }

  @Test func anImportedBookStaysWhenAnOlderCatalogReadLandsAfterIt() async throws {
    let states = try await statesAfterChange(from: [], to: [importedBook], selected: importedBook)
    #expect(!states.isEmpty)
    #expect(states.allSatisfy { $0.items == [grimmoryBook, importedBook] })
    #expect(states.allSatisfy { $0.selectedItem == importedBook })
  }

  @Test func aRemovedBookStaysAwayWhenAnOlderCatalogReadLandsAfterIt() async throws {
    let states = try await statesAfterChange(from: [importedBook], to: [], selected: nil)
    #expect(!states.isEmpty)
    #expect(states.allSatisfy { $0.items == [grimmoryBook] })
  }

  @Test func anOlderReadStillBringsItsServerBooksAndTheirProgress() throws {
    var removed = importedBook
    removed.id = "local:removed"
    let h = try LibraryCatalogHarness([])
    defer { h.scope.cancel() }
    h.catalog.items.set([grimmoryBook])
    h.documents.importedItemsFlow.set([removed])
    var progress = ModelStringMap<ReaderProgressSnapshot>()
    for (book, percent) in [(grimmoryBook, 0.25), (removed, 0.5), (importedBook, 0.75)] {
      progress[book.id] = .init(
        itemId: book.id, locatorType: .PERCENT, percent: percent, syncState: .CLEAN)
    }
    h.reader.store.progressByItemIdFlow.set(progress)
    let read = AppCatalogSnapshotMerge(try h.snapshots.initialSnapshot())
    h.documents.importedItemsFlow.set([importedBook])
    let driver = try LibraryStateDriver(.init(selectedSource: .LOCAL), recompute: false)
    defer { driver.scope.cancel() }
    try h.coordinator.applyCatalog(read, updateState: driver.update)
    #expect(driver.state.items == [grimmoryBook, importedBook])
    #expect(driver.state.progressByItemId.count == 2)
    #expect(driver.state.progressByItemId[grimmoryBook.id]?.fraction == 0.25)
    #expect(driver.state.progressByItemId[importedBook.id]?.fraction == 0.75)
    #expect(h.coordinator.catalogItems() == [grimmoryBook])
  }
}
