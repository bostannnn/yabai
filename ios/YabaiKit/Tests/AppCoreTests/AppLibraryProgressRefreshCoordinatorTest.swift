@testable import AppCore
import CoreModel
import FeatureReaderCore
import Testing

@MainActor struct AppLibraryProgressRefreshCoordinatorTest {
  @Test func progressIsReadAgainWhenASyncEndsAndWhenItsCatalogArrivesLate() async throws {
    var state = AppUiState(items: [libraryBook("old")])
    let stream = AsyncStream<AppUiState>.makeStream()
    stream.continuation.yield(state)
    state.items = [libraryBook("older")]
    stream.continuation.yield(state)
    var connection = state.connection(.GRIMMORY)
    connection.isConnecting = true
    state = state.withConnection(.GRIMMORY, connection)
    stream.continuation.yield(state)
    state.items = [libraryBook("new")]
    stream.continuation.yield(state)
    connection.isConnecting = false
    state = state.withConnection(.GRIMMORY, connection)
    stream.continuation.yield(state)
    state.selectedItemId = "new"
    stream.continuation.yield(state)
    state.items = [libraryBook("newer")]
    stream.continuation.yield(state)
    stream.continuation.finish()
    let index = CurrentValueFlow(0)
    var refreshes: [Int] = []
    try await refreshAfterSyncs(states: stream.stream.map { state in
      index.update { $0 += 1 }
      return state
    }) { refreshes.append(index.value) }
    #expect(refreshes == [5, 7])
  }

  @Test("stale refresh result is ignored when library items change")
  func staleRefreshResultIsIgnoredWhenLibraryItemsChange() async throws {
    let first = libraryBook("first")
    let second = libraryBook("second")
    let h = try LibraryCatalogHarness([first])
    h.reader.store.saveProgress(
      item: first, locator: .init(locatorType: .PAGE, page: 2), pageCount: 10)
    let coordinator = AppLibraryProgressRefreshCoordinator(
      libraryStateAssembler: .init(
        localDocumentRepository: h.documents, remoteDownloadDataSources: []),
      readerSessionStore: h.reader.store)
    let d = try LibraryStateDriver(.init(items: [first]), recompute: false)
    var refreshed: [ReadableItem]?
    coordinator.refresh(
      scope: d.scope, stateProvider: { d.state }, updateState: d.update,
      refreshDownloadedRemoteItemIds: { refreshed = $0 })
    d.state.items = [second]
    try await d.drain()
    #expect(d.published.isEmpty)
    #expect(d.state.progressByItemId.isEmpty)
    #expect(refreshed == nil)
    try await h.reader.drain()
  }
}
