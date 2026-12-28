import CoreModel
import Observation
import OSLog

/// The app adapts DataRepository's source here. The feature has no repository dependency.
public protocol LibraryGridRootsPagingSource: Sendable {
  func load(key: Int?, loadSize: Int) async throws -> LibraryGridRootsPage
  /// Like the repository observation, the first event is the initial generation.
  func invalidations() -> AsyncThrowingStream<Void, Error>
}
public struct LibraryGridRootsPage: Sendable {
  public let data: [ReadableItem]
  public let prevKey: Int?
  public let nextKey: Int?
  public let itemsBefore: Int
  public let itemsAfter: Int
  public init(data: [ReadableItem], prevKey: Int?, nextKey: Int?, itemsBefore: Int, itemsAfter: Int)
  {
    self.data = data
    self.prevKey = prevKey
    self.nextKey = nextKey
    self.itemsBefore = itemsBefore
    self.itemsAfter = itemsAfter
  }
}
extension Array where Element == LibraryGridRootsPage {
  func gridSlot(at absolute: Int, pageSize: Int) -> ArraySlice<ReadableItem> {
    guard pageSize > 0, let first, let last, absolute >= first.itemsBefore,
      absolute - last.itemsBefore < last.data.count else { return [] }
    // The initial load can span several ordinary pages. Appends after it are fixed-size.
    let afterFirst = absolute - first.itemsBefore - first.data.count
    let guess = afterFirst < 0 ? 0 : 1 + afterFirst / pageSize
    if indices.contains(guess) {
      let page = self[guess]
      let row = absolute - page.itemsBefore
      if page.data.indices.contains(row) { return page.data[row...row] }
    }
    // A prepend, gap or short page can move the boundaries. Search the sorted starts.
    var low = 0
    var high = count
    while low < high {
      let mid = low + (high - low) / 2
      if self[mid].itemsBefore <= absolute { low = mid + 1 } else { high = mid }
    }
    guard low > 0 else { return [] }
    let page = self[low - 1]
    let row = absolute - page.itemsBefore
    return page.data.indices.contains(row) ? page.data[row...row] : []
  }
}

public struct LibraryGridPagingConfig: Hashable, Sendable {
  public let pageSize: Int
  public let prefetchDistance: Int
  public let enablePlaceholders: Bool
  public let initialLoadSize: Int
  public let maxSize: Int?
  public let jumpThreshold: Int?
  public init(
    pageSize: Int = 60, prefetchDistance: Int = 60, enablePlaceholders: Bool,
    initialLoadSize: Int = 180, maxSize: Int? = nil, jumpThreshold: Int? = nil
  ) {
    self.pageSize = max(1, pageSize)
    self.prefetchDistance = max(0, prefetchDistance)
    self.enablePlaceholders = enablePlaceholders
    self.initialLoadSize = max(1, initialLoadSize)
    self.maxSize = maxSize
    self.jumpThreshold = jumpThreshold
  }
  public init(sortMode: LibrarySortMode) {
    self.init(
      enablePlaceholders: sortMode.usesAlphabetRail,
      maxSize: sortMode.usesAlphabetRail ? 360 : nil,
      jumpThreshold: sortMode.usesAlphabetRail ? 180 : nil)
  }
}

@MainActor @Observable
public final class LibraryGridPagingWindow {
  public let config: LibraryGridPagingConfig
  public private(set) var pages: [LibraryGridRootsPage] = []
  public private(set) var isRefreshing = true
  public private(set) var isLoading = false
  public private(set) var failure: String?
  public private(set) var anchor = 0
  public private(set) var revision = 0
  @ObservationIgnored private let makeSource:
    @Sendable () async throws -> any LibraryGridRootsPagingSource
  @ObservationIgnored private var source: (any LibraryGridRootsPagingSource)?
  @ObservationIgnored private var sourceEvents: AsyncThrowingStream<Void, Error>?
  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var loadTask: Task<Void, Error>?
  @ObservationIgnored private var loadActive = false
  @ObservationIgnored private var demandedIndex: Int?
  @ObservationIgnored private var observer: LibraryGridPagingObservation?

