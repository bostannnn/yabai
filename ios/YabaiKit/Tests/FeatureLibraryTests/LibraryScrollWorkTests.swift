import CoreModel
import Observation
import Synchronization
import Testing

@testable import FeatureLibrary

private struct ScrollCatalog: LibraryGridRootsPagingSource {
  let count = 2_400
  func load(key: Int?, loadSize: Int) async throws -> LibraryGridRootsPage {
    let start = min(key ?? 0, count)
    let end = min(start + loadSize, count)
    return .init(
      data: (start..<end).map { screenItem(String($0)) },
      prevKey: start > 0 ? start : nil, nextKey: end < count ? end : nil,
      itemsBefore: start, itemsAfter: count - end)
  }
  func invalidations() -> AsyncThrowingStream<Void, Error> {
    AsyncThrowingStream { $0.yield(()); $0.finish() }
  }
}

@MainActor struct LibraryScrollWorkTests {
  @Test func deepScrollDoesNotStartTasksForInteriorTiles() async throws {
    let window = LibraryGridPagingWindow(config: .init(sortMode: .LAST_READ)) { ScrollCatalog() }
    try await window.refresh()
    let early = window.loadedItems
    let screen = LibraryScreenState(
      input: .init(source: .KAVITA, browseContextKey: "test"), paging: window)
    for count in [180, 600, 960] {
      while window.itemCount < count { try await window.access(window.itemCount - 1) }
      let elapsed = ContinuousClock().measure {
        for _ in 0..<20 { screen.pagingWindowChanged() }
      }
      print("Library window change", window.itemCount, elapsed / 20)
    }
    while window.canLoadMore { try await window.access(window.itemCount - 1) }
    let snapshot = window.loadedItems
    #expect(early.count == 180)
    #expect(window.itemCount == 2_400)
    #expect(snapshot.count == window.itemCount)
    for index in 0..<window.itemCount {
      try #require(window.item(at: index)?.id == snapshot[index].id)
    }
    let changes = Mutex(0)
    withObservationTracking {
      _ = window.isLoading
    } onChange: {
      changes.withLock { $0 += 1 }
    }
    for index in stride(from: 2_399, through: 0, by: -15) { try await window.access(index) }
    #expect(changes.withLock { $0 } == 0)
    try await window.refresh()
    #expect(changes.withLock { $0 } == 1)
    #expect(window.loadedItems == early)
    #expect(window.item(at: 180) == nil)
  }

  @Test func browsingDoesNotObserveSelectionInputsButListenersStillReceiveUpdates() async throws {
    let window = LibraryGridPagingWindow(config: .init(sortMode: .LAST_READ)) { ScrollCatalog() }
    try await window.refresh()
    let screen = LibraryScreenState(
      input: .init(source: .KAVITA, browseContextKey: "deep"), paging: window)
    let invalidated = Mutex(false)
    withObservationTracking {
      screen.sanitizeSelection()
    } onChange: {
      invalidated.withLock { $0 = true }
    }
    try await window.access(175)
    #expect(!invalidated.withLock { $0 })
    var received = [Int]()
    var callbacks = LibraryScreenCallbacks()
    callbacks.onSelectableItemsChanged = { received.append($0.count) }
    let interested = LibraryScreenState(
      input: .init(source: .KAVITA, browseContextKey: "interested"), paging: window,
      callbacks: callbacks)
    interested.pagingWindowChanged()
    var input = interested.input
    input.selectAnyItem = true
    interested.update(input)
    try await window.access(239)
    interested.pagingWindowChanged()
    #expect(received == [0, 240, 300])
  }
}
