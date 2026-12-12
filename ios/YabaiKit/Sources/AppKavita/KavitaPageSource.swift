import CoreCommon
import CoreModel
import DataKavita
import DataRepository
import FeatureReaderComics
import FeatureReaderCore
import Foundation
import Synchronization

public final class KavitaPageSource: ComicPageSource {
  private let scope: TaskScope
  private let driver: Driver
  private let pages: RemoteComicPageSource<Driver>
  private let metadataLock = Mutex(MetadataState())

  public init(
    kavitaApiFactory: any KavitaApiFactory, kavitaCredentialStore: any KavitaCredentialStore,
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy =
      RemoteSourceConnectivityPolicy(),
    scope: TaskScope, previewStore: PersistentComicPagePreviewStore? = nil,
    readerWorkCoordinator: ReaderWorkCoordinator = ReaderWorkCoordinator()
  ) {
    self.scope = scope
    driver = Driver(
      requests: KavitaSessionRequests(kavitaApiFactory, kavitaCredentialStore),
      policy: remoteSourceConnectivityPolicy)
    pages = RemoteComicPageSource(
      sourceType: .KAVITA, supportedFormats: Set(ComicReaderFormats),
      missingSessionMessage: "Connect to Kavita before reading remote comics.",
      scope: scope, previewStore: previewStore, readerWorkCoordinator: readerWorkCoordinator,
      driver: driver)
  }

  private struct Driver: RemoteComicPageDriver {
    let requests: KavitaSessionRequests
    let policy: RemoteSourceConnectivityPolicy
    let pagePreviewStrategy = RemoteComicPagePreviewStrategy.PageImagePreview

    func activeSessionFor(item: ReadableItem) -> KavitaStoredSession? {
      requests.store.activeSessionFor(item: item)
    }

    func downloadPageBytes(session: KavitaStoredSession, item: ReadableItem, page: ComicPageSpec)
      async throws -> Data?
    {
      guard let chapter = item.remoteId, let index = kotlinIntOrNull(page.id) else { return nil }
      do {
        let bytes = try await requests.run(session) { api, token, key in
          try await api.downloadPageImage(
            accessToken: token, chapterId: chapter, pageIndex: index, apiKey: key)
        }
        policy.recordReaderContentSuccess(.KAVITA)
        return bytes
      } catch {
        if isCancellation(error) { throw CancellationError() }
        throw error
      }
    }

    func onReaderContentFailure(item: ReadableItem, error: any Error) {
      policy.recordReaderContentFailure(.KAVITA, throwable: error)
    }
  }

  public func loadPageMetadata(item: ReadableItem, page: ComicPageSpec) async throws
    -> ComicPageMetadata?
  {
    if let session = driver.activeSessionFor(item: item),
      let value = try await loadKavitaPageMetadata(item, session)[page.id]
    {
      return value
    }
    return try await pages.loadPageMetadata(item: item, page: page)
  }

  private enum Lookup {
    case cached(Dimensions)
    case pending(Request, start: Bool)
  }

  private struct MetadataState {
    var metadataByItemKey = ModelStringMap<Dimensions>()
    var inFlightMetadataByItemKey = ModelStringMap<Request>()
  }

  // A replayed result lets each waiter suspend and cancel independently of the scope-owned fetch.
  private final class Request: Hashable, Sendable {
    enum Status: Equatable, Sendable {
      case pending, cancelled
      case loaded(Dimensions)
    }
    let status = CurrentValueFlow(Status.pending)
    let task = Mutex<Task<Void, any Error>?>(nil)
    static func == (lhs: Request, rhs: Request) -> Bool { lhs === rhs }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
  }

  private func loadKavitaPageMetadata(_ item: ReadableItem, _ session: KavitaStoredSession)
    async throws -> Dimensions
  {
    let key = item.kavitaMetadataCacheKey(
      baseUrl: nonblank(session.activeBaseUrl) ?? session.baseUrl)
    let lookup = metadataLock.withLock { state -> Lookup in
      if let cached = state.metadataByItemKey[key] { return .cached(cached) }
      if let existing = state.inFlightMetadataByItemKey[key] {
        return .pending(existing, start: false)
      }
      let request = Request()
      state.inFlightMetadataByItemKey[key] = request
      return .pending(request, start: true)
    }
    let request: Request
    switch lookup {
    case .cached(let dimensions): return dimensions
    case .pending(let existing, start: false): request = existing
    case .pending(let created, start: true):
      request = created
      let task = scope.launch { [self] in
        await withTaskCancellationHandler {
          do {
            try Task.checkCancellation()
            guard request.status.value == .pending else { return }
            let dimensions = try await fetchKavitaPageMetadata(item, session)
            try Task.checkCancellation()
            complete(request, key: key, dimensions: dimensions)
          } catch {
            complete(request, key: key, cancelled: true)
          }
        } onCancel: {
          self.complete(request, key: key, cancelled: true)
        }
      }
      request.task.withLock { $0 = task }
      if request.status.value == .cancelled { task.cancel() }
    }
    for try await status in request.status {
      try Task.checkCancellation()
      switch status {
      case .pending: continue
      case .loaded(let dimensions): return dimensions
      case .cancelled: throw CancellationError()
      }
    }
    throw CancellationError()
  }

