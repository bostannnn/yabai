import CoreModel
import Synchronization
import Testing

@testable import FeatureLibrary

private final class PagingSourceFake: LibraryGridRootsPagingSource, Sendable {
  struct Request: Equatable, Sendable {
    let key: Int?
    let size: Int
  }
  struct State {
    var requests: [Request] = []
    var fail = false
    var count = 1_000
    var held = false
    var listeners: [AsyncThrowingStream<Void, Error>.Continuation] = []
  }
  let state = Mutex(State())
  func load(key: Int?, loadSize: Int) async throws -> LibraryGridRootsPage {
    let (fail, count, held) = state.withLock { s in
      s.requests.append(.init(key: key, size: loadSize))
      let fail = s.fail
      s.fail = false
      return (fail, s.count, s.held)
    }
    if held { try await Task.sleep(for: .seconds(60)) }
    if fail { throw Failure.expected }
    let start = min(count, max(0, key ?? 0))
    let end = min(count, start + loadSize)
    return .init(
      data: (start..<end).map { screenItem(String($0)) }, prevKey: start > 0 ? start : nil,
      nextKey: end < count ? end : nil, itemsBefore: start, itemsAfter: count - end)
  }
  func invalidations() -> AsyncThrowingStream<Void, Error> {
    AsyncThrowingStream { continuation in
      state.withLock { $0.listeners.append(continuation) }
      continuation.yield(())
    }
  }
  func invalidate() {
    for continuation in state.withLock({ $0.listeners }) { continuation.yield(()) }
  }
  enum Failure: Error { case expected }
}
@MainActor struct LibraryGridPagingWindowAddedTests {
  @Test func gridSlotsAcrossInitialLoadAppendsAndGaps() {
    func page(_ range: Range<Int>) -> LibraryGridRootsPage {
      .init(data: range.map { screenItem(String($0)) }, prevKey: nil, nextKey: nil,
            itemsBefore: range.lowerBound, itemsAfter: 0)
    }
    let pages = [page(10..<16), page(16..<18), page(18..<20), page(20..<21)]
    for i in 10..<21 {
      #expect(pages.gridSlot(at: i, pageSize: 2).first?.id == screenItem(String(i)).id)
    }
    let shifted = [page(6..<8)] + pages
    for i in [5, 8, 9, 21] {
      #expect(shifted.gridSlot(at: i, pageSize: 2).isEmpty)
    }
    for i in [6, 10, 15, 16, 20] {
      #expect(shifted.gridSlot(at: i, pageSize: 2).first?.id == screenItem(String(i)).id)
    }
  }

