import CoreModel
import SwiftUI
import Synchronization
import Testing

@testable import FeatureLibrary

private final class RetryCatalog: LibraryGridRootsPagingSource {
  enum Failure: Error { case unavailable }
  struct State {
    var subscriptions = 0
    var requests: [Int?] = []
    var failing = true
    var books: [String]?
    var loadGate: AsyncStream<Void>?
    var events: AsyncThrowingStream<Void, Error>.Continuation?
  }
  let state = Mutex(State())

  func invalidations() -> AsyncThrowingStream<Void, Error> {
    AsyncThrowingStream { stream in
      state.withLock { $0.subscriptions += 1; $0.events = stream }
      stream.yield(())
    }
  }

  func load(key: Int?, loadSize: Int) async throws -> LibraryGridRootsPage {
    if let gate = state.withLock({ $0.loadGate }) {
      for await _ in gate {}
      try Task.checkCancellation()
    }
    let (fail, books) = state.withLock {
      $0.requests.append(key)
      return ($0.failing, $0.books)
    }
    if fail { throw Failure.unavailable }
    let start = key ?? 0
    if let books {
      let data = books.dropFirst(start).prefix(loadSize).map { screenItem($0) }
      let end = start + data.count
      return .init(data: data, prevKey: start > 0 ? start : nil, nextKey: end < books.count ? end : nil,
                   itemsBefore: start, itemsAfter: books.count - end)
    }
    return .init(
      data: [screenItem(String(start))], prevKey: start > 0 ? start : nil,
      nextKey: start + 1, itemsBefore: start, itemsAfter: 500 - start)
  }
}

@MainActor struct LibraryPagingRetryTests {
  private func failWatch(_ source: RetryCatalog) async throws {
    final class WatchError: Error {}
    weak var pending: WatchError?
    do {
      let error = WatchError()
      pending = error
      let events = source.state.withLock { state in
        defer { state.events = nil }
        return state.events
      }
      try #require(events).finish(throwing: error)
    }
    // Wait until the observer has consumed and released the failure.
    try await settle { pending == nil }
  }

  @Test(arguments: [true, false])
  func idleWatchFailureOffersRetry(empty: Bool) async throws {
    let source = RetryCatalog()
    source.state.withLock { $0.failing = false; if empty { $0.books = [] } }
    let window = LibraryGridPagingWindow(config: .init(sortMode: .TITLE)) { source }
    let screen = LibraryScreenState(
      input: .init(source: .KAVITA, browseContextKey: "root"), paging: window)
    let observer = Task { try await window.observe() }
    defer { observer.cancel() }
    try await settle { window.revision == 1 }
    if !empty { window.setFirstVisibleIndex(120) }
    try await failWatch(source)
    let retry = try #require(screen.pagingRetry)
    source.state.withLock { $0.books = nil }
    retry()
    try await settle { window.revision == 2 }
    #expect(window.failure == nil)
    #expect(window.anchor == (empty ? 0 : 120))
    #expect(source.state.withLock { $0.requests } == [nil, empty ? 0 : 30])
  }

  @Test func failedWatchRestartsOnPageDemand() async throws {
    let source = RetryCatalog()
    source.state.withLock { $0.failing = false }
    let builds = Mutex(0)
    let window = LibraryGridPagingWindow(config: .init(sortMode: .LAST_READ)) {
      builds.withLock { $0 += 1 }
      return source
    }
    let observer = Task { try? await window.observe() }
    defer { observer.cancel() }
    try await settle { window.revision == 1 }
    try await failWatch(source)
    #expect(source.state.withLock { $0.subscriptions } == 1)
    window.demand(0)
    #expect(window.isLoading)
    try await settle { window.revision == 2 && source.state.withLock { $0.subscriptions } == 2 }
    #expect(builds.withLock { $0 } == 2)
    #expect(source.state.withLock { $0.requests } == [nil, 0])
    source.state.withLock { $0.events }?.yield(())
    try await settle { window.revision == 3 }
    #expect(source.state.withLock { $0.requests } == [nil, 0, 0])
  }

  @Test func failedWatchRefreshesAroundAnchorAfterInsertion() async throws {
    let source = RetryCatalog()
    source.state.withLock {
      $0.failing = false
      $0.books = ["a", "b", "c", "d", "e", "f"]
    }
    let window = LibraryGridPagingWindow(config: .init(
      pageSize: 2, prefetchDistance: 1, enablePlaceholders: true, initialLoadSize: 4)) { source }
    let observer = Task { try await window.observe() }
    defer { observer.cancel() }
    try await settle { window.revision == 1 }
    window.setFirstVisibleIndex(3)
    try await failWatch(source)
    source.state.withLock { $0.books?.insert("new", at: 0) }
    window.demand(3)
    try await settle { window.revision == 2 }
    #expect(source.state.withLock { $0.requests } == [nil, 1])
    #expect(window.loadedStart == 1 && window.itemCount == 7)
    #expect(window.loadedItems.map(\.id) == ["a", "b", "c", "d"].map { screenItem($0).id })
    #expect(window.item(at: 3) == screenItem("c"))
  }