  private func complete(
    _ request: Request, key: String, dimensions: Dimensions? = nil, cancelled: Bool = false
  ) {
    let current = metadataLock.withLock { state in
      guard state.inFlightMetadataByItemKey[key] === request else { return false }
      state.inFlightMetadataByItemKey[key] = nil
      if let dimensions { state.metadataByItemKey[key] = dimensions }
      return true
    }
    if current { request.status.set(cancelled ? .cancelled : .loaded(dimensions ?? [:])) }
  }

  /// nil means retry next time. A successful response with no dimensions is cacheable.
  private func fetchKavitaPageMetadata(_ item: ReadableItem, _ session: KavitaStoredSession)
    async throws -> Dimensions?
  {
    guard let chapter = item.remoteId else { return nil }
    let response = try await runSuspendCatching {
      try await driver.requests.run(session) { api, token, _ in
        try await api.getChapterInfo(
          accessToken: token, chapterId: chapter, includeDimensions: true)
      }
    }
    guard case .success(let info) = response else { return nil }
    return info.toComicPageMetadataById(pageCount: item.pageCount ?? 0)
  }

  public func clear() {
    pages.clear()
    let pending = metadataLock.withLock { state in
      let pending = state.inFlightMetadataByItemKey.values
      state = MetadataState()
      return pending
    }
    for request in pending {
      request.status.set(.cancelled)
      let task = request.task.withLock { $0 }
      task?.cancel()
    }
  }

  public func trimMemoryCaches(request: ReaderMemoryTrimRequest) {
    if request.mode == .ClearAll { clear() } else { pages.trimMemoryCaches(request: request) }
  }
}

private typealias Dimensions = ModelStringMap<ComicPageMetadata>

extension KavitaChapterInfoDto {
  fileprivate func toComicPageMetadataById(pageCount: Int) -> Dimensions {
    let dimensions = pageDimensions ?? []
    let numbers = dimensions.compactMap(\.pageNumber)
    let oneBased = numbers.min() == 1
    var result = Dimensions()
    for (index, dimension) in dimensions.enumerated() {
      guard let width = dimension.width, width > 0, let height = dimension.height, height > 0 else {
        continue
      }
      let page = dimension.pageNumber.map { oneBased ? $0 - 1 : $0 } ?? index
      guard page >= 0, page < pageCount else { continue }
      result[String(page)] = ComicPageMetadata(width: width, height: height)
    }
    return result
  }
}

extension ReadableItem {
  fileprivate func kavitaMetadataCacheKey(baseUrl: String) -> String {
    var base = baseUrl.unicodeScalars
    while base.last == "/" { base.removeLast() }
    return [
      String(base), id, remoteId ?? "", remoteFileId ?? "", remoteFileType ?? "",
      pageCount.map(String.init) ?? "",
    ].joined(separator: "::")
  }
}

extension KavitaPageSource {
  public func getPages(item: ReadableItem) -> [ComicPageSpec] { pages.getPages(item: item) }

  public func observePagePreviewVersion(
    item: ReadableItem, pages: [ComicPageSpec], options: ComicPagePreviewOptions
  ) -> ModelFlow<Int64> {
    self.pages.observePagePreviewVersion(item: item, pages: pages, options: options)
  }

  public func loadPageImage(
    item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority
  )
    async throws -> ComicPageLoadResult
  { try await pages.loadPageImage(item: item, page: page, priority: priority) }

  public func loadPagePreview(
    item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions
  )
    async throws -> ComicPagePreviewResult
  { try await pages.loadPagePreview(item: item, page: page, options: options) }

  public func loadPagePreviewMetadata(
    item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions
  )
    async throws -> ComicPageMetadata?
  { try await pages.loadPagePreviewMetadata(item: item, page: page, options: options) }

  public func loadCachedPagePreviewMetadata(
    item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions
  )
    async throws -> ComicPageMetadata?
  { try await pages.loadCachedPagePreviewMetadata(item: item, page: page, options: options) }

  public func prefetchPagePreviews(
    item: ReadableItem, pages: [ComicPageSpec], options: ComicPagePreviewOptions,
    priorityPageIndex: Int?
  ) {
    self.pages.prefetchPagePreviews(
      item: item, pages: pages, options: options, priorityPageIndex: priorityPageIndex)
  }

  public func prefetchAround(item: ReadableItem, settledPageIndex: Int, pageCount: Int) {
    pages.prefetchAround(item: item, settledPageIndex: settledPageIndex, pageCount: pageCount)
  }

  public func prefetchAround(
    item: ReadableItem, settledPageIndex: Int, pageCount: Int, window: ComicPagePrefetchWindow
  ) {
    pages.prefetchAround(
      item: item, settledPageIndex: settledPageIndex, pageCount: pageCount, window: window)
  }
}
