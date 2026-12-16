import CoreCommon
import CoreModel
import DataLocal
import FeatureReaderComics

/// The non-generic contribution is the actual class instance, including any server overrides.
public protocol SourceComicPages: AnyObject, ComicPageSource {
  func clear()
  func trimMemoryCaches(request: ReaderMemoryTrimRequest)
}
extension RemoteComicPageSource: SourceComicPages {}

public final class CompositeComicPageSource: ComicPageSource, ComicPageSourceCacheController {
  private let local: ArchiveComicPageSource<LocalComicPageSource>
  private let localDocuments: (any LocalDocumentDataSource & LocalDocumentHydrator)?
  private let downloaded: DownloadedRemoteComicPageSource
  private let remote: [SourceType: any SourceComicPages]
  private let invalidations: DownloadedRemoteComicCacheInvalidationDispatcher

  public init(
    localComicPageSource: ArchiveComicPageSource<LocalComicPageSource>,
    downloadedRemoteComicPageSource: DownloadedRemoteComicPageSource,
    remotePageSources: [SourceType: any SourceComicPages],
    cacheInvalidationDispatcher: DownloadedRemoteComicCacheInvalidationDispatcher,
    localDocuments: (any LocalDocumentDataSource & LocalDocumentHydrator)? = nil
  ) {
    local = localComicPageSource
    self.localDocuments = localDocuments
    downloaded = downloadedRemoteComicPageSource
    remote = remotePageSources
    invalidations = cacheInvalidationDispatcher
  }

  private func pageSourceFor(_ item: ReadableItem) -> (any ComicPageSource & AnyObject)? {
    if item.sourceType == .LOCAL { return local }
    if downloaded.hasStoredDocument(item: item) { return downloaded }
    return remote[item.sourceType]
  }

  public func getPages(item: ReadableItem) -> [ComicPageSpec] {
    pageSourceFor(item)?.getPages(item: item) ?? []
  }

  public func observePages(item: ReadableItem) -> ModelFlow<[ComicPageSpec]> {
    if item.sourceType == .LOCAL, let localDocuments, !localDocuments.isHydratedFlow.value {
      // The archive emits a single index. A restored route can predate the catalog.
      return comicFlow(scope: downloaded.scope) { [local] output in
        do {
          try await localDocuments.hydrate()
        } catch {
          // A concurrent startup retry can still supply the index. The diagnostic
          // collector reports a failed read and exposes Retry in the meantime.
          try Task.checkCancellation()
          for try await ready in localDocuments.isHydratedFlow where ready { break }
        }
        try Task.checkCancellation()
        output.yield(local.getPages(item: item))
      }
    }
    return latest(
      item, collectDownloaded: { [downloaded] in try await downloaded.collectPages(item: item, emit: $0) },
      observe: { $0?.observePages(item: item) ?? singleComicValue([]) }, transform: { $0 })
  }

  public func pagesUnavailableDiagnostic(item: ReadableItem) -> ComicPagesUnavailableDiagnostic {
    if item.sourceType == .LOCAL, let localDocuments {
      let hasPages = local.hasRecordedEntries(item: item)
      if !localDocuments.isHydratedFlow.value || hasPages == true {
        return .init(title: "Opening local comic", detail: "Loading imported pages", kind: .Loading)
      }
      if hasPages == false {
        return .init(title: "No readable pages", detail: "Empty local comic index", kind: .NoPages)
      }
    }
    guard let source = pageSourceFor(item) else {
      return .init(
        title: "No comic page source selected",
        detail: "itemId=\(item.id), source=\(item.sourceType.rawValue), format=\(item.format.rawValue)",
        kind: .NotConnected)
    }
    var selected = source.pagesUnavailableDiagnostic(item: item)
    if item.sourceType.profile.capabilities.contains(.COMIC_PAGE_STREAMING) {
      let diagnostic = downloaded.pagesUnavailableDiagnostic(item: item)
      if source !== downloaded {
        selected.detail += "; selectedPageSource=\(String(describing: type(of: source))); "
        selected.detail += "downloadedLocalState=\(diagnostic.title): \(diagnostic.detail)"
      }
    }
    return selected
  }

  public func observePagesUnavailableDiagnostic(item: ReadableItem) -> ModelFlow<
    ComicPagesUnavailableDiagnostic
  > {
    if item.sourceType == .LOCAL, let localDocuments, !localDocuments.isHydratedFlow.value {
      return comicFlow(scope: downloaded.scope) { [self] output in
        do {
          try await localDocuments.hydrate()
          try Task.checkCancellation()
          output.yield(pagesUnavailableDiagnostic(item: item))
        } catch {
          try Task.checkCancellation()
          output.yield(local.pagesUnavailableDiagnostic(item: item))
        }
      }
    }
    return latest(
      item,
      collectDownloaded: { [downloaded] in try await downloaded.collectDiagnostics(item: item, emit: $0) },
      observe: { [self] source in
        source?.observePagesUnavailableDiagnostic(item: item)
          ?? singleComicValue(pagesUnavailableDiagnostic(item: item))
      }, transform: { [self] _ in pagesUnavailableDiagnostic(item: item) })
  }