  @Test func failedWatchDuringFirstPageRetryKeepsTilesForNextDemand() async throws {
    let source = RetryCatalog()
    let gate = AsyncStream<Void>.makeStream()
    defer { gate.continuation.finish() }
    source.state.withLock { $0.failing = false; $0.loadGate = gate.stream }
    let builds = Mutex(0)
    let window = LibraryGridPagingWindow(config: .init(sortMode: .LAST_READ)) {
      let attempt = builds.withLock { $0 += 1; return $0 }
      if attempt == 1 { throw RetryCatalog.Failure.unavailable }
      return source
    }
    let observer = Task { try await window.observe() }
    defer { observer.cancel() }
    try await settle { window.failure != nil }
    window.retry()
    try await settle { source.state.withLock { $0.subscriptions == 1 } }
    try await failWatch(source)
    gate.continuation.finish()
    try await settle { !window.isLoading }
    try #require(window.item(at: 0) == screenItem("0"))
    // The tiles arrived, but the replacement watch still needs a retry.
    #expect(window.failure != nil)
    try await window.access(0)
    #expect(source.state.withLock { $0.requests } == [nil, 0])
  }

  private func settle(_ condition: () -> Bool) async throws {
    for _ in 0..<1_000 {
      if condition() { return }
      try await Task.sleep(for: .milliseconds(2))
    }
    try #require(condition())
  }

  @Test func offlineToolbarRetryOnlyYieldsToTheSameActionInTheEmptyGrid() {
    var input = LibraryScreenInput(source: .GRIMMORY, browseContextKey: "offline")
    input.sourceUnreachable = true
    let screen = LibraryScreenState(input: input)
    #expect(!screen.showsInlineConnectionRetry)
    screen.callbacks.onRetrySource = {}
    #expect(screen.showsInlineConnectionRetry)
    input.items = [slice55Book()]
    screen.update(input)
    #expect(!screen.showsInlineConnectionRetry)
    input.items = []
    input.filters = .init(tags: ["Historical"])
    screen.update(input)
    #expect(!screen.showsInlineConnectionRetry)
    input.filters = .init()
    input.sourceNotConnected = true
    screen.update(input)
    #expect(!screen.showsInlineConnectionRetry)
    input.sourceNotConnected = false
    input.isLoadingSource = true
    screen.update(input)
    #expect(!screen.showsInlineConnectionRetry)
  }

