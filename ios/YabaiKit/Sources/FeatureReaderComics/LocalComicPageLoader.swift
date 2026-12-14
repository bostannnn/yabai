import CoreCommon
import CoreModel
import FeatureReaderCore
import Foundation
import Synchronization
import os

private struct LocalPageByteRequestKey: Hashable { let cacheKey: [UInt16]; let generation: Int32 }
private struct LocalPreviewPrefetchJob { let id: UUID; let priorityPageIndex: Int; let job: Task<Void, any Error> }

final class LocalComicPageLoader: Sendable {
  private let comicArchiveCodecs: [any ComicArchiveCodec]
  private let scope: TaskScope
  private let previewStore: PersistentComicPagePreviewStore?
  private let readerWorkCoordinator: ReaderWorkCoordinator
  private let memory = ComicPageMemoryCaches()
  private struct Requests {
    var cacheGenerationByItemId: [[UInt16]: Int32] = [:]
    var baseCacheGeneration: Int32 = 0
    var pages: [LocalPageByteRequestKey: RemoteInFlightByteRequest] = [:]
    var previews: [LocalPageByteRequestKey: RemoteInFlightByteRequest] = [:]
    func generationFor(_ itemId: String) -> Int32 { cacheGenerationByItemId[textKey(itemId)] ?? baseCacheGeneration }
    mutating func advanceAllCacheGenerationsLocked() {
      baseCacheGeneration = max(baseCacheGeneration, cacheGenerationByItemId.values.max() ?? baseCacheGeneration) &+ 1
      cacheGenerationByItemId.removeAll()
    }
  }
  private let requests = Mutex(Requests())
  private let prefetchJobs: ComicPagePrefetchJobs
  private let previewPrefetchJobs = Mutex<[[UInt16]: LocalPreviewPrefetchJob]>([:])
  private let previewVersionByCacheKeyFlow = CurrentValueFlow<ModelStringMap<Int64>>([:])
  private let logger = Logger(subsystem: "com.example.unifiedreader", category: "LocalComicPageLoader")
  init(comicArchiveCodecs: [any ComicArchiveCodec], scope: TaskScope,
    previewStore: PersistentComicPagePreviewStore? = nil, readerWorkCoordinator: ReaderWorkCoordinator = ReaderWorkCoordinator()) {
    self.comicArchiveCodecs = comicArchiveCodecs; self.scope = scope; self.previewStore = previewStore
    self.readerWorkCoordinator = readerWorkCoordinator; prefetchJobs = ComicPagePrefetchJobs(scope: scope)
  }
  var pendingByteWaiterCount: Int { requests.withLock { $0.pages.values.reduce(0) { $0 + $1.waiterCount } } }
  var previewPrefetchJobIDs: [UUID] { previewPrefetchJobs.withLock { $0.values.map(\.id) } }
  var previewPrefetchJobCount: Int { previewPrefetchJobs.withLock { $0.count } }
  private func generationFor(_ itemId: String) -> Int32 { requests.withLock { $0.generationFor(itemId) } }