  // onStart + flatMapLatest. Keep the invalidation subscription alive after a finite archive flow.
  private func latest<Value: Sendable>(
    _ item: ReadableItem,
    collectDownloaded: @escaping @Sendable (@Sendable (Value) throws -> Void) async throws -> Void,
    observe: @escaping @Sendable ((any ComicPageSource)?) -> ModelFlow<Value>,
    transform: @escaping @Sendable (Value) -> Value
  ) -> ModelFlow<Value> {
    let scope = downloaded.scope
    return comicFlow(scope: scope) { [self] output in
      var events = invalidations.observeInvalidations(itemId: item.id).makeAsyncIterator()
      var inner: Task<Void, Error>?
      defer { inner?.cancel() }
      repeat {
        inner?.cancel()
        _ = await inner?.result
        try Task.checkCancellation()
        let source = pageSourceFor(item)
        inner = scope.launch { [downloaded] in
          do {
            try Task.checkCancellation()
            // Run the archive producer in the task joined above. Cancelling a stream iterator
            // alone would let the old file lookup overlap the replacement.
            if source === downloaded {
              try await collectDownloaded { value in
                try Task.checkCancellation()
                output.yield(transform(value))
              }
              return
            }
            for try await value in observe(source) {
              try Task.checkCancellation()
              output.yield(source == nil ? value : transform(value))
            }
          } catch {
            if !Task.isCancelled { output.finish(throwing: error) }
          }
        }
      } while await events.next() != nil
    }
  }

  public func loadPageMetadata(item: ReadableItem, page: ComicPageSpec) async throws -> ComicPageMetadata? {
    try await pageSourceFor(item)?.loadPageMetadata(item: item, page: page)
  }

  public func loadPageImage(item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority)
    async throws -> ComicPageLoadResult
  {
    try await pageSourceFor(item)?.loadPageImage(item: item, page: page, priority: priority)
      ?? .failure("Unsupported source.")
  }

  public func loadPagePreview(item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions)
    async throws -> ComicPagePreviewResult
  {
    try await pageSourceFor(item)?.loadPagePreview(item: item, page: page, options: options) ?? .unavailable
  }

  public func loadPagePreviewMetadata(
    item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions
  ) async throws -> ComicPageMetadata? {
    try await pageSourceFor(item)?.loadPagePreviewMetadata(item: item, page: page, options: options)
  }

  public func loadCachedPagePreviewMetadata(
    item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions
  ) async throws -> ComicPageMetadata? {
    try await pageSourceFor(item)?.loadCachedPagePreviewMetadata(item: item, page: page, options: options)
  }

  public func observePagePreviewVersion(
    item: ReadableItem, pages: [ComicPageSpec], options: ComicPagePreviewOptions
  ) -> ModelFlow<Int64> {
    pageSourceFor(item)?.observePagePreviewVersion(item: item, pages: pages, options: options)
      ?? singleComicValue(0)
  }

  public func prefetchPagePreviews(
    item: ReadableItem, pages: [ComicPageSpec], options: ComicPagePreviewOptions, priorityPageIndex: Int?
  ) {
    pageSourceFor(item)?.prefetchPagePreviews(
      item: item, pages: pages, options: options, priorityPageIndex: priorityPageIndex)
  }

  public func prefetchAround(item: ReadableItem, settledPageIndex: Int, pageCount: Int) {
    pageSourceFor(item)?.prefetchAround(item: item, settledPageIndex: settledPageIndex, pageCount: pageCount)
  }

  public func prefetchAround(
    item: ReadableItem, settledPageIndex: Int, pageCount: Int, window: ComicPagePrefetchWindow
  ) {
    pageSourceFor(item)?.prefetchAround(
      item: item, settledPageIndex: settledPageIndex, pageCount: pageCount, window: window)
  }

  public func clearSourcePageCache(sourceType: SourceType) { remote[sourceType]?.clear() }

  public func clearReaderMemoryCaches() async throws { try await trimReaderMemoryCaches(request: .ClearAll) }

  public func trimReaderMemoryCaches(request: ReaderMemoryTrimRequest) async throws {
    let retaining = request.retention.flatMap { pageSourceFor($0.item) }
    func forSource(_ source: AnyObject) -> ReaderMemoryTrimRequest {
      source === retaining ? request : .init(mode: request.mode)
    }
    try await local.trimMemoryCaches(request: forSource(local))
    try await downloaded.trimMemoryCaches(request: forSource(downloaded))
    for source in SourceType.allCases.compactMap({ remote[$0] }) {
      source.trimMemoryCaches(request: forSource(source))
    }
  }
}

private func singleComicValue<Value: Sendable>(_ value: Value) -> ModelFlow<Value> {
  ModelFlow {
    AsyncThrowingStream {
      $0.yield(value)
      $0.finish()
    }
  }
}
