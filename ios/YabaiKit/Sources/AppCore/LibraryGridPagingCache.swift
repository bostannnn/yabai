import CoreCommon
import CoreModel
import DataRepository
import FeatureLibrary

/// The screen calls observe() on the returned window. A retained window keeps its pages across
/// subscriptions. Every source keeps the view it was left in, so going back to it shows its books at once; a write
/// made meanwhile replaces them when the screen observes again. Replacing a view also stops its active repository
/// work even if the old screen is alive.
@MainActor public final class LibraryGridPagingCache {
  private struct ViewKey: Sendable, Hashable {
    let sortMode: LibrarySortMode
    let filters: LibraryFilterState
  }
  private struct CachedView {
    let key: ViewKey
    let window: LibraryGridPagingWindow
    let lifetime: PagingLifetime
  }
  private let scope: TaskScope
  private let pager: any LibraryGridPager
  private var views: [SourceType: CachedView] = [:]
  public init(scope: TaskScope, pager: any LibraryGridPager) {
    self.scope = scope
    self.pager = pager
  }
  public func pagingData(source: SourceType, sortMode: LibrarySortMode, filters: LibraryFilterState)
    -> LibraryGridPagingWindow
  {
    let key = ViewKey(sortMode: sortMode, filters: filters)
    if let view = views[source], view.key == key { return view.window }
    views[source]?.lifetime.cancel()
    let lifetime = PagingLifetime(parent: scope)
    let paging = pager.gridRootsPagingData(source: source, sortMode: sortMode, filters: filters)
    let c = paging.config
    let window = LibraryGridPagingWindow(
      config: .init(
        pageSize: c.pageSize, prefetchDistance: c.prefetchDistance,
        enablePlaceholders: c.enablePlaceholders, initialLoadSize: c.initialLoadSize,
        maxSize: c.maxSize, jumpThreshold: c.jumpThreshold)
    ) {
      let source = try await lifetime.run { try await paging.makeSource() }
      return try await GridSource(source: source, lifetime: lifetime)
    }
    views[source] = CachedView(key: key, window: window, lifetime: lifetime)
    return window
  }
}

private final class GridSource: FeatureLibrary.LibraryGridRootsPagingSource {
  let source: DataRepository.LibraryGridRootsPagingSource
  let lifetime: PagingLifetime
  private enum Status { case registering, watching, ended }
  private let status = CurrentValueFlow(Status.registering)
  private let observation: Task<Void, Error>

  init(source: DataRepository.LibraryGridRootsPagingSource, lifetime: PagingLifetime) async throws {
    self.source = source
    self.lifetime = lifetime
    // One observation per generation. Register before loading, and remember the first write
    // even if the screen has left or is cancelled while handling that write.
    observation = lifetime.scope.launch { [status] in
      defer { status.set(.ended) }
      try Task.checkCancellation()
      var events = source.invalidations().makeAsyncIterator()
      guard try await events.next() != nil else { throw CancellationError() }
      status.set(.watching)
      guard try await events.next() != nil else { throw CancellationError() }
      try Task.checkCancellation()
    }
    _ = try await status.first { $0 != .registering }
    try Task.checkCancellation()
    if status.value == .ended { try await observation.value }
  }
  deinit { observation.cancel() }

  func load(key: Int?, loadSize: Int) async throws -> FeatureLibrary.LibraryGridRootsPage {
    let page = try await lifetime.run { [source] in
      try await source.load(key: key, loadSize: loadSize)
    }
    return .init(
      data: page.data, prevKey: page.prevKey, nextKey: page.nextKey, itemsBefore: page.itemsBefore,
      itemsAfter: page.itemsAfter)
  }
  func invalidations() -> AsyncThrowingStream<Void, Error> {
    lifetime.stream { [status, observation] output in
      // Each screen expects its own initial event, followed by any pending invalidation.
      output.yield(())
      _ = try await status.first { $0 == .ended }
      try Task.checkCancellation()
      try await observation.value
      output.yield(())
    }
  }
}

private final class PagingLifetime: Sendable {
  let scope = TaskScope()
  private let link: Task<Void, Error>
  init(parent: TaskScope) {
    let signal = AsyncStream<Void>.makeStream()
    link = parent.launch { [scope] in
      await withTaskCancellationHandler {
        for await _ in signal.stream {}
      } onCancel: {
        scope.cancel()
      }
    }
  }
  deinit { cancel() }
  func cancel() {
    link.cancel()
    scope.cancel()
  }

  func stream<T: Sendable>(
    _ produce: @escaping @Sendable (AsyncThrowingStream<T, Error>.Continuation) async throws -> Void
  ) -> AsyncThrowingStream<T, Error> {
    AsyncThrowingStream { output in
      let task = scope.launch {
        do {
          try Task.checkCancellation()
          try await produce(output)
          try Task.checkCancellation()
          output.finish()
        } catch {
          output.finish(throwing: error)
          throw error
        }
      }
      output.onTermination = { _ in task.cancel() }
    }
  }
  func run<T: Sendable>(_ work: @escaping @Sendable () async throws -> T) async throws -> T {
    let values: AsyncThrowingStream<T, Error> = stream { output in
      let value = try await work()
      try Task.checkCancellation()
      output.yield(value)
    }
    for try await value in values {
      try Task.checkCancellation()
      return value
    }
    throw CancellationError()
  }
}
