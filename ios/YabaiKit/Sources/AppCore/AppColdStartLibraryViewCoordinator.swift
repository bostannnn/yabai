import CoreCommon
import CoreModel
import DataRepository
import FeatureLibrary

@MainActor public final class AppColdStartLibraryViewCoordinator {
  private let orderStore: any ColdStartLibraryOrderStore
  private let seeder: any ColdStartCatalogSeeder
  private let pager: any LibraryGridPager
  public init(
    orderStore: any ColdStartLibraryOrderStore, coldStartCatalogSeeder: any ColdStartCatalogSeeder,
    libraryGridPager: any LibraryGridPager
  ) {
    self.orderStore = orderStore
    seeder = coldStartCatalogSeeder
    pager = libraryGridPager
  }
  public func restore(scope: TaskScope, source: SourceType, updateState: AppUiStateUpdater) {
    guard source != .LOCAL, !scope.isCancelled else { return }
    let ids = orderStore.restore(sourceType: source)
    guard !ids.isEmpty else { return }
    updateState {
      var result = $0
      result.coldStartOrderedItemIdsBySource[source] = ids
      return result
    }
    scope.launch { [seeder] in
      try Task.checkCancellation()
      try await seeder.seedItemsByIds(sourceType: source, orderedItemIds: ids)
    }
  }

  @discardableResult public func startCapture<S: AsyncSequence & Sendable>(
    scope: TaskScope, uiStates: S
  ) -> Task<Void, Error> where S.Element == AppUiState {
    let requests = AsyncThrowingStream<CaptureRequest, Error>.makeStream()
    let capture = OrderCapture(
      store: orderStore, pager: pager, scope: scope, events: requests.continuation)
    return scope.launch {
      let upstream = scope.launch {
        do {
          for try await state in uiStates {
            try Task.checkCancellation()
            if let request = state.captureRequest { requests.continuation.yield(request) }
          }
          try Task.checkCancellation()
          requests.continuation.finish()
        } catch {
          requests.continuation.finish(throwing: error)
          throw error
        }
      }
      defer { upstream.cancel() }
      try await withTaskCancellationHandler {
        do {
          for try await request in requests.stream {
            try Task.checkCancellation()
            await capture.submit(request)
          }
          try Task.checkCancellation()
          try await capture.finish()
        } catch {
          await capture.cancel()
          throw error
        }
      } onCancel: {
        capture.stop.set(true)
      }
    }
  }
}

private enum CaptureRequest: Sendable, Equatable {
  case visible(SourceType, [String])
  case paged(SourceType, LibrarySortMode, ModelStringMap<ItemProgressSummary>?)
  static func == (a: Self, b: Self) -> Bool {
    switch (a, b) {
    case (.visible(let s, let x), .visible(let t, let y)):
      return s == t && x.elementsEqual(y, by: textEquals)
    case (.paged(let s, let x, let p), .paged(let t, let y, let q)):
      return s == t && x == y && p == q
    default: return false
    }
  }
}

extension AppUiState {
  fileprivate var captureRequest: CaptureRequest? {
    guard topLevel == .Library, selectedSource != .LOCAL, isSelectedSourceHydrated,
      !isSeriesBrowseActive
    else { return nil }
    if LibraryPagingFeature.isPageable(self) {
      return .paged(
        selectedSource, selectedLibrarySortMode,
        selectedLibrarySortMode == .LAST_READ ? progressByItemId : nil)
    }
    return visibleItems.isEmpty ? nil : .visible(selectedSource, visibleItems.map(\.id))
  }
}

// Distinct before debounce. A new input only cancels the running SQL lookup once it settles.
@MainActor private final class OrderCapture {
  let store: any ColdStartLibraryOrderStore
  let pager: any LibraryGridPager
  let scope: TaskScope
  let events: AsyncThrowingStream<CaptureRequest, Error>.Continuation
  let stop = CurrentValueFlow(false)
  private var latest: CaptureRequest?
  private var timer: Task<Void, Error>?
  private var lookup: Task<Void, Error>?
  init(
    store: any ColdStartLibraryOrderStore, pager: any LibraryGridPager, scope: TaskScope,
    events: AsyncThrowingStream<CaptureRequest, Error>.Continuation
  ) {
    self.store = store
    self.pager = pager
    self.scope = scope
    self.events = events
  }
  func submit(_ request: CaptureRequest) {
    guard request != latest else { return }
    latest = request
    timer?.cancel()
    timer = scope.launch { [weak self] in
      try await Task.sleep(for: .milliseconds(750))
      try await self?.fire(request)
    }
  }
  func cancel() {
    timer?.cancel()
    lookup?.cancel()
  }
  func finish() async throws {
    if let latest, timer != nil {
      timer?.cancel()
      try fire(latest)
    }
    try await lookup?.value
  }
  private func fire(_ request: CaptureRequest) throws {
    try Task.checkCancellation()
    guard !stop.value else { throw CancellationError() }
    timer = nil
    let previous = lookup
    previous?.cancel()
    lookup = scope.launch { [pager, store, stop, events] in
      // collectLatest cancels and joins its previous action before starting another.
      _ = await previous?.result
      try Task.checkCancellation()
      do {
        let source: SourceType
        let ids: [String]
        switch request {
        case .visible(let selected, let visible):
          source = selected
          ids = visible
        case .paged(let selected, let sort, _):
          source = selected
          ids = try await pager.orderedGridRootIds(
            source: selected, sortMode: sort, limit: COLD_START_LIBRARY_ORDER_LIMIT)
        }
        try await MainActor.run {
          try Task.checkCancellation()
          guard !stop.value, !ids.isEmpty else { return }
          store.save(sourceType: source, orderedItemIds: ids)
        }
      } catch {
        try Task.checkCancellation()
        events.finish(throwing: error)
        throw error
      }
    }
  }
}