  @Test func selectionTracksNewPagesAndOrdersOffscreenPicksLast() async throws {
    let source = PagingSourceFake()
    let window = LibraryGridPagingWindow(config: .init(sortMode: .TITLE), makeSource: { source })
    try await window.refresh()
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "pages")
    input.selectAnyItem = true
    let screen = LibraryScreenState(input: input, paging: window)
    let old = screenItem("5")
    let next = screenItem("900")
    screen.startSelection(item: old)
    #expect(screen.allSelectableItems.contains(old))
    try await window.access(900)
    // An arriving page is usable even before the screen gets its change notification.
    screen.tap(next)
    #expect(screen.selectedIds == [next.id, old.id])
    #expect(!screen.allSelectableItems.contains(old))
    screen.pagingWindowChanged()
    screen.tap(old)
    #expect(screen.selectedIds == [next.id, old.id])
    #expect(screen.selectionComputations == 2)
  }

  @Test func added_rail_and_nonrail_config_values() {
    let rail = LibraryGridPagingConfig(sortMode: .TITLE)
    #expect(
      rail
        == .init(
          pageSize: 60, prefetchDistance: 60, enablePlaceholders: true, initialLoadSize: 180,
          maxSize: 360, jumpThreshold: 180))
    for sort: LibrarySortMode in [.AUTHOR, .SERIES] {
      #expect(LibraryGridPagingConfig(sortMode: sort) == rail)
    }
    #expect(LibraryGridPagingConfig(sortMode: .LAST_READ) == .init(enablePlaceholders: false))
  }
  @Test func added_access_prefetch_placeholders_drop_jump_and_retry() async throws {
    let source = PagingSourceFake()
    let window = LibraryGridPagingWindow(config: .init(sortMode: .TITLE), makeSource: { source })
    #expect(window.isRefreshing)  // Initial empty paging content is loading, not an empty-library flash.
    try await window.refresh()
    #expect(window.itemCount == 1_000)
    #expect(window.item(at: 179) != nil)
    #expect(window.item(at: 180) == nil)
    try await window.access(119)
    #expect(source.state.withLock { $0.requests.count } == 1)
    window.setFirstVisibleIndex(120)
    try await window.access(120)
    #expect(window.loadedEnd == 240)
    #expect(source.state.withLock { $0.requests.last } == .init(key: 180, size: 60))
    for index in [180, 240, 300] {
      window.setFirstVisibleIndex(index)
      try await window.access(index)
    }
    #expect(window.loadedItems.count <= 360)
    #expect(window.loadedStart > 0)
    #expect(window.item(at: 0) == nil)
    window.setFirstVisibleIndex(900)
    try await window.access(900)
    #expect(window.loadedStart == 810)
    #expect(window.item(at: 900)?.id == screenItem("900").id)
    let before = window.loadedItems
    source.state.withLock { $0.fail = true }
    try await window.access(950)
    #expect(window.failure != nil)
    #expect(window.loadedItems == before)
    try await window.access(950)
    #expect(window.failure == nil)
    #expect(window.item(at: 999) != nil)
    window.setFirstVisibleIndex(810)
    try await window.access(810)
    #expect(window.loadedStart == 750)
    #expect(window.item(at: 750) != nil)
  }
  @Test func added_invalidation_uses_first_visible_anchor_refresh_key() async throws {
    let source = PagingSourceFake()
    let window = LibraryGridPagingWindow(config: .init(sortMode: .TITLE), makeSource: { source })
    try await window.refresh()
    let task = Task { try await window.observe() }
    #expect(window.itemCount == 1_000)
    window.setFirstVisibleIndex(410)
    source.invalidate()
    for _ in 0..<1_000 {
      if window.loadedStart == 320 { break }
      await Task.yield()
    }
    #expect(window.loadedStart == 320)
    #expect(source.state.withLock { $0.requests.last } == .init(key: 320, size: 180))
    task.cancel()
    _ = await task.result
  }
  @Test func aSmallerLibraryIsShownFromItsStart() async throws {
    let source = PagingSourceFake()
    let window = LibraryGridPagingWindow(config: .init(sortMode: .TITLE), makeSource: { source })
    try await window.refresh()
    window.setFirstVisibleIndex(700)
    try await window.access(700)
    source.state.withLock { $0.count = 40 }
    try await window.refresh(invalidated: true)
    #expect(window.itemCount == 40 && window.loadedStart == 0)
    #expect(window.item(at: 39) != nil)
  }
  @Test func leavingDuringARefreshIsMadeUpForOnTheWayBack() async throws {
    let source = PagingSourceFake()
    let window = LibraryGridPagingWindow(config: .init(sortMode: .TITLE), makeSource: { source })
    try await window.refresh()
    let visit = Task { try await window.observe() }
    while source.state.withLock({ $0.listeners.isEmpty }) { await Task.yield() }
    source.state.withLock { $0.count = 500; $0.held = true }
    source.invalidate()
    while source.state.withLock({ $0.requests.count }) < 2 { await Task.yield() }
    visit.cancel()
    _ = await visit.result
    #expect(window.itemCount == 1_000)
    source.state.withLock { $0.held = false }
    let back = Task { try await window.observe() }
    for _ in 0..<10_000 where window.itemCount != 500 { await Task.yield() }
    #expect(window.itemCount == 500)
    let asked = source.state.withLock { $0.requests.count }
    back.cancel()
    _ = await back.result
    // Nothing changed since: the pages that are there are enough.
    let again = Task { try await window.observe() }
    for _ in 0..<200 { await Task.yield() }
    #expect(source.state.withLock { $0.requests.count } == asked)
    again.cancel()
    _ = await again.result
  }
  @Test func added_without_placeholders_reports_only_loaded_count() async throws {
    let source = PagingSourceFake()
    let window = LibraryGridPagingWindow(
      config: .init(sortMode: .LAST_READ), makeSource: { source })
    try await window.refresh()
    #expect(window.itemCount == 180)
    try await window.access(150)
    #expect(window.itemCount == 240)
    #expect(window.item(at: 239) != nil)
    #expect(window.item(at: 240) == nil)
  }
}