  @concurrent func loadPageMetadata(item: ReadableItem, record: LocalDocumentRecord, entryName: String) async throws -> ComicPageMetadata? {
    guard let codec = comicArchiveCodecs.first(where: { $0.format == record.format }) else { return nil }
    let key = pageCacheKey(item.id, record, entryName), generation = generationFor(item.id)
    if let cached = memory.pageMetadataCache[key] { return cached }
    try await readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
    return try await memory.metadataLoadSemaphore.withPermit { [self] in
      try await readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
      if let cached = memory.pageMetadataCache[key] { return cached }
      let bytes: Data?
      do { bytes = try await loadEntryBytes(itemId: item.id, cacheKey: key, requestGeneration: generation,
        record: record, codec: codec, entryName: entryName, priority: .Prefetch) }
      catch { try Task.checkCancellation(); if error is CancellationError { return nil }; throw error }
      guard let bytes, let metadata = decodeComicPageMetadata(bytes: bytes) else { return nil }
      if generationFor(item.id) == generation { memory.pageMetadataCache.put(key, metadata) }
      return metadata
    }
  }
  @concurrent func loadPageImage(item: ReadableItem, record: LocalDocumentRecord, entryName: String,
    priority: ComicPageLoadPriority) async throws -> ComicPageLoadResult {
    guard let codec = comicArchiveCodecs.first(where: { $0.format == record.format }) else { return .failure("Unsupported archive format.") }
    let key = pageCacheKey(item.id, record, entryName), generation = generationFor(item.id)
    if let cached = memory.pageBitmapCache[key] { return cached }
    if priority == .Visible { cancelBestEffortWorkForVisibleLoad(itemId: item.id) }
    let start = ContinuousClock.now
    if priority == .Visible { logger.debug("Visible page load start item=\(item.id) entry=\(entryName).") }
    var loadedResult: ComicPageLoadResult?
    defer {
      if priority == .Visible {
        let label = loadedResult.map { $0.image == nil ? "failure" : "success" } ?? "cancelled"
        logger.debug("Visible page load finish item=\(item.id) entry=\(entryName) result=\(label) duration=\(localMilliseconds(since: start))ms.")
      }
    }
    let operation: @Sendable () async throws -> ComicPageLoadResult = { [self] in
      do { return try await loadPageImageWithPriority(itemId: item.id, record: record, codec: codec,
        entryName: entryName, cacheKey: key, requestGeneration: generation, priority: priority) }
      catch {
        try Task.checkCancellation()
        guard error is CancellationError else { throw error }
        return .failure(priority == .Visible ? "Page load was interrupted." : "Page prefetch was interrupted.")
      }
    }
    let result: ComicPageLoadResult
    if priority == .Visible { result = try await readerWorkCoordinator.runVisiblePageLoad(itemId: item.id, block: operation) }
    else { try await readerWorkCoordinator.awaitReaderBestEffortWorkAllowed(); result = try await operation() }
    loadedResult = result
    if result.image != nil, generationFor(item.id) == generation { memory.pageBitmapCache.put(key, result) }
    return result
  }
  private func loadPageImageWithPriority(itemId: String, record: LocalDocumentRecord, codec: any ComicArchiveCodec,
    entryName: String, cacheKey: String, requestGeneration: Int32, priority: ComicPageLoadPriority) async throws -> ComicPageLoadResult {
    try await memory.semaphoreFor(priority).withPermit { [self] in
      if priority == .Prefetch { try await readerWorkCoordinator.awaitReaderBestEffortWorkAllowed() }
      if let cached = memory.pageBitmapCache[cacheKey] { return cached }
      return try await decodePageImage(itemId: itemId, record: record, codec: codec, entryName: entryName,
        cacheKey: cacheKey, requestGeneration: requestGeneration, priority: priority)
    }
  }
  private func decodePageImage(itemId: String, record: LocalDocumentRecord, codec: any ComicArchiveCodec,
    entryName: String, cacheKey: String, requestGeneration: Int32, priority: ComicPageLoadPriority) async throws -> ComicPageLoadResult {
    do {
      guard let bytes = try await loadEntryBytes(itemId: itemId, cacheKey: cacheKey, requestGeneration: requestGeneration,
        record: record, codec: codec, entryName: entryName, priority: priority) else { return .failure("Unable to decode this page.") }
      if let metadata = decodeComicPageMetadata(bytes: bytes), generationFor(itemId) == requestGeneration {
        memory.pageMetadataCache.put(cacheKey, metadata)
      }
      return decodeComicPageImage(bytes: bytes) ?? .failure("Unable to decode this page.")
    } catch {
      try Task.checkCancellation(); if error is CancellationError { throw error }
      logger.warning("Failed to decode page \(entryName) for \(record.displayName): \(String(describing: error))")
      return .failure("Unable to decode this page.")
    }
  }
  @concurrent func loadPagePreview(item: ReadableItem, record: LocalDocumentRecord, entryName: String,
    options: ComicPagePreviewOptions) async throws -> ComicPagePreviewResult {
    guard let codec = comicArchiveCodecs.first(where: { $0.format == record.format }) else { return .unavailable }
    let key = pageCacheKey(item.id, record, entryName), previewKey = pagePreviewCacheKey(key, options)
    let generation = generationFor(item.id)
    if let cached = memory.pagePreviewCache[previewKey] { return cached }
    try await readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
    let result: ComicPagePreviewResult = try await memory.previewLoadSemaphore.withPermit { [self] in
      try await readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
      if let cached = memory.pagePreviewCache[previewKey] { return cached }
      let previewBytes: Data?
      do { previewBytes = try await loadPreviewBytes(itemId: item.id, cacheKey: key, previewCacheKey: previewKey,
        requestGeneration: generation, record: record, codec: codec, entryName: entryName, options: options, priority: .Prefetch) }
      catch { try Task.checkCancellation(); if error is CancellationError { return .unavailable }; throw error }
      if let result = try decodePreviewResult(itemId: item.id, cacheKey: key, requestGeneration: generation, bytes: previewBytes, options: options) { return result }
      let bytes: Data?
      do { bytes = try await loadEntryBytes(itemId: item.id, cacheKey: key, requestGeneration: generation,
        record: record, codec: codec, entryName: entryName, priority: .Prefetch) }
      catch { try Task.checkCancellation(); if error is CancellationError { return .unavailable }; throw error }
      return try decodePreviewResult(itemId: item.id, cacheKey: key, requestGeneration: generation, bytes: bytes, options: options) ?? .unavailable
    }
    if result.image != nil, generationFor(item.id) == generation { memory.pagePreviewCache.put(previewKey, result) }
    return result
  }
  private func decodePreviewResult(itemId: String, cacheKey: String, requestGeneration: Int32,
    bytes: Data?, options: ComicPagePreviewOptions) throws -> ComicPagePreviewResult? {
    guard let bytes else { return nil }
    if let metadata = decodeComicPageMetadata(bytes: bytes), generationFor(itemId) == requestGeneration {
      memory.pageMetadataCache.put(cacheKey, metadata)
    }
    return try decodeComicPagePreview(bytes: bytes, options: options)
  }
  func cachedPageMetadata(item: ReadableItem, record: LocalDocumentRecord, entryName: String) -> ComicPageMetadata? {
    memory.pageMetadataCache[pageCacheKey(item.id, record, entryName)]
  }
  func observePagePreviewVersion(previewCacheKeys: ModelStringSet) -> ModelFlow<Int64> {
    ModelFlow { [self] in
      let cursor = RemotePreviewVersionCursor(previewVersionByCacheKeyFlow.makeAsyncIterator(), keys: previewCacheKeys)
      return AsyncThrowingStream(unfolding: { try await cursor.next() })
    }
  }
  func pagePreviewCacheKeys(item: ReadableItem, record: LocalDocumentRecord, entryNames: [String], options: ComicPagePreviewOptions) -> ModelStringSet {
    ModelStringSet(entryNames.map { pagePreviewCacheKey(pageCacheKey(item.id, record, $0), options) })
  }

