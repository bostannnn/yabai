import CoreCommon
import CoreModel
import FeatureDownloads
import FeatureReaderComics
import FeatureReaderCore
import Foundation

public final class DownloadedRemoteComicPageSource: ComicPageSource {
  private let records: DownloadedComicRecords
  private let archive: ArchiveComicPageSource<DownloadedComicRecords>
  let scope: TaskScope

  public init(
    cacheDirectory: URL, remoteDownloadDataSources: [any RemoteItemDownloadDataSource],
    archiveEntryCache: DownloadedRemoteComicArchiveEntryCache,
    cacheInvalidationDispatcher: DownloadedRemoteComicCacheInvalidationDispatcher,
    previewStore: PersistentComicPagePreviewStore? = nil,
    readerWorkCoordinator: ReaderWorkCoordinator = .init(), applicationScope: TaskScope
  ) {
    scope = applicationScope
    let codecs = defaultComicArchiveCodecs(cacheDirectory: cacheDirectory)
    records = .init(sources: remoteDownloadDataSources, entries: archiveEntryCache, codecs: codecs)
    archive = .init(
      cacheDirectory: cacheDirectory, comicArchiveCodecs: codecs, scope: applicationScope,
      previewStore: previewStore, readerWorkCoordinator: readerWorkCoordinator,
      archiveLabel: "downloaded", provider: records)
    cacheInvalidationDispatcher.register { [records, archive] id in
      records.invalidate(id)
      archive.clearItem(itemId: id)
      ZipComicArchiveCodec.clearLocalArchiveCache(cacheDirectory: cacheDirectory)
      RarComicArchiveCodec.invalidateLocalArchiveCache(cacheDirectory: cacheDirectory)
      applicationScope.launch {
        try await RarComicArchiveCodec.clearLocalArchiveCache(cacheDirectory: cacheDirectory)
      }
    }
  }

  public func hasStoredDocument(item: ReadableItem) -> Bool { records.hasStoredDocument(item) }
  public func getPages(item: ReadableItem) -> [ComicPageSpec] { records.getPages(item: item) }
  public func pagesUnavailableDiagnostic(item: ReadableItem) -> ComicPagesUnavailableDiagnostic {
    records.diagnostic(item)
  }

  public func observePages(item: ReadableItem) -> ModelFlow<[ComicPageSpec]> {
    comicFlow(scope: scope) { [self] output in
      try await collectPages(item: item) { output.yield($0) }
    }
  }

  func collectPages(item: ReadableItem, emit: @Sendable ([ComicPageSpec]) throws -> Void) async throws {
    let initial = records.getPages(item: item)
    try emit(initial)
    if let pages = try await records.resolvedArchivePagesFor(item), pages != initial {
      try Task.checkCancellation()
      try emit(pages)
    }
  }

  public func observePagesUnavailableDiagnostic(item: ReadableItem) -> ModelFlow<
    ComicPagesUnavailableDiagnostic
  > {
    comicFlow(scope: scope) { [self] output in
      try await collectDiagnostics(item: item) { output.yield($0) }
    }
  }

  func collectDiagnostics(
    item: ReadableItem, emit: @Sendable (ComicPagesUnavailableDiagnostic) throws -> Void
  ) async throws {
    try emit(records.diagnostic(item))
    try await records.inspectArchiveForDiagnostics(item)
    _ = try await records.archiveEntryNamesFor(item)
    try Task.checkCancellation()
    try emit(records.diagnostic(item))
  }

  public func trimMemoryCaches(request: ReaderMemoryTrimRequest) async throws {
    try await archive.trimMemoryCaches(request: request)
  }
  public func clearMemoryCaches() async throws { try await archive.clearMemoryCaches() }
  public func clearItem(itemId: String) { archive.clearItem(itemId: itemId) }

  public func loadPageMetadata(item: ReadableItem, page: ComicPageSpec) async throws -> ComicPageMetadata? {
    try await archive.loadPageMetadata(item: item, page: page)
  }

  public func loadPageImage(item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority)
    async throws -> ComicPageLoadResult
  {
    try await archive.loadPageImage(item: item, page: page, priority: priority)
  }

  public func loadPagePreview(item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions)
    async throws -> ComicPagePreviewResult
  {
    try await archive.loadPagePreview(item: item, page: page, options: options)
  }

  public func loadPagePreviewMetadata(
    item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions
  ) async throws -> ComicPageMetadata? {
    try await archive.loadPagePreviewMetadata(item: item, page: page, options: options)
  }

  public func loadCachedPagePreviewMetadata(
    item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions
  ) async throws -> ComicPageMetadata? {
    try await archive.loadCachedPagePreviewMetadata(item: item, page: page, options: options)
  }

  public func observePagePreviewVersion(
    item: ReadableItem, pages: [ComicPageSpec], options: ComicPagePreviewOptions
  ) -> ModelFlow<Int64> {
    archive.observePagePreviewVersion(item: item, pages: pages, options: options)
  }

  public func prefetchPagePreviews(
    item: ReadableItem, pages: [ComicPageSpec], options: ComicPagePreviewOptions, priorityPageIndex: Int?
  ) {
    archive.prefetchPagePreviews(
      item: item, pages: pages, options: options, priorityPageIndex: priorityPageIndex)
  }

  public func prefetchAround(item: ReadableItem, settledPageIndex: Int, pageCount: Int) {
    archive.prefetchAround(item: item, settledPageIndex: settledPageIndex, pageCount: pageCount)
  }

  public func prefetchAround(
    item: ReadableItem, settledPageIndex: Int, pageCount: Int, window: ComicPagePrefetchWindow
  ) {
    archive.prefetchAround(
      item: item, settledPageIndex: settledPageIndex, pageCount: pageCount, window: window)
  }
}

// Each iterator owns one producer. Ending collection cancels it even while I/O is suspended.
func comicFlow<Value: Sendable>(
  scope: TaskScope,
  produce: @escaping @Sendable (AsyncThrowingStream<Value, Error>.Continuation) async throws -> Void
) -> ModelFlow<Value> {
  ModelFlow {
    AsyncThrowingStream { output in
      let job = scope.launch {
        do {
          try Task.checkCancellation()
          try await produce(output)
          try Task.checkCancellation()
          output.finish()
        } catch { output.finish(throwing: error) }
      }
      output.onTermination = { _ in job.cancel() }
    }
  }
}
