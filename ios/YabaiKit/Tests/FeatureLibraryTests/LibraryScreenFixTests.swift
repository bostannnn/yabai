import CoreModel
import Synchronization
import Testing

@testable import FeatureLibrary

private final class FixPagingSource: LibraryGridRootsPagingSource, Sendable {
  struct State {
    var requests: [Int?] = []
    var listeners: [AsyncThrowingStream<Void, Error>.Continuation] = []
    var holdAppend = false
    var cancelled = false
    var holdCancellation = false
    var cleanup: CheckedContinuation<Void, Never>?
  }
  let state = Mutex(State())
  func load(key: Int?, loadSize: Int) async throws -> LibraryGridRootsPage {
    state.withLock { $0.requests.append(key) }
    if key == 180 {
      do {
        while state.withLock({ $0.holdAppend }) { try await Task.sleep(for: .milliseconds(1)) }
      } catch {
        state.withLock { $0.cancelled = true }
        if state.withLock({ $0.holdCancellation }) {
          await withCheckedContinuation { continuation in state.withLock { $0.cleanup = continuation } }
        }
        throw error
      }
    }
    let start = key ?? 0
    let end = min(3_000, start + loadSize)
    return .init(data: (start..<end).map { screenItem(String($0)) },
                 prevKey: start > 0 ? start : nil, nextKey: end < 3_000 ? end : nil,
                 itemsBefore: start, itemsAfter: 3_000 - end)
  }
  func invalidations() -> AsyncThrowingStream<Void, Error> {
    AsyncThrowingStream { continuation in
      state.withLock { $0.listeners.append(continuation) }
      continuation.yield(())
    }
  }
  func invalidate() {
    for listener in state.withLock({ $0.listeners }) { listener.yield(()) }
  }
}

@MainActor struct LibraryScreenFixTests {
  private func settle(_ condition: () -> Bool) async throws {
    for _ in 0..<500 {
      if condition() { return }
      try await Task.sleep(for: .milliseconds(1))
    }
    #expect(condition())
  }

  @Test func fix_paging_demand_survives_tile_cancellation() async throws {
    let source = FixPagingSource()
    let window = LibraryGridPagingWindow(config: .init(sortMode: .TITLE), makeSource: { source })
    let observer = Task { try await window.observe() }
    try await settle { window.revision == 1 }
    source.state.withLock { $0.holdAppend = true }
    let tile = Task { try await window.access(120) }
    try await settle { source.state.withLock { $0.requests.count } == 2 }
    window.setFirstVisibleIndex(2_000)
    let destination = Task {
      for index in 2_000..<2_015 { try await window.access(index) }
    }
    // Give all destination hints a chance to arrive while the append is pending.
    try await Task.sleep(for: .milliseconds(20))
    tile.cancel()
    try await Task.sleep(for: .milliseconds(10))
    #expect(!source.state.withLock { $0.cancelled })
    source.state.withLock { $0.holdAppend = false }
    _ = await tile.result
    _ = await destination.result
    try await settle { window.item(at: 2_000) != nil }
    #expect(source.state.withLock { $0.requests.contains { ($0 ?? 0) >= 1_910 } })
    observer.cancel()
    _ = await observer.result
    #expect(!window.isLoading)
  }

  @Test func fix_latest_demand_uses_jump_rule_and_stops_with_observer() async throws {
    let source = FixPagingSource()
    let window = LibraryGridPagingWindow(config: .init(sortMode: .TITLE), makeSource: { source })
    let observer = Task { try await window.observe() }
    try await settle { window.revision == 1 }
    source.state.withLock { $0.holdAppend = true }
    window.demand(120)
    try await settle { source.state.withLock { $0.requests.count } == 2 }
    window.setFirstVisibleIndex(2_000)
    for index in 2_000..<2_015 { window.demand(index) }
    source.state.withLock { $0.holdAppend = false }
    try await settle { window.item(at: 2_014) != nil }
    #expect(window.loadedStart == 1_924)
    #expect(source.state.withLock { $0.requests } == [nil, 180, 1_924])
    observer.cancel()
    _ = await observer.result
    window.demand(2_700)
    await Task.yield()
    #expect(source.state.withLock { $0.requests.count } == 3)
  }

  @Test func fix_observer_end_cancels_window_load() async throws {
    let source = FixPagingSource()
    let window = LibraryGridPagingWindow(config: .init(sortMode: .TITLE), makeSource: { source })
    let observer = Task { try await window.observe() }
    try await settle { window.revision == 1 }
    source.state.withLock { $0.holdAppend = true }
    let tile = Task { try await window.access(120) }
    try await settle { source.state.withLock { $0.requests.count } == 2 }
    observer.cancel()
    _ = await observer.result
    #expect(source.state.withLock { $0.cancelled })
    #expect(!window.isLoading)
    tile.cancel()
    _ = await tile.result
  }