  @Test func firstPageFailureReplacesEmptyStateAndRestoresAfterOneRetry() async throws {
    let source = RetryCatalog()
    let window = LibraryGridPagingWindow(config: .init(sortMode: .LAST_READ)) { source }
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "root")
    input.initialScrollPosition = .init(index: 1)
    let screen = LibraryScreenState(input: input, paging: window)
    let observer = Task { try await window.observe() }
    defer { observer.cancel() }
    try await settle { screen.pagingRetry != nil }
    #expect(!screen.loading)
    #expect(screen.gridHeading()?.count == nil)
    try await screen.restoreIfReady()
    #expect(screen.pendingScrollRestore != nil)
    let failed = try screenPixels(LibraryScreen(state: screen).emptyGridContent(columns: 3).frame(width: 350))
    let empty = try screenPixels(LibraryEmptyState(source: .KAVITA).frame(width: 350))
    #expect(failed != empty)
    let retry = try #require(screen.pagingRetry)
    source.state.withLock { $0.failing = false }
    retry()
    retry()
    #expect(screen.loading)
    try await settle { window.revision == 1 }
    #expect(screen.item(at: 0) == screenItem("0"))
    #expect(screen.pagingRetry == nil)
    #expect(source.state.withLock { $0.requests } == [nil, nil])
    try await screen.restoreIfReady()
    #expect(screen.scrollCommand?.position == input.initialScrollPosition)
  }

  @Test func factoryFailureCanBeRetriedMoreThanOnce() async throws {
    let source = RetryCatalog()
    source.state.withLock { $0.failing = false }
    let calls = Mutex(0)
    let window = LibraryGridPagingWindow(config: .init(sortMode: .LAST_READ)) {
      let attempt = calls.withLock { $0 += 1; return $0 }
      if attempt < 3 { throw RetryCatalog.Failure.unavailable }
      return source
    }
    let screen = LibraryScreenState(input: .init(source: .KAVITA, browseContextKey: "root"), paging: window)
    let observer = Task { try await window.observe() }
    defer { observer.cancel() }
    try await settle { screen.pagingRetry != nil }
    screen.pagingRetry?()
    try await settle { screen.pagingRetry != nil && calls.withLock { $0 } == 2 }
    screen.pagingRetry?()
    try await settle { screen.itemCount == 1 }
    #expect(calls.withLock { $0 } == 3)
    #expect(window.failure == nil)
  }

  @Test func failedInvalidationKeepsRowsAndReplaysOriginalAnchor() async throws {
    let source = RetryCatalog()
    source.state.withLock { $0.failing = false }
    let window = LibraryGridPagingWindow(config: .init(sortMode: .TITLE)) { source }
    let screen = LibraryScreenState(input: .init(source: .KAVITA, browseContextKey: "root"), paging: window)
    let observer = Task { try await window.observe() }
    defer { observer.cancel() }
    try await settle { window.revision == 1 }
    window.setFirstVisibleIndex(200)
    let stream = source.state.withLock { $0.failing = true; return $0.events }
    stream?.yield(())
    try await settle { screen.pagingRetry != nil }
    #expect(screen.item(at: 0) == screenItem("0"))
    #expect(window.revision == 1)
    window.setFirstVisibleIndex(0)
    window.demand(0)
    #expect(!window.isLoading)
    source.state.withLock { $0.failing = false }
    screen.pagingRetry?()
    try await settle { window.revision == 2 }
    #expect(source.state.withLock { $0.requests } == [nil, 110, 110])
    #expect(screen.item(at: 110) == screenItem("110"))
    #expect(screen.pagingRetry == nil)
  }

  @Test func appendFailureKeepsTheCachedGridAndRetriesOnlyThatPage() async throws {
    let source = RetryCatalog()
    source.state.withLock { $0.failing = false }
    let window = LibraryGridPagingWindow(config: .init(sortMode: .LAST_READ)) { source }
    let screen = LibraryScreenState(input: .init(source: .KAVITA, browseContextKey: "root"), paging: window)
    let observer = Task { try await window.observe() }
    defer { observer.cancel() }
    try await settle { window.revision == 1 }
    source.state.withLock { $0.failing = true }
    window.demand(0)
    window.demand(0)
    try await settle { screen.pagingRetry != nil }
    #expect(screen.renderedItems == [screenItem("0")])
    #expect(!screen.loading)
    #expect(source.state.withLock { $0.requests } == [nil, 1])
    source.state.withLock { $0.failing = false }
    screen.pagingRetry?()
    try await settle { window.revision == 2 }
    #expect(screen.renderedItems == [screenItem("0"), screenItem("1")])
    #expect(source.state.withLock { $0.requests } == [nil, 1, 1])
  }

  @Test func pullDoesNotWaitForAnotherServersRefresh() async throws {
    let state = LibraryRefreshState()
    let started = Mutex(false)
    state.update(source: .KAVITA, action: .init(enabled: true, refreshing: false) {
      started.withLock { $0 = true }
    })
    var completed = false
    let pull = Task {
      await state.pull()
      completed = true
    }
    defer { pull.cancel() }
    try await settle { started.withLock { $0 } }
    state.update(source: .GRIMMORY, action: .init(enabled: false, refreshing: true, onRefresh: {}))
    try await settle { completed }
    #expect(state.action?.refreshing == true)
  }

  @Test func staleRetryCanNeitherLoadANewWindowNorReviveAnOldVisit() async throws {
    let source = RetryCatalog()
    let old = LibraryGridPagingWindow(config: .init(sortMode: .LAST_READ)) { source }
    let next = LibraryGridPagingWindow(config: .init(sortMode: .LAST_READ)) { source }
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "root")
    let screen = LibraryScreenState(input: input, paging: old)
    let observer = Task { try await old.observe() }
    let replacement = Task { try await next.observe() }
    defer { observer.cancel(); replacement.cancel() }
    try await settle { screen.pagingRetry != nil && next.failure != nil }
    let retry = try #require(screen.pagingRetry)
    screen.update(input, paging: next)
    retry()
    #expect(!old.isLoading && !next.isLoading)
    input.browseContextKey = "another"
    screen.update(input, paging: old)
    retry()
    #expect(!old.isLoading)
    let afterSwitch = try #require(screen.pagingRetry)
    observer.cancel()
    _ = await observer.result
    afterSwitch()
    #expect(!old.isLoading)
    #expect(source.state.withLock { $0.requests.count } == 2)
  }

  @Test func catalogRetryOnlyAppliesToTheOriginalConnectedEmptyRoot() {
    let calls = Mutex(0)
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "root")
    input.refreshAction = .init(enabled: true, refreshing: false) {
      calls.withLock { $0 += 1 }
    }
    let screen = LibraryScreenState(input: input)
    #expect(screen.catalogRetry == nil)
    input.catalogRefreshFailed = true
    screen.update(input)
    let retry = screen.catalogRetry
    retry?()
    #expect(calls.withLock { $0 } == 1)
    #expect(screen.gridHeading()?.count == nil)
    for change in 0..<6 {
      var next = input
      switch change {
      case 0: next.items = [screenItem()]
      case 1: next.searchQuery = "Akira"
      case 2: next.sourceUnreachable = true
      case 3: next.sourceNotConnected = true
      case 4: next.showSortControl = false
      default: next.filters = .init(places: ["Japan"])
      }
      screen.update(next)
      #expect(screen.catalogRetry == nil)
      retry?()
    }
    input.refreshAction?.refreshing = true
    screen.update(input)
    #expect(screen.loading && screen.catalogRetry == nil)
    input.refreshAction?.refreshing = false
    input.browseContextKey = "other"
    screen.update(input)
    retry?()
    #expect(calls.withLock { $0 } == 1)
  }
}