  private func readAndCacheEntryBytes(itemId: String, cacheKey: String, requestGeneration: Int32,
    record: LocalDocumentRecord, codec: any ComicArchiveCodec, entryName: String) async throws -> Data? {
    guard let url = URL(string: record.uri) else { return nil }
    let bytes = try await codec.readEntryBytes(archiveURL: url, entryName: entryName)
    try Task.checkCancellation()
    if let bytes, generationFor(itemId) == requestGeneration {
      requests.withLock { state in
        if state.generationFor(itemId) == requestGeneration { memory.pageBytesCache.put(cacheKey, bytes) }
      }
    }
    return bytes
  }
  private func loadEntryBytes(itemId: String, cacheKey: String, requestGeneration: Int32,
    record: LocalDocumentRecord, codec: any ComicArchiveCodec, entryName: String, priority: ComicPageLoadPriority) async throws -> Data? {
    if let cached = memory.pageBytesCache[cacheKey] { return cached }
    let key = LocalPageByteRequestKey(cacheKey: textKey(cacheKey), generation: requestGeneration)
    let read: @Sendable () async throws -> Data? = { [self] in
      try await readAndCacheEntryBytes(itemId: itemId, cacheKey: cacheKey, requestGeneration: requestGeneration,
        record: record, codec: codec, entryName: entryName)
    }
    if priority == .Visible {
      let (cached, existing) = requests.withLock { state in
        let cached = memory.pageBytesCache[cacheKey], existing = state.pages[key]
        if cached == nil, existing?.priority == .Prefetch { state.pages[key] = nil }
        return (cached, existing)
      }
      if let cached { return cached }
      if let existing {
        if existing.priority == .Prefetch { existing.cancel() } else { return try await existing.value() }
      }
      return try await read()
    }
    return try await sharedRequest(key: key, cacheKey: cacheKey, preview: false, priority: priority, operation: read).value()
  }
  // Register before launching, then install/cancel/finish only outside the registry lock.
  private func sharedRequest(key: LocalPageByteRequestKey, cacheKey: String, preview: Bool,
    priority: ComicPageLoadPriority, operation: @escaping @Sendable () async throws -> Data?) -> RemoteInFlightByteRequest {
    let (request, created, cached, old) = requests.withLock { state -> (RemoteInFlightByteRequest, Bool, Data?, RemoteInFlightByteRequest?) in
      let request = RemoteInFlightByteRequest(priority: priority)
      if let cached = (preview ? memory.previewBytesCache : memory.pageBytesCache)[cacheKey] { return (request, false, cached, nil) }
      let existing = (preview ? state.previews : state.pages)[key]
      if let existing, !(preview && priority == .Visible && existing.priority == .Prefetch) { return (existing, false, nil, nil) }
      if preview { state.previews[key] = request } else { state.pages[key] = request }
      return (request, true, nil, existing)
    }
    if let cached { request.finish(.success(cached)) }
    if created {
      let start = RemoteByteWaiter()
      let task = scope.launch { [self] in
        _ = try await withCheckedThrowingContinuation { start.install($0) }
        let result: Result<Data?, any Error> = await withTaskCancellationHandler {
          do { try Task.checkCancellation(); return .success(try await operation()) }
          catch { return .failure(error) }
        } onCancel: { request.finish(.failure(CancellationError())) }
        requests.withLock { state in
          if preview { if state.previews[key] === request { state.previews[key] = nil } }
          else if state.pages[key] === request { state.pages[key] = nil }
        }
        request.finish(result)
      }
      request.install(task)
      start.finish(.success(nil))
      old?.cancel()
    }
    return request
  }
  private func loadPreviewBytes(itemId: String, cacheKey: String, previewCacheKey: String, requestGeneration: Int32,
    record: LocalDocumentRecord, codec: any ComicArchiveCodec, entryName: String,
    options: ComicPagePreviewOptions, priority: ComicPageLoadPriority) async throws -> Data? {
    if let cached = memory.previewBytesCache[previewCacheKey] { return cached }
    if let cached = try await previewStore?.readBytes(key: previewCacheKey), hasJpegSignature(cached), decodeComicPageMetadata(bytes: cached) != nil {
      memory.previewBytesCache.put(previewCacheKey, cached); return cached
    }
    let key = LocalPageByteRequestKey(cacheKey: textKey(previewCacheKey), generation: requestGeneration)
    let request = sharedRequest(key: key, cacheKey: previewCacheKey, preview: true, priority: priority) { [self] in
      let source = try await loadEntryBytes(itemId: itemId, cacheKey: cacheKey, requestGeneration: requestGeneration,
        record: record, codec: codec, entryName: entryName, priority: priority)
      if source != nil { try Task.checkCancellation() }
      let bytes = try source.flatMap { try decodeComicPagePreviewBytes(bytes: $0, options: options) }
      if let bytes, generationFor(itemId) == requestGeneration {
        requests.withLock { state in
          if state.generationFor(itemId) == requestGeneration { memory.previewBytesCache.put(previewCacheKey, bytes) }
        }
        try await previewStore?.writeBytes(key: previewCacheKey, bytes: bytes)
        previewVersionByCacheKeyFlow.update { $0[previewCacheKey] = ($0[previewCacheKey] ?? 0) &+ 1 }
      }
      return bytes
    }
    return try await request.value()
  }
  private func warmPreviewBytes(itemId: String, cacheKey: String, previewCacheKey: String, requestGeneration: Int32,
    record: LocalDocumentRecord, codec: any ComicArchiveCodec, entryName: String, options: ComicPagePreviewOptions) async throws -> Data? {
    // Unlike the remote warm, Kotlin delegates to a scope-owned request; cancelling the warm does not own it.
    try await loadPreviewBytes(itemId: itemId, cacheKey: cacheKey, previewCacheKey: previewCacheKey,
      requestGeneration: requestGeneration, record: record, codec: codec, entryName: entryName, options: options, priority: .Prefetch)
  }

