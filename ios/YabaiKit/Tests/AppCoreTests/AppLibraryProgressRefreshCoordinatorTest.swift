import AppCore
import CoreModel
import FeatureReaderCore
import Testing

@MainActor struct AppLibraryProgressRefreshCoordinatorTest {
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
