import AppCore
import CoreCommon
import CoreDatabase
import CoreModel
import DataRepository
import FeatureLibrary
import Synchronization
import Testing

final class RecordingLibraryGridPager: LibraryGridPager {
  let requests = Mutex(0)
  let repository: DatabaseRemoteCatalogRepository
  let ordered = Mutex<[String]>([])
  init() throws {
    repository = DatabaseRemoteCatalogRepository(
      remoteCatalogDao: RemoteCatalogDao(database: try UnifiedReaderDatabaseFactory.inMemory()))
  }
  func gridRootsPagingData(
    source: SourceType, sortMode: LibrarySortMode, filters: LibraryFilterState
  ) -> LibraryGridRootsPaging {
    requests.withLock { $0 += 1 }
    return repository.gridRootsPagingData(source: source, sortMode: sortMode, filters: filters)
  }
  func alphabetSections(source: SourceType, sortMode: LibrarySortMode) -> ModelFlow<
    [LibraryAlphabetSection]
  > {
    repository.alphabetSections(source: source, sortMode: sortMode)
  }
  func orderedGridRootIds(source: SourceType, sortMode: LibrarySortMode, limit: Int) async throws
    -> [String]
  { ordered.withLock { Array($0.prefix(limit)) } }
  func rebuildGridRootsIfEmpty() async throws {}
}

@MainActor struct LibraryGridPagingCacheTest {
  @Test func p1CachedGridDuringReaderPicksUpGapWriteAndLaterLiveWrite() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let pager = try RecordingLibraryGridPager()
    let cache = LibraryGridPagingCache(scope: scope, pager: pager)
    func replace(_ title: String) async throws {
      try await pager.repository.replaceSourceCatalog(
        sourceType: .KAVITA, libraries: [comicsLibrary.toEntity()],
        items: [libraryBook(title, title).toEntity(updatedAtEpochMillis: 1)])
    }

    try await replace("Dune")
    let before = cache.pagingData(source: .KAVITA, sortMode: .TITLE, filters: .init())
    let screen = Task { try await before.observe() }
    defer { screen.cancel() }
    try await libraryWait { before.item(at: 0)?.title == "Dune" }
    screen.cancel()
    _ = await screen.result

    try await replace("Foundation")
    let after = cache.pagingData(source: .KAVITA, sortMode: .TITLE, filters: .init())
    #expect(after === before)
    let returned = Task.immediate { try await after.observe() }
    defer { returned.cancel() }
    after.demand(0)
    try await libraryWait { after.item(at: 0)?.title == "Foundation" }
    try await replace("Solaris")
    try await libraryWait { after.item(at: 0)?.title == "Solaris" }
  }

  @Test func p1CachedGridWithoutGapWriteKeepsLoadedPages() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let pager = try RecordingLibraryGridPager()
    let cache = LibraryGridPagingCache(scope: scope, pager: pager)
    let before = cache.pagingData(source: .KAVITA, sortMode: .TITLE, filters: .init())
    let count = before.config.initialLoadSize + before.config.pageSize * 2
    try await pager.repository.replaceSourceCatalog(
      sourceType: .KAVITA, libraries: [comicsLibrary.toEntity()],
      items: (0..<count).map {
        libraryBook("id-\($0)", "Book \($0)").toEntity(updatedAtEpochMillis: 1)
      })
    let screen = Task { try await before.observe() }
    defer { screen.cancel() }
    try await libraryWait { !before.pages.isEmpty }
    try await before.access(before.loadedEnd - 1)
    try #require(before.pages.count == 2)
    let pages = before.pages.map(\.data)
    let revision = before.revision
    screen.cancel()
    _ = await screen.result

    let after = cache.pagingData(source: .KAVITA, sortMode: .TITLE, filters: .init())
    #expect(after === before)
    let returned = Task.immediate { try await after.observe() }
    defer { returned.cancel() }
    try await after.access(0)
    #expect(after.revision == revision)
    #expect(after.pages.map(\.data) == pages)
    // Demand is only serviced by a live observer. The next page must append to both retained pages.
    after.demand(after.loadedEnd - 1)
    try await libraryWait { after.loadedEnd == count }
    #expect(after.revision == revision + 1)
    #expect(after.pages.count == 3)
  }

  @Test("returning to the same view reuses its pager") func returningToTheSameViewReusesItsPager()
    throws
  {
    let scope = TaskScope()
    defer { scope.cancel() }
    let pager = try RecordingLibraryGridPager()
    let cache = LibraryGridPagingCache(scope: scope, pager: pager)
    let before = cache.pagingData(source: .KAVITA, sortMode: .TITLE, filters: .init())
    let after = cache.pagingData(source: .KAVITA, sortMode: .TITLE, filters: .init())
    #expect(before === after)
    #expect(pager.requests.withLock { $0 } == 1)
  }
  @Test("another view gets its own pager and stops the previous one")
  func anotherViewGetsItsOwnPagerAndStopsThePreviousOne() async throws {
    let scope = TaskScope()
    let screen = TaskScope()
    defer {
      scope.cancel()
      screen.cancel()
    }
    let pager = try RecordingLibraryGridPager()
    let cache = LibraryGridPagingCache(scope: scope, pager: pager)
    let running = Mutex(0)
    func observe(_ window: LibraryGridPagingWindow) {
      screen.launch {
        running.withLock { $0 += 1 }
        defer { running.withLock { $0 -= 1 } }
        try await window.observe()
      }
    }
    let title = cache.pagingData(source: .KAVITA, sortMode: .TITLE, filters: .init())
    observe(title)
    try await libraryWait { !title.pages.isEmpty }
    #expect(running.withLock { $0 } == 1)
    let last = cache.pagingData(source: .KAVITA, sortMode: .LAST_READ, filters: .init())
    observe(last)
    try await libraryWait { !last.pages.isEmpty && running.withLock { $0 } == 1 }
    #expect(pager.requests.withLock { $0 } == 2)
    #expect(running.withLock { $0 } == 1)
    scope.cancel()
    try await drainReaderScope(screen)
    #expect(running.withLock { $0 } == 0)
  }

  @Test func aSourceKeepsItsBooksWhileAnotherIsOpen() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let pager = try RecordingLibraryGridPager()
    let cache = LibraryGridPagingCache(scope: scope, pager: pager)
    func replace(_ title: String) async throws {
      try await pager.repository.replaceSourceCatalog(
        sourceType: .KAVITA, libraries: [comicsLibrary.toEntity()],
        items: [libraryBook(title, title).toEntity(updatedAtEpochMillis: 1)])
    }
    try await replace("Dune")
    let kavita = cache.pagingData(source: .KAVITA, sortMode: .TITLE, filters: .init())
    let screen = Task { try await kavita.observe() }
    try await libraryWait { kavita.item(at: 0)?.title == "Dune" }
    screen.cancel()
    _ = await screen.result

    _ = cache.pagingData(source: .GRIMMORY, sortMode: .TITLE, filters: .init())
    let back = cache.pagingData(source: .KAVITA, sortMode: .TITLE, filters: .init())
    #expect(back === kavita && back.itemCount == 1 && !back.isRefreshing)
    #expect(pager.requests.withLock { $0 } == 2)
    // What the server changed meanwhile still arrives, and until then the old books stay.
    try await replace("Foundation")
    let returned = Task.immediate { try await back.observe() }
    defer { returned.cancel() }
    #expect(back.itemCount == 1)
    try await libraryWait { back.item(at: 0)?.title == "Foundation" }
  }
}