  /// The catalog changed and the pages on the screen are still those from before.
  @ObservationIgnored private var outdated = false
  @ObservationIgnored private var failedWatch = false
  @ObservationIgnored private var failedRequest: (key: Int?, size: Int, refresh: Bool)?
  public init(
    config: LibraryGridPagingConfig,
    makeSource: @escaping @Sendable () async throws -> any LibraryGridRootsPagingSource
  ) {
    self.config = config
    self.makeSource = makeSource
  }
  // SwiftUI asks for count and individual tiles much more often than pages change.
  // Materialize the contiguous snapshot only for readers that actually need it.
  @ObservationIgnored private var snapshot: [ReadableItem]?
  public var loadedItems: [ReadableItem] {
    if pages.count == 1 { return pages[0].data }
    if let snapshot { return snapshot }
    var items: [ReadableItem] = []
    items.reserveCapacity(pages.reduce(0) { $0 + $1.data.count })
    for page in pages { items.append(contentsOf: page.data) }
    snapshot = items
    return items
  }
  public var loadedStart: Int { pages.first?.itemsBefore ?? 0 }
  public var loadedEnd: Int { (pages.last.map { $0.itemsBefore + $0.data.count }) ?? 0 }
  public private(set) var itemCount = 0
  public var canLoadMore: Bool { pages.last?.nextKey != nil }
  public func item(at index: Int) -> ReadableItem? {
    guard index >= 0, index < itemCount else { return nil }
    let absolute = config.enablePlaceholders ? index : loadedStart + index
    return pages.gridSlot(at: absolute, pageSize: config.pageSize).first
  }
  public func setFirstVisibleIndex(_ index: Int) {
    let next = max(0, config.enablePlaceholders ? index : loadedStart + index)
    if anchor != next { anchor = next }
  }
  public func refresh(invalidated: Bool = false) async throws {
    if invalidated { outdated = true }
    let previousLoad = loadTask
    previousLoad?.cancel()
    generation += 1
    let ticket = generation
    loadActive = true
    isLoading = true
    let task = Task {
      defer {
        if ticket == self.generation { self.isLoading = false; self.loadActive = false }
      }
      _ = await previousLoad?.result
      try Task.checkCancellation()
      try await self.refreshSource(invalidated: invalidated)
      try await self.drainDemand()
    }
    loadTask = task
    observer?.own(task)
    try await task.value
  }
  private func refreshSource(invalidated: Bool) async throws {
    if invalidated {
      source = nil
      sourceEvents = nil
    }
    try await request(
      key: invalidated ? max(0, anchor - config.initialLoadSize / 2) : nil,
      size: config.initialLoadSize, refresh: true)
  }
  /// The observer owns the generation's work. Tile hints never own or cancel a shared load.
  public func observe() async throws {
    // SwiftUI can start the replacement task before the cancelled task has unwound its load.
    while let previous = observer {
      for await _ in previous.completion() {}
      try Task.checkCancellation()
    }
    let lifetime = LibraryGridPagingObservation()
    observer = lifetime
    lifetime.own(loadTask)
    do {
      try await withTaskCancellationHandler {
        // Leaving the grid stops a refresh halfway. It is made up for on the way back.
        if outdated { try await refresh(invalidated: true) } else if source == nil || pages.isEmpty { try await refresh() }
        while !Task.isCancelled {
          if let source {
            // A stream is consumed only once. A retained window subscribes afresh on re-entry.
            let events = sourceEvents ?? source.invalidations()
            sourceEvents = nil
            var iterator = events.makeAsyncIterator()
            do {
              // The first event identifies the generation. The second invalidates it.
              guard try await iterator.next() != nil, try await iterator.next() != nil else { break }
            } catch {
              try Task.checkCancellation()
              if isCancellation(error) { throw CancellationError() }
              // Changes can go unseen until the next watch. Keep the tiles, but never
              // append to them using offsets from before the gap.
              Logger(subsystem: "yabai", category: "Library").error("Grid observation failed")
              outdated = true
              self.source = nil
              failedWatch = true
              demandedIndex = nil
              failedRequest = (max(0, anchor - config.initialLoadSize / 2), config.initialLoadSize, true)
              failure = String(describing: error)
              continue
            }
            try Task.checkCancellation()
            try await refresh(invalidated: true)
          } else {
            // The first factory may fail. Keep the observer alive for access's successful retry.
            var iterator = lifetime.wake.stream.makeAsyncIterator()
            guard await iterator.next() != nil else { break }
          }
        }
        try Task.checkCancellation()
      } onCancel: { lifetime.cancel() }
    } catch {
      await endObservation(lifetime)
      throw error
    }
    await endObservation(lifetime)
  }
  private func endObservation(_ lifetime: LibraryGridPagingObservation) async {
    lifetime.cancel()
    loadTask?.cancel()
    _ = await loadTask?.result
    loadTask = nil
    demandedIndex = nil
    sourceEvents = nil
    observer = nil
    lifetime.finish()
  }
  /// Non-suspending tile hint: only a live observer may start screen load work.
  public func demand(_ index: Int) {
    guard observer != nil, failedRequest == nil || (failedWatch && !loadActive) else { return }
    enqueue(index)
  }
  /// Replay the exact failed page even when the grid has no tiles to send hints.
  func retry() {
    guard observer != nil, !loadActive, failedRequest != nil else { return }
    enqueue(anchor)
  }
  public func access(_ index: Int) async throws {
    enqueue(index)
    try await loadTask?.value
  }
  private func enqueue(_ index: Int) {
    guard index >= 0 else { return }
    // Keep the latest hint while a load is running. An idle, already loaded tile
    // does not need a task or an observable loading-state transition.
    if loadActive { demandedIndex = index; return }
    guard outdated || failedRequest != nil || pages.isEmpty || requestForTile(index) != nil else { return }
    demandedIndex = index
    let ticket = generation
    loadActive = true
    isLoading = true
    let task = Task {
      defer {
        if ticket == self.generation { self.isLoading = false; self.loadActive = false }
      }
      try await self.drainDemand()
    }
    loadTask = task
    observer?.own(task)
  }
  private func drainDemand() async throws {
    while let index = demandedIndex {
      try Task.checkCancellation()
      demandedIndex = nil
      try await serve(index)
    }
  }
  private func serve(_ index: Int) async throws {
    if outdated && source == nil && failedRequest?.refresh != true {
      try await refreshSource(invalidated: true)
      return
    }
    if let failed = failedRequest {
      try await request(key: failed.key, size: failed.size, refresh: failed.refresh)
      return
    }
    if pages.isEmpty {
      try await refreshSource(invalidated: false)
      return
    }
    if let next = requestForTile(index) {
      try await request(key: next.key, size: next.size, refresh: next.refresh)
    }
  }
  private func requestForTile(_ index: Int) -> (key: Int, size: Int, refresh: Bool)? {
    let absolute = config.enablePlaceholders ? index : loadedStart + index
    if let threshold = config.jumpThreshold,
      max(loadedStart - absolute, absolute - (loadedEnd - 1)) > threshold
    {
      return (max(0, absolute - config.initialLoadSize / 2), config.initialLoadSize, true)
    }
    if absolute < loadedStart + config.prefetchDistance, let key = pages.first?.prevKey {
      return (max(0, key - config.pageSize), min(config.pageSize, key), false)
    } else if absolute >= loadedEnd - config.prefetchDistance, let key = pages.last?.nextKey {
      return (key, config.pageSize, false)
    }
    return nil
  }
  private func request(key: Int?, size: Int, refresh: Bool) async throws {
    let ticket = generation
    failedWatch = false
    isLoading = true
    isRefreshing = refresh
    defer {
      if ticket == generation {
        isLoading = false
        isRefreshing = false
      }
    }
    do {
      if source == nil {
        let next = try await makeSource()
        try Task.checkCancellation()
        guard ticket == generation else { return }
        sourceEvents = next.invalidations()
        source = next
        observer?.wake.continuation.yield(())
      }
      try Task.checkCancellation()
      guard let source, ticket == generation else { return }
      var page = try await source.load(key: key, loadSize: size)
      try Task.checkCancellation()
      // A library that became smaller can end before the place that was open.
      if refresh, page.data.isEmpty, (key ?? 0) > 0 {
        page = try await source.load(key: nil, loadSize: size)
        try Task.checkCancellation()
      }
      guard ticket == generation, refresh || self.source != nil else { return }
      snapshot = nil
      if refresh {
        pages = [page]
        // A watch can fail during the load. A complete page is still usable on its
        // own, but the next demand must refresh it before appending anything.
        outdated = self.source == nil
      } else {
        pages.removeAll { $0.itemsBefore == page.itemsBefore }
        pages.append(page)
        pages.sort { $0.itemsBefore < $1.itemsBefore }
      }
      if let maximum = config.maxSize {
        while pages.count > 2 && pages.reduce(0, { $0 + $1.data.count }) > maximum {
          if abs(anchor - loadedStart) > abs(loadedEnd - anchor) {
            pages.removeFirst()
          } else {
            pages.removeLast()
          }
        }
      }
      let count: Int
      if config.enablePlaceholders, let last = pages.last {
        count = last.itemsBefore + last.data.count + last.itemsAfter
      } else {
        count = pages.reduce(0) { $0 + $1.data.count }
      }
      if itemCount != count { itemCount = count }
      if !failedWatch {
        failure = nil
        failedRequest = nil
      }
      revision += 1
    } catch {
      try Task.checkCancellation()
      if error is CancellationError { throw error }
      guard ticket == generation, !failedWatch else { return }
      // A hint queued during a failed load must not immediately repeat it.
      demandedIndex = nil
      failure = String(describing: error)
      failedRequest = (key, size, refresh)
    }
  }
}
