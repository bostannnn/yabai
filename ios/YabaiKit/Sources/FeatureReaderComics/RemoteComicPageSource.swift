import CoreCommon
import CoreModel
import DataRepository
import FeatureReaderCore
import Foundation
import Synchronization
import os

public protocol RemoteComicPageDriver: Sendable {
  associatedtype Session: StoredSourceSession
  func activeSessionFor(item: ReadableItem) -> Session?
  func downloadPageBytes(session: Session, item: ReadableItem, page: ComicPageSpec) async throws -> Data?
  var pagePreviewStrategy: RemoteComicPagePreviewStrategy { get }
  func downloadPagePreviewBytes(session: Session, item: ReadableItem, page: ComicPageSpec) async throws -> Data?
  func onReaderContentFailure(item: ReadableItem, error: any Error)
}
extension RemoteComicPageDriver {
  public var pagePreviewStrategy: RemoteComicPagePreviewStrategy { .CachedPageImage }
  public func downloadPagePreviewBytes(session: Session, item: ReadableItem, page: ComicPageSpec) async throws -> Data? { nil }
  public func onReaderContentFailure(item: ReadableItem, error: any Error) {}
}
public enum RemoteComicPreviewByteSource: String, Sendable {
  case DedicatedPreview = "dedicated", CachedPage = "cached-page", PageImage = "page-image"
  public var cacheKeyToken: String { rawValue }
}
public enum RemoteComicPagePreviewStrategy: Sendable {
  case CachedPageImage, DedicatedPreview, PageImagePreview
  public var visibleByteSource: RemoteComicPreviewByteSource {
    switch self { case .CachedPageImage: .CachedPage; case .DedicatedPreview: .DedicatedPreview; case .PageImagePreview: .PageImage }
  }
  public var observableByteSources: [RemoteComicPreviewByteSource] { [visibleByteSource] }
  public var prefetchesDedicatedPreviewBytes: Bool { self == .DedicatedPreview }
  public var canUseCachedPagePreviewMetadata: Bool { self == .CachedPageImage }
}

/// One caller's cancellable wait, independent of the lifetime of the shared request.
private final class RemoteByteWaiter: Sendable {
  private struct State {
    var result: Result<Data?, any Error>?
    var continuation: CheckedContinuation<Data?, any Error>?
  }
  private let state = Mutex(State())
  func install(_ continuation: CheckedContinuation<Data?, any Error>) {
    let result: Result<Data?, any Error>? = state.withLock { state in
      if let result = state.result { return result }
      state.continuation = continuation; return Optional<Result<Data?, any Error>>.none
    }
    if let result { continuation.resume(with: result) }
  }
  func finish(_ result: Result<Data?, any Error>) {
    let continuation = state.withLock { state in
      guard state.result == nil else { return Optional<CheckedContinuation<Data?, any Error>>.none }
      state.result = result
      let continuation = state.continuation; state.continuation = nil; return continuation
    }
    continuation?.resume(with: result)
  }
}
private final class RemoteInFlightByteRequest: Sendable {
  let priority: ComicPageLoadPriority
  private struct State {
    var task: Task<Void, any Error>?
    var cancelled = false
    var result: Result<Data?, any Error>?
    var waiters: [UUID: RemoteByteWaiter] = [:]
    var completionWaiterCount = 0
  }
  private let state = Mutex(State())
  init(priority: ComicPageLoadPriority) { self.priority = priority }
  func install(_ task: Task<Void, any Error>) {
    let cancelled = state.withLock { $0.task = task; return $0.cancelled }
    if cancelled { task.cancel() }
  }
  func cancel() {
    let task = state.withLock { $0.cancelled = true; return $0.task }
    task?.cancel()
    finish(.failure(CancellationError()))
  }
  func finish(_ result: Result<Data?, any Error>) {
    let (waiters, result) = state.withLock { state in
      let final: Result<Data?, any Error> = state.cancelled ? .failure(CancellationError()) : result
      if state.result != nil { return ([RemoteByteWaiter](), final) }
      // Publishing cancellation wakes ordinary awaiters before the download has unwound.
      // Keep its task handle so an owning warm can still join the actual completion.
      state.result = final
      let waiters = Array(state.waiters.values); state.waiters.removeAll(); return (waiters, final)
    }
    waiters.forEach { $0.finish(result) }
  }
  var waiterCount: Int { state.withLock { $0.waiters.count } }
  var completionWaiterCount: Int { state.withLock { $0.completionWaiterCount } }
  func waitForCompletion() async {
    let task = state.withLock { $0.completionWaiterCount += 1; return $0.task }
    defer { state.withLock { $0.completionWaiterCount -= 1 } }
    // Task.result waits through cancellation cleanup even when this caller is cancelled.
    // Neither the request lock nor the source lock is held across this await.
    _ = await task?.result
  }
  func value() async throws -> Data? {
    let id = UUID(), waiter = RemoteByteWaiter()
    return try await withTaskCancellationHandler {
      try Task.checkCancellation()
      let result: Result<Data?, any Error>? = state.withLock { state in
        if let result = state.result { return result }
        state.waiters[id] = waiter; return Optional<Result<Data?, any Error>>.none
      }
      defer { _ = state.withLock { $0.waiters.removeValue(forKey: id) } }
      if let result { waiter.finish(result) }
      let value = try await withCheckedThrowingContinuation { waiter.install($0) }
      try Task.checkCancellation(); return value
    } onCancel: { waiter.finish(.failure(CancellationError())) }
  }
}
private struct RemoteComicPageByteRequestKey: Hashable { let cacheKey: [UInt16]; let generation: Int32 }
private struct PreviewPrefetchJob { let id: UUID; let priorityPageIndex: Int; let job: Task<Void, any Error> }
private let PagePreviewCacheVersion = "v4"