  @Test func fix_invalidations_resubscribe_after_observer_restart() async throws {
    let source = FixPagingSource()
    let calls = Mutex(0)
    let window = LibraryGridPagingWindow(config: .init(sortMode: .TITLE), makeSource: {
      calls.withLock { $0 += 1 }
      return source
    })
    let first = Task { try await window.observe() }
    try await settle { window.revision == 1 }
    first.cancel()
    _ = await first.result
    let second = Task { try await window.observe() }
    try await Task.sleep(for: .milliseconds(20))
    window.setFirstVisibleIndex(1_000)
    source.invalidate()
    try await settle { window.loadedStart == 910 }
    #expect(calls.withLock { $0 } == 2)
    second.cancel()
    _ = await second.result
  }

  @Test func fix_observer_restart_waits_for_cancelled_load_cleanup() async throws {
    let source = FixPagingSource()
    let window = LibraryGridPagingWindow(config: .init(sortMode: .TITLE), makeSource: { source })
    let first = Task { try await window.observe() }
    try await settle { window.revision == 1 }
    source.state.withLock { $0.holdAppend = true; $0.holdCancellation = true }
    window.demand(120)
    try await settle { source.state.withLock { $0.requests.count } == 2 }
    first.cancel()
    try await settle { source.state.withLock { $0.cleanup != nil } }
    let second = Task { try await window.observe() }
    try await Task.sleep(for: .milliseconds(20))
    let cleanup = source.state.withLock { state in
      state.holdAppend = false
      state.holdCancellation = false
      let continuation = state.cleanup
      state.cleanup = nil
      return continuation
    }
    cleanup?.resume()
    _ = await first.result
    try await Task.sleep(for: .milliseconds(20))
    window.setFirstVisibleIndex(1_000)
    source.invalidate()
    try await settle { window.loadedStart == 910 }
    second.cancel()
    _ = await second.result
  }

  @Test func fix_invalidations_follow_source_created_by_retry() async throws {
    enum Failure: Error { case expected }
    let source = FixPagingSource()
    let calls = Mutex(0)
    let window = LibraryGridPagingWindow(config: .init(sortMode: .TITLE), makeSource: {
      let count = calls.withLock { $0 += 1; return $0 }
      if count == 1 { throw Failure.expected }
      return source
    })
    let observer = Task { try await window.observe() }
    try await settle { window.failure != nil }
    try await window.access(0)
    window.setFirstVisibleIndex(1_000)
    source.invalidate()
    try await settle { window.loadedStart == 910 }
    #expect(calls.withLock { $0 } == 3)
    observer.cancel()
    _ = await observer.result
  }

  @Test func localImportsCanBeSelectedWithoutOfferingDownloads() {
    var book = screenItem(source: .LOCAL)
    book.isLocalImport = true
    let screen = LibraryScreenState(input: .init(source: .LOCAL, browseContextKey: "local", items: [book]))
    var added: [String] = []
    screen.callbacks.onAddSelectionToList = { added = $0 }
    screen.callbacks.onDownloadSelection = { _ in Issue.record("Local selection requested a download") }
    screen.startSelection()
    #expect(screen.selectionMode)
    screen.selectAll()
    #expect(screen.selectedIds == [book.id])
    screen.performSelection(.download)
    screen.performSelection(.addToList)
    #expect(added == [book.id])
    #expect(!screen.selectionMode)
  }

  @Test func fix_select_without_selectable_items_exits_only_nonpaged_mode() {
    let input = LibraryScreenInput(source: .LOCAL, browseContextKey: "root",
                                   items: [screenItem(source: .LOCAL)])
    let state = LibraryScreenState(input: input)
    var modes: [Bool] = []
    state.callbacks.onSelectionModeChanged = { modes.append($0) }
    state.startSelection()
    #expect(!state.selectionMode)
    #expect(!state.hideTabBar)
    #expect(modes == [true, false])
    let source = FixPagingSource()
    let paged = LibraryScreenState(input: input, paging: .init(config: .init(sortMode: .TITLE), makeSource: { source }))
    paged.startSelection()
    #expect(paged.selectionMode && paged.hideTabBar)
  }

  @Test func fix_scroll_reports_restart_for_context_and_grid_identity() async throws {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "root",
                                   items: (0..<30).map { screenItem(String($0)) })
    let state = LibraryScreenState(input: input)
    let position = LibraryScrollPosition(index: 12, offset: 9)
    var positions: [LibraryScrollPosition] = []
    var scrolled: [Bool] = []
    state.callbacks.onScrollPositionChanged = { positions.append($0) }
    state.callbacks.onScrolledChanged = { scrolled.append($0) }
    state.reportViewport(position: position, visible: [12], scrolling: false)
    for grid in [false, true] {
      input.initialScrollPosition = position
      if grid { input.gridIdentityKey = "another-grid" } else { input.browseContextKey = "series" }
      state.update(input)
      try await state.restoreIfReady()
      state.reportViewport(position: position, visible: [12], scrolling: false)
      state.reportViewport(position: position, visible: [12], scrolling: false)
    }
    #expect(positions == [position, position, position])
    #expect(scrolled == [true, true, true])
  }
}