  func prefetchPagePreviews(item: ReadableItem, record: LocalDocumentRecord, entryNames: [String],
    options: ComicPagePreviewOptions, priorityPageIndex: Int?) {
    guard let codec = comicArchiveCodecs.first(where: { $0.format == record.format }), !entryNames.isEmpty else { return }
    let prefix = textKey("\(item.id)::preview-prefetch:\(options.targetLongEdge):\(options.maxPixelCount)")
    let key = prefix + textKey(":" + previewWindowKey(entryNames)), priority = priorityPageIndex ?? -1
    let start = RemoteByteWaiter()
    let (old, created) = previewPrefetchJobs.withLock { jobs -> ([LocalPreviewPrefetchJob], Bool) in
      var old: [LocalPreviewPrefetchJob] = []
      for (otherKey, job) in jobs where job.job.isCancelled || (otherKey.starts(with: prefix) && otherKey != key) {
        jobs[otherKey] = nil; old.append(job)
      }
      if let job = jobs[key], job.priorityPageIndex == priority { return (old, false) }
      if let job = jobs.removeValue(forKey: key) { old.append(job) }
      let id = UUID()
      let task = scope.launch { [self] in
        _ = try await withCheckedThrowingContinuation { start.install($0) }
        let started = ContinuousClock.now, priorityText = priorityPageIndex.map(String.init) ?? "null"
        logger.debug("Preview prefetch start item=\(item.id) pages=\(entryNames.count) priorityPage=\(priorityText).")
        defer {
          logger.debug("Preview prefetch finish item=\(item.id) duration=\(localMilliseconds(since: started))ms.")
          previewPrefetchJobs.withLock { if $0[key]?.id == id { $0[key] = nil } }
        }
        do {
          let pending = localSortedByPriority(Array(entryNames.indices), priorityPageIndex), next = Mutex(0)
          try await withThrowingTaskGroup(of: Void.self) { group in
            for _ in 0..<min(ComicPageLoaderCacheSizing.PREVIEW_LOAD_CONCURRENCY, pending.count) {
              group.addTask { [self] in
                while true {
                  let index = next.withLock { let value = $0; $0 += 1; return value }
                  guard index < pending.count else { return }
                  let entryName = entryNames[pending[index]], pageKey = pageCacheKey(item.id, record, entryName)
                  let previewKey = pagePreviewCacheKey(pageKey, options)
                  if memory.previewBytesCache[previewKey] == nil {
                    try await memory.previewPrefetchSemaphore.withPermit { [self] in
                      try await readerWorkCoordinator.awaitReaderBestEffortWorkAllowed()
                      _ = try await warmPreviewBytes(itemId: item.id, cacheKey: pageKey, previewCacheKey: previewKey,
                        requestGeneration: generationFor(item.id), record: record, codec: codec, entryName: entryName, options: options)
                    }
                  }
                }
              }
            }
            try await group.waitForAll(); try Task.checkCancellation()
          }
        } catch { if !Task.isCancelled && !(error is CancellationError) { throw error } }
      }
      jobs[key] = LocalPreviewPrefetchJob(id: id, priorityPageIndex: priority, job: task)
      return (old, true)
    }
    old.forEach { $0.job.cancel() }
    if created { start.finish(.success(nil)) }
  }
  func prefetchAround(item: ReadableItem, record: LocalDocumentRecord, settledPageIndex: Int, pageCount: Int) {
    guard let window = try? ComicPagePrefetchWindow() else { return }
    prefetchAround(item: item, record: record, settledPageIndex: settledPageIndex, pageCount: pageCount, window: window)
  }
  func prefetchAround(item: ReadableItem, record: LocalDocumentRecord, settledPageIndex: Int, pageCount: Int, window: ComicPagePrefetchWindow) {
    guard pageCount > 1 else { return }
    let indexes = window.candidateIndexes(settledPageIndex: settledPageIndex, pageCount: min(pageCount, record.pageEntryNames.count))
    let targets: [(String, @Sendable () async throws -> Void)] = indexes.map { index in
      let entry = record.pageEntryNames[index]
      return (pageCacheKey(item.id, record, entry), { [self] in
        _ = try await loadPageImage(item: item, record: record, entryName: entry, priority: .Prefetch)
      })
    }
    prefetchJobs.retarget(targets: targets, isCached: { memory.pageBitmapCache[$0] != nil })
  }
  private func cancelBestEffortWorkForVisibleLoad(itemId: String) {
    cancelRequests(itemId: itemId, onlyPrefetch: true); cancelPrefetchesFor(itemId)
  }
  private func cancelRequests(itemId: String?, onlyPrefetch: Bool, advance: Bool = false) {
    let cancelled = requests.withLock { state in
      if advance {
        if let itemId { state.cacheGenerationByItemId[textKey(itemId)] = state.generationFor(itemId) &+ 1 }
        else { state.advanceAllCacheGenerationsLocked() }
      }
      let prefix = itemId.map { textKey($0 + "::") }
      let matches: (LocalPageByteRequestKey, RemoteInFlightByteRequest) -> Bool = { key, request in
        (prefix == nil || key.cacheKey.starts(with: prefix ?? [])) && (!onlyPrefetch || request.priority == .Prefetch)
      }
      let pages = state.pages.filter { matches($0.key, $0.value) }, previews = state.previews.filter { matches($0.key, $0.value) }
      for key in pages.keys { state.pages[key] = nil }; for key in previews.keys { state.previews[key] = nil }
      return Array(pages.values) + Array(previews.values)
    }
    cancelled.forEach { $0.cancel() }
  }
  private func cancelPrefetchesFor(_ itemId: String) {
    let prefix = itemId + "::"
    prefetchJobs.cancelWhere { literalPrefix($0, prefix) }
    let jobs = previewPrefetchJobs.withLock { state in
      let jobs = state.filter { $0.key.starts(with: textKey(prefix)) }
      for key in jobs.keys { state[key] = nil }; return Array(jobs.values)
    }
    jobs.forEach { $0.job.cancel() }
  }
  private func cancelAllPrefetches() {
    prefetchJobs.cancelAll()
    let jobs = previewPrefetchJobs.withLock { let jobs = Array($0.values); $0.removeAll(); return jobs }
    jobs.forEach { $0.job.cancel() }
  }
  func clear(itemId: String) {
    cancelRequests(itemId: itemId, onlyPrefetch: false, advance: true)
    memory.evictKeys { literalPrefix($0, itemId + "::") }; cancelPrefetchesFor(itemId)
  }
  func clearAll() {
    cancelRequests(itemId: nil, onlyPrefetch: false, advance: true)
    memory.evictAll(); cancelAllPrefetches()
  }
  func trimMemoryCaches(request: ReaderMemoryTrimRequest) {
    if request.mode == .ClearAll { clearAll(); return }
    requests.withLock { $0.advanceAllCacheGenerationsLocked() }
    cancelBestEffortWorkForMemoryTrim()
    memory.trimForMemory(retainPage: request.retention.map { retention in
      { key in !retention.pageIds.isEmpty && literalPrefix(key, retention.itemId + "::")
        && retention.pageIds.contains { key.utf16.suffix(($0.utf16.count + 2)).elementsEqual(("::" + $0).utf16) } }
    })
  }
  private func cancelBestEffortWorkForMemoryTrim() {
    cancelRequests(itemId: nil, onlyPrefetch: true); cancelAllPrefetches()
  }
  private func pageCacheKey(_ itemId: String, _ record: LocalDocumentRecord, _ entryName: String) -> String {
    "\(itemId)::\(record.cacheIdentity())::\(entryName)"
  }
  private func pagePreviewCacheKey(_ pageCacheKey: String, _ options: ComicPagePreviewOptions) -> String {
    "\(pageCacheKey)::preview:\(options.targetLongEdge):\(options.maxPixelCount)"
  }
}
func previewWindowKey(_ entries: [String]) -> String { String(UInt32(bitPattern: kotlinStringHashCode(entries.joined(separator: "|"))), radix: 16) }
func hasJpegSignature(_ bytes: Data) -> Bool { bytes.count >= 3 && bytes.prefix(3).elementsEqual([0xff, 0xd8, 0xff]) }
func localSortedByPriority(_ indexes: [Int], _ priority: Int?) -> [Int] {
  guard let priority else { return indexes }
  return indexes.sorted {
    let da = Int32(truncatingIfNeeded: $0) &- Int32(truncatingIfNeeded: priority)
    let db = Int32(truncatingIfNeeded: $1) &- Int32(truncatingIfNeeded: priority)
    let a = da < 0 ? 0 &- da : da, b = db < 0 ? 0 &- db : db
    return a == b ? $0 < $1 : a < b
  }
}
private func localMilliseconds(since start: ContinuousClock.Instant) -> Int64 {
  let value = start.duration(to: .now).components
  return value.seconds * 1000 + value.attoseconds / 1_000_000_000_000_000
}