/// A separate cursor for each collector, with no producer task or download-scope lifetime.
private actor RemotePreviewVersionCursor {
  private var iterator: CurrentValueFlow<ModelStringMap<Int64>>.AsyncIterator
  private let keys: ModelStringSet
  private var previous: Int64?
  init(_ iterator: CurrentValueFlow<ModelStringMap<Int64>>.AsyncIterator, keys: ModelStringSet) {
    self.iterator = iterator; self.keys = keys
  }
  func next() async throws -> Int64? {
    var iterator = self.iterator
    defer { self.iterator = iterator }
    while let versions = try await iterator.next(isolation: self) {
      let value = keys.reduce(Int64(0)) { $0 &+ (versions[$1] ?? 0) }
      if previous != value { previous = value; return value }
    }
    return nil
  }
}

public final class RemoteComicPageSource<Driver: RemoteComicPageDriver>: ComicPageSource, Sendable {
  private let sourceType: SourceType
  private let supportedFormats: Set<FormatType>
  private let missingSessionMessage: String
  private let scope: TaskScope
  private let previewStore: PersistentComicPagePreviewStore?
  private let readerWorkCoordinator: ReaderWorkCoordinator
  private let driver: Driver
  private let memory = ComicPageMemoryCaches()
  private let cacheGeneration = Atomic<Int32>(0)
  private struct Requests {
    var pages: [RemoteComicPageByteRequestKey: RemoteInFlightByteRequest] = [:]
    var previews: [RemoteComicPageByteRequestKey: RemoteInFlightByteRequest] = [:]
  }
  private let requests = Mutex(Requests())
  private let prefetchJobs: ComicPagePrefetchJobs
  private let previewPrefetchJobs = Mutex<[[UInt16]: PreviewPrefetchJob]>([:])
  private let previewVersionByCacheKeyFlow = CurrentValueFlow<ModelStringMap<Int64>>([:])
  private let logger = Logger(subsystem: "com.example.unifiedreader", category: "RemoteComicPageSource")
  public init(sourceType: SourceType, supportedFormats: Set<FormatType>, missingSessionMessage: String,
    scope: TaskScope, previewStore: PersistentComicPagePreviewStore? = nil,
    readerWorkCoordinator: ReaderWorkCoordinator = ReaderWorkCoordinator(), driver: Driver) {
    self.sourceType = sourceType; self.supportedFormats = supportedFormats
    self.missingSessionMessage = missingSessionMessage; self.scope = scope; self.previewStore = previewStore
    self.readerWorkCoordinator = readerWorkCoordinator; self.driver = driver
    prefetchJobs = ComicPagePrefetchJobs(scope: scope)
  }
  var pendingByteWaiterCount: Int { requests.withLock { $0.pages.values.reduce(0) { $0 + $1.waiterCount } } }
  var previewPrefetchJobCount: Int { previewPrefetchJobs.withLock { $0.count } }
  var pendingPreviewByteWaiterCount: Int { requests.withLock { $0.previews.values.reduce(0) { $0 + $1.waiterCount } } }
  var pendingPreviewCompletionWaiterCount: Int { requests.withLock { $0.previews.values.reduce(0) { $0 + $1.completionWaiterCount } } }
  var pendingPreviewPrefetchWaiterCount: Int { memory.previewPrefetchSemaphore.queuedWaiterCount }
  private var generation: Int32 { cacheGeneration.load(ordering: .sequentiallyConsistent) }
  public func getPages(item: ReadableItem) -> [ComicPageSpec] {
    guard item.sourceType == sourceType, supportedFormats.contains(item.format), let count = item.pageCount else { return [] }
    return (0..<max(0, count)).map { .init(id: String($0), pageIndex: $0, contentDescription: "\(item.libraryDisplayLabel()) page \($0 + 1)") }
  }
  public func observePagePreviewVersion(item: ReadableItem, pages: [ComicPageSpec], options: ComicPagePreviewOptions) -> ModelFlow<Int64> {
    guard let session = driver.activeSessionFor(item: item) else {
      return ModelFlow { AsyncThrowingStream { $0.yield(0); $0.finish() } }
    }
    let keys = ModelStringSet(pages.flatMap { page in
      driver.pagePreviewStrategy.observableByteSources.map {
        pagePreviewCacheKey(pageCacheKey: key(session, item, page), options: options, byteSource: $0)
      }
    })
    return ModelFlow { [self] in
      let cursor = RemotePreviewVersionCursor(previewVersionByCacheKeyFlow.makeAsyncIterator(), keys: keys)
      return AsyncThrowingStream(unfolding: { try await cursor.next() })
    }
  }
  @concurrent public func loadPageMetadata(item: ReadableItem, page: ComicPageSpec) async throws -> ComicPageMetadata? {
    guard let session = driver.activeSessionFor(item: item) else { return nil }
    let cacheKey = key(session, item, page), requestGeneration = generation
    if let value = memory.pageMetadataCache[cacheKey] { return value }
    try await readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
    return try await memory.metadataLoadSemaphore.withPermit { [self] in
      try await readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
      if let value = memory.pageMetadataCache[cacheKey] { return value }
      let bytes: Data?
      do { bytes = try await fetchPageBytes(item: item, page: page, cacheKey: cacheKey, priority: .Prefetch) }
      catch { try Task.checkCancellation(); if error is CancellationError { return nil }; throw error }
      guard let bytes, let metadata = decodeComicPageMetadata(bytes: bytes) else { return nil }
      if generation == requestGeneration { memory.pageMetadataCache.put(cacheKey, metadata) }
      return metadata
    }
  }
  @concurrent public func loadPageImage(item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority) async throws -> ComicPageLoadResult {
    guard item.sourceType == sourceType else { return .failure("Unsupported source.") }
    guard let session = driver.activeSessionFor(item: item) else { return .failure(missingSessionMessage) }
    let cacheKey = key(session, item, page), requestGeneration = generation
    if let value = memory.pageBitmapCache[cacheKey] { return value }
    if priority == .Visible { cancelBestEffortWorkForVisibleLoad() }
    let started = ContinuousClock.now
    if priority == .Visible { logger.debug("Visible page load start item=\(item.id) page=\(page.pageIndex).") }
    var tracedResult: ComicPageLoadResult?
    defer {
      if priority == .Visible {
        let label = tracedResult.map { $0.image == nil ? "failure" : "success" } ?? "cancelled"
        logger.debug("Visible page load finish item=\(item.id) page=\(page.pageIndex) result=\(label) duration=\(milliseconds(since: started))ms.")
      }
    }
    let operation: @Sendable () async throws -> ComicPageLoadResult = { [self] in
      do { return try await loadPageImageWithPriority(item: item, page: page, cacheKey: cacheKey, requestGeneration: requestGeneration, priority: priority) }
      catch {
        try Task.checkCancellation()
        guard error is CancellationError else { throw error }
        return .failure(priority == .Visible ? "Page load was interrupted." : "Page prefetch was interrupted.")
      }
    }
    let result: ComicPageLoadResult
    if priority == .Visible { result = try await readerWorkCoordinator.runVisiblePageLoad(itemId: item.id, block: operation) }
    else { try await readerWorkCoordinator.awaitReaderBestEffortWorkAllowed(); result = try await operation() }
    tracedResult = result
    if result.image != nil, generation == requestGeneration { memory.pageBitmapCache.put(cacheKey, result) }
    return result
  }
  private func loadPageImageWithPriority(item: ReadableItem, page: ComicPageSpec, cacheKey: String, requestGeneration: Int32, priority: ComicPageLoadPriority) async throws -> ComicPageLoadResult {
    try await memory.semaphoreFor(priority).withPermit { [self] in
      if priority == .Prefetch { try await readerWorkCoordinator.awaitReaderBestEffortWorkAllowed() }
      if let value = memory.pageBitmapCache[cacheKey] { return value }
      guard let bytes = try await fetchPageBytes(item: item, page: page, cacheKey: cacheKey, priority: priority) else { return .failure("Unable to load this page.") }
      if let metadata = decodeComicPageMetadata(bytes: bytes), generation == requestGeneration { memory.pageMetadataCache.put(cacheKey, metadata) }
      return decodeComicPageImage(bytes: bytes) ?? .failure("Unable to decode this page.")
    }
  }
  @concurrent public func loadPagePreview(item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions) async throws -> ComicPagePreviewResult {
    guard item.sourceType == sourceType, let session = driver.activeSessionFor(item: item) else { return .unavailable }
    let cacheKey = key(session, item, page), byteSource = driver.pagePreviewStrategy.visibleByteSource
    let previewKey = pagePreviewCacheKey(pageCacheKey: cacheKey, options: options, byteSource: byteSource)
    let requestGeneration = generation
    if let value = memory.pagePreviewCache[previewKey] { return value }
    try await readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
    let result: ComicPagePreviewResult = try await memory.previewLoadSemaphore.withPermit { [self] in
      try await readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
      if let value = memory.pagePreviewCache[previewKey] { return value }
      let bytes: Data?
      do { bytes = try await fetchPreviewBytes(item: item, page: page, pageKey: cacheKey, previewKey: previewKey, byteSource: byteSource) }
      catch { try Task.checkCancellation(); if error is CancellationError { return .unavailable }; throw error }
      guard let bytes else { return .unavailable }
      if byteSource != .DedicatedPreview, let metadata = decodeComicPageMetadata(bytes: bytes), generation == requestGeneration { memory.pageMetadataCache.put(cacheKey, metadata) }
      return try decodeComicPagePreview(bytes: bytes, options: options) ?? .unavailable
    }
    if result.image != nil, generation == requestGeneration {
      memory.pagePreviewCache.put(previewKey, result)
      if byteSource != .DedicatedPreview { increment(previewKey) }
    }
    return result
  }
  public func loadPagePreviewMetadata(item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions) async throws -> ComicPageMetadata? {
    guard driver.pagePreviewStrategy.canUseCachedPagePreviewMetadata else { return nil }
    return try await loadCachedPagePreviewMetadata(item: item, page: page, options: options)
  }
  @concurrent public func loadCachedPagePreviewMetadata(item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions) async throws -> ComicPageMetadata? {
    guard item.sourceType == sourceType, let session = driver.activeSessionFor(item: item) else { return nil }
    let cacheKey = key(session, item, page)
    if let value = memory.pageMetadataCache[cacheKey] { return value }
    guard driver.pagePreviewStrategy.canUseCachedPagePreviewMetadata else { return nil }
    let previewKey = pagePreviewCacheKey(pageCacheKey: cacheKey, options: options, byteSource: .CachedPage)
    var bytes = memory.previewBytesCache[previewKey]
    if bytes == nil { bytes = try await previewStore?.readBytes(key: previewKey) }
    guard let bytes else { return nil }
    memory.previewBytesCache.put(previewKey, bytes)
    let metadata = decodeComicPageMetadata(bytes: bytes)
    if let metadata { memory.pageMetadataCache.put(cacheKey, metadata) }
    return metadata
  }
  private func fetchPreviewBytes(item: ReadableItem, page: ComicPageSpec, pageKey: String, previewKey: String, byteSource: RemoteComicPreviewByteSource) async throws -> Data? {
    switch byteSource {
    case .DedicatedPreview: return try await fetchDedicatedPreviewBytes(item: item, page: page, previewKey: previewKey, requestGeneration: generation, warm: false)
    case .CachedPage:
      if let value = memory.pageBytesCache[pageKey] { return value }
      let requestKey = RemoteComicPageByteRequestKey(cacheKey: textKey(pageKey), generation: generation)
      let (cached, request) = requests.withLock { (memory.pageBytesCache[pageKey], $0.pages[requestKey]) }
      if let cached { return cached }; return try await request?.value()
    case .PageImage: return try await fetchPageBytes(item: item, page: page, cacheKey: pageKey, priority: .Prefetch)
    }
  }
  private func downloadAndCache(item: ReadableItem, page: ComicPageSpec, cacheKey: String, requestGeneration: Int32, preview: Bool) async throws -> Data? {
    let bytes: Data?
    do {
      guard let session = driver.activeSessionFor(item: item) else { return nil }
      if preview { bytes = try await driver.downloadPagePreviewBytes(session: session, item: item, page: page) }
      else { bytes = try await driver.downloadPageBytes(session: session, item: item, page: page) }
    } catch {
      try Task.checkCancellation()
      if error is CancellationError { throw error }
      if !preview { driver.onReaderContentFailure(item: item, error: error) }
      bytes = nil
    }
    try Task.checkCancellation()
    if let bytes, generation == requestGeneration {
      requests.withLock { _ in
        if generation == requestGeneration { (preview ? memory.previewBytesCache : memory.pageBytesCache).put(cacheKey, bytes) }
      }
      if preview { try await previewStore?.writeBytes(key: cacheKey, bytes: bytes); increment(cacheKey) }
    }
    return bytes
  }
  private func sharedRequest(item: ReadableItem, page: ComicPageSpec, key: RemoteComicPageByteRequestKey, cacheKey: String, preview: Bool) -> (RemoteInFlightByteRequest, Bool) {
    requests.withLock { state in
      if let bytes = (preview ? memory.previewBytesCache : memory.pageBytesCache)[cacheKey] {
        let cached = RemoteInFlightByteRequest(priority: .Prefetch)
        cached.finish(.success(bytes))
        return (cached, false)
      }
      if let request = (preview ? state.previews : state.pages)[key] { return (request, false) }
      let request = RemoteInFlightByteRequest(priority: .Prefetch)
      if preview { state.previews[key] = request } else { state.pages[key] = request }
      let task = scope.launch { [self] in
        requests.withLock { _ in () }
        let result: Result<Data?, any Error> = await withTaskCancellationHandler {
          do {
            try Task.checkCancellation()
            return .success(try await downloadAndCache(item: item, page: page, cacheKey: cacheKey, requestGeneration: key.generation, preview: preview))
          } catch { return .failure(error) }
        } onCancel: { request.finish(.failure(CancellationError())) }
        requests.withLock { state in
          if preview { if state.previews[key] === request { state.previews[key] = nil } }
          else if state.pages[key] === request { state.pages[key] = nil }
        }
        request.finish(result)
      }
      request.install(task)
      return (request, true)
    }
  }
  private func fetchPageBytes(item: ReadableItem, page: ComicPageSpec, cacheKey: String, priority: ComicPageLoadPriority) async throws -> Data? {
    if let bytes = memory.pageBytesCache[cacheKey] { return bytes }
    let requestGeneration = generation, requestKey = RemoteComicPageByteRequestKey(cacheKey: textKey(cacheKey), generation: generation)
    if priority == .Visible {
      let (cached, existing) = requests.withLock { state in
        let cached = memory.pageBytesCache[cacheKey]
        let existing = state.pages[requestKey]
        if cached == nil, existing?.priority == .Prefetch { state.pages[requestKey] = nil }
        return (cached, existing)
      }
      if let cached { return cached }
      if let existing {
        if existing.priority == .Prefetch { existing.cancel() } else { return try await existing.value() }
      }
      return try await downloadAndCache(item: item, page: page, cacheKey: cacheKey, requestGeneration: requestGeneration, preview: false)
    }
    let (request, _) = sharedRequest(item: item, page: page, key: requestKey, cacheKey: cacheKey, preview: false)
    return try await request.value()
  }
  private func fetchDedicatedPreviewBytes(item: ReadableItem, page: ComicPageSpec, previewKey: String, requestGeneration: Int32, warm: Bool) async throws -> Data? {
    if let bytes = memory.previewBytesCache[previewKey] { return bytes }
    if let bytes = try await previewStore?.readBytes(key: previewKey) { memory.previewBytesCache.put(previewKey, bytes); return bytes }
    let key = RemoteComicPageByteRequestKey(cacheKey: textKey(previewKey), generation: requestGeneration)
    let (request, created) = sharedRequest(item: item, page: page, key: key, cacheKey: previewKey, preview: true)
    if warm {
      return try await withTaskCancellationHandler {
        do { return try await request.value() }
        catch {
          // Kotlin's coroutineScope does not leave an owned child behind when cancelled.
          // A warm joining someone else's request neither cancels nor joins its task.
          if created && Task.isCancelled {
            request.cancel()
            await request.waitForCompletion()
          }
          throw error
        }
      } onCancel: { if created { request.cancel() } }
    }
    do { return try await request.value() }
    catch { try Task.checkCancellation(); if error is CancellationError { return nil }; throw error }
  }
  private func increment(_ key: String) { previewVersionByCacheKeyFlow.update { $0[key] = ($0[key] ?? 0) &+ 1 } }
  private func cancelBestEffortWorkForVisibleLoad() { cancelRequests(onlyPrefetch: true); cancelAllPrefetches() }
  private func cancelRequests(onlyPrefetch: Bool) {
    let cancelled = requests.withLock { state in
      let pages = state.pages.filter { !onlyPrefetch || $0.value.priority == .Prefetch }
      let previews = state.previews.filter { !onlyPrefetch || $0.value.priority == .Prefetch }
      for key in pages.keys { state.pages[key] = nil }; for key in previews.keys { state.previews[key] = nil }
      return Array(pages.values) + Array(previews.values)
    }
    cancelled.forEach { $0.cancel() }
  }
  private func cancelAllPrefetches() {
    prefetchJobs.cancelAll()
    let jobs = previewPrefetchJobs.withLock { let jobs = Array($0.values); $0.removeAll(); return jobs }
    jobs.forEach { $0.job.cancel() }
  }
  public func clear() {
    _ = cacheGeneration.wrappingAdd(1, ordering: .sequentiallyConsistent)
    memory.evictAll(); cancelRequests(onlyPrefetch: false); cancelAllPrefetches()
  }
  public func trimMemoryCaches(request: ReaderMemoryTrimRequest) {
    if request.mode == .ClearAll { clear(); return }
    _ = cacheGeneration.wrappingAdd(1, ordering: .sequentiallyConsistent)
    cancelBestEffortWorkForVisibleLoad()
    let keys = retainedPageCacheKeys(request.retention)
    memory.trimForMemory(retainPage: keys.isEmpty ? nil : { keys.contains($0) })
  }
  private func retainedPageCacheKeys(_ retention: ReaderPageCacheRetention?) -> ModelStringSet {
    guard let retention, retention.item.sourceType == sourceType, let session = driver.activeSessionFor(item: retention.item) else { return [] }
    return ModelStringSet(retention.pageIds.map { pageCacheKey(baseUrl: session.baseUrl, itemKey: cacheIdentityKey(retention.item), pageId: $0) })
  }
  public func prefetchAround(item: ReadableItem, settledPageIndex: Int, pageCount: Int) {
    guard let window = try? ComicPagePrefetchWindow() else { return }
    prefetchAround(item: item, settledPageIndex: settledPageIndex, pageCount: pageCount, window: window)
  }
  public func prefetchAround(item: ReadableItem, settledPageIndex: Int, pageCount: Int, window: ComicPagePrefetchWindow) {
    guard item.sourceType == sourceType, pageCount > 1, let session = driver.activeSessionFor(item: item) else { return }
    let pages = getPages(item: item)
    let targets: [(String, @Sendable () async throws -> Void)] = window.candidateIndexes(settledPageIndex: settledPageIndex, pageCount: min(pageCount, pages.count)).map { index in
      let page = pages[index]
      return (key(session, item, page), { [self] in _ = try await loadPageImage(item: item, page: page, priority: .Prefetch) })
    }
    prefetchJobs.retarget(targets: targets, isCached: { memory.pageBitmapCache[$0] != nil })
  }
  public func prefetchPagePreviews(item: ReadableItem, pages: [ComicPageSpec], options: ComicPagePreviewOptions, priorityPageIndex: Int?) {
    guard driver.pagePreviewStrategy.prefetchesDedicatedPreviewBytes, item.sourceType == sourceType, !pages.isEmpty, let session = driver.activeSessionFor(item: item) else { return }
    let key = textKey(pagePreviewPrefetchKey(baseUrl: session.baseUrl, itemKey: cacheIdentityKey(item), options: options))
    let priority = priorityPageIndex ?? -1
    let start = RemoteByteWaiter()
    let (old, created) = previewPrefetchJobs.withLock { jobs -> (PreviewPrefetchJob?, Bool) in
      if let job = jobs[key], job.priorityPageIndex == priority, !job.job.isCancelled { return (nil, false) }
      let old = jobs.removeValue(forKey: key)
      let id = UUID()
      let task = scope.launch { [self] in
        _ = try await withCheckedThrowingContinuation { start.install($0) }
        let started = ContinuousClock.now
        let priorityText = priorityPageIndex.map(String.init) ?? "null"
        logger.debug("Preview prefetch start item=\(item.id) pages=\(pages.count) priorityPage=\(priorityText).")
        defer {
          logger.debug("Preview prefetch finish item=\(item.id) duration=\(milliseconds(since: started))ms.")
          previewPrefetchJobs.withLock { if $0[key]?.id == id { $0[key] = nil } }
        }
        do {
          let pending = sortedByPriority(pages, priorityPageIndex), next = Mutex(0)
          try await withThrowingTaskGroup(of: Void.self) { group in
            for _ in 0..<min(ComicPageLoaderCacheSizing.PREVIEW_LOAD_CONCURRENCY, pending.count) {
              group.addTask { [self] in
                while true {
                  let index = next.withLock { let index = $0; $0 += 1; return index }
                  guard index < pending.count else { return }
                  let page = pending[index]
                  let previewKey = pagePreviewCacheKey(pageCacheKey: self.key(session, item, page), options: options, byteSource: .DedicatedPreview)
                  if memory.previewBytesCache[previewKey] == nil {
                    try await memory.previewPrefetchSemaphore.withPermit { [self] in
                      try await readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
                      _ = try await fetchDedicatedPreviewBytes(item: item, page: page, previewKey: previewKey, requestGeneration: generation, warm: true)
                    }
                  }
                }
              }
            }
            try await group.waitForAll(); try Task.checkCancellation()
          }
        } catch { if !Task.isCancelled && !(error is CancellationError) { throw error } }
      }
      jobs[key] = PreviewPrefetchJob(id: id, priorityPageIndex: priority, job: task)
      return (old, true)
    }
    if created { old?.job.cancel(); start.finish(.success(nil)) }
  }
  private func key(_ session: Driver.Session, _ item: ReadableItem, _ page: ComicPageSpec) -> String {
    pageCacheKey(baseUrl: session.baseUrl, itemKey: cacheIdentityKey(item), pageId: page.id)
  }
}
private func milliseconds(since start: ContinuousClock.Instant) -> Int64 {
  let duration = start.duration(to: .now).components
  return duration.seconds * 1000 + duration.attoseconds / 1_000_000_000_000_000
}
func cacheIdentityKey(_ item: ReadableItem) -> String {
  [item.sourceType.rawValue, item.id, item.remoteId ?? "", item.remoteFileId ?? "", item.remoteFileType ?? "", item.pageCount.map(String.init) ?? ""].joined(separator: "::")
}
func pageCacheKey(baseUrl: String, itemKey: String, pageId: String) -> String {
  var base = baseUrl
  while base.utf16.last == 47 { base.removeLast() }
  return "\(base)::\(itemKey)::\(pageId)"
}
func pagePreviewCacheKey(pageCacheKey: String, options: ComicPagePreviewOptions, byteSource: RemoteComicPreviewByteSource) -> String {
  "\(pageCacheKey)::preview:\(PagePreviewCacheVersion):\(byteSource.cacheKeyToken):\(options.targetLongEdge):\(options.maxPixelCount)"
}
func pagePreviewPrefetchKey(baseUrl: String, itemKey: String, options: ComicPagePreviewOptions) -> String {
  pageCacheKey(baseUrl: baseUrl, itemKey: itemKey, pageId: "preview-prefetch:\(options.targetLongEdge):\(options.maxPixelCount)")
}
func sortedByPriority(_ pages: [ComicPageSpec], _ priority: Int?) -> [ComicPageSpec] {
  guard let priority else { return pages }
  return pages.sorted { a, b in
    let first = abs(a.pageIndex - priority), second = abs(b.pageIndex - priority)
    return first == second ? a.pageIndex < b.pageIndex : first < second
  }
}
