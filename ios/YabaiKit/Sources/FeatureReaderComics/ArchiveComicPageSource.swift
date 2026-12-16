import CoreCommon
import CoreModel
import FeatureReaderCore
import Foundation

public protocol ArchiveComicRecordProvider: Sendable {
  func getPages(item: ReadableItem) -> [ComicPageSpec]
  func recordFor(item: ReadableItem) async throws -> LocalDocumentRecord?
  func knownRecordFor(item: ReadableItem) -> LocalDocumentRecord?
  func entryNameFor(record: LocalDocumentRecord, page: ComicPageSpec) -> String?
}
struct ArchiveEntry: Sendable, Hashable { let record: LocalDocumentRecord; let name: String
  static func == (lhs: Self, rhs: Self) -> Bool { lhs.record == rhs.record && textEquals(lhs.name, rhs.name) }
  func hash(into hasher: inout Hasher) { hasher.combine(record); hasher.combine(textKey(name)) }
}
public final class ArchiveComicPageSource<Provider: ArchiveComicRecordProvider>: ComicPageSource, Sendable {
  private let provider: Provider
  private let archiveLabel: String
  private let cacheDirectory: URL
  let comicPageLoader: LocalComicPageLoader
  public init(cacheDirectory: URL, comicArchiveCodecs: [any ComicArchiveCodec], scope: TaskScope,
    previewStore: PersistentComicPagePreviewStore? = nil, readerWorkCoordinator: ReaderWorkCoordinator = ReaderWorkCoordinator(),
    archiveLabel: String, provider: Provider) {
    self.provider = provider; self.archiveLabel = archiveLabel; self.cacheDirectory = cacheDirectory
    comicPageLoader = LocalComicPageLoader(comicArchiveCodecs: comicArchiveCodecs, scope: scope,
      previewStore: previewStore, readerWorkCoordinator: readerWorkCoordinator)
  }
  public func getPages(item: ReadableItem) -> [ComicPageSpec] { provider.getPages(item: item) }
  package func hasRecordedEntries(item: ReadableItem) -> Bool? {
    provider.knownRecordFor(item: item).map { !$0.pageEntryNames.isEmpty }
  }
  private func entryFor(_ record: LocalDocumentRecord?, _ page: ComicPageSpec) -> ArchiveEntry? {
    guard let record, let name = provider.entryNameFor(record: record, page: page) else { return nil }
    return ArchiveEntry(record: record, name: name)
  }
  public func loadPageMetadata(item: ReadableItem, page: ComicPageSpec) async throws -> ComicPageMetadata? {
    guard let entry = entryFor(try await provider.recordFor(item: item), page) else { return nil }
    return try await comicPageLoader.loadPageMetadata(item: item, record: entry.record, entryName: entry.name)
  }
  public func loadPageImage(item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority) async throws -> ComicPageLoadResult {
    guard let record = try await provider.recordFor(item: item) else { return .failure("Unable to find \(archiveLabel) archive.") }
    guard let entry = entryFor(record, page) else { return .failure("Unable to find \(archiveLabel) page.") }
    return try await comicPageLoader.loadPageImage(item: item, record: record, entryName: entry.name, priority: priority)
  }
  public func loadPagePreview(item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions) async throws -> ComicPagePreviewResult {
    guard let entry = entryFor(try await provider.recordFor(item: item), page) else { return .unavailable }
    return try await comicPageLoader.loadPagePreview(item: item, record: entry.record, entryName: entry.name, options: options)
  }
  public func loadPagePreviewMetadata(item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions) async throws -> ComicPageMetadata? {
    try await loadPageMetadata(item: item, page: page)
  }
  public func loadCachedPagePreviewMetadata(item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions) async throws -> ComicPageMetadata? {
    guard let entry = entryFor(provider.knownRecordFor(item: item), page) else { return nil }
    return comicPageLoader.cachedPageMetadata(item: item, record: entry.record, entryName: entry.name)
  }
  public func observePagePreviewVersion(item: ReadableItem, pages: [ComicPageSpec], options: ComicPagePreviewOptions) -> ModelFlow<Int64> {
    guard let record = provider.knownRecordFor(item: item) else { return ModelFlow { AsyncThrowingStream { $0.yield(0); $0.finish() } } }
    let names = pages.compactMap { provider.entryNameFor(record: record, page: $0) }
    return comicPageLoader.observePagePreviewVersion(previewCacheKeys:
      comicPageLoader.pagePreviewCacheKeys(item: item, record: record, entryNames: names, options: options))
  }
  public func prefetchPagePreviews(item: ReadableItem, pages: [ComicPageSpec], options: ComicPagePreviewOptions, priorityPageIndex: Int?) {
    guard !pages.isEmpty, let record = provider.knownRecordFor(item: item) else { return }
    let pages = distinctBy(pages, { $0.pageIndex })
    let names = pages.compactMap { provider.entryNameFor(record: record, page: $0) }
    guard !names.isEmpty else { return }
    let priority = pages.firstIndex { $0.pageIndex == priorityPageIndex }
    comicPageLoader.prefetchPagePreviews(item: item, record: record, entryNames: names, options: options, priorityPageIndex: priority)
  }
  public func prefetchAround(item: ReadableItem, settledPageIndex: Int, pageCount: Int) {
    guard let record = provider.knownRecordFor(item: item) else { return }
    comicPageLoader.prefetchAround(item: item, record: record, settledPageIndex: settledPageIndex, pageCount: pageCount)
  }
  public func prefetchAround(item: ReadableItem, settledPageIndex: Int, pageCount: Int, window: ComicPagePrefetchWindow) {
    guard let record = provider.knownRecordFor(item: item) else { return }
    comicPageLoader.prefetchAround(item: item, record: record, settledPageIndex: settledPageIndex, pageCount: pageCount, window: window)
  }
  public func clearItem(itemId: String) { comicPageLoader.clear(itemId: itemId) }
  public func clearMemoryCaches() async throws {
    comicPageLoader.clearAll()
    ZipComicArchiveCodec.clearLocalArchiveCache(cacheDirectory: cacheDirectory)
    try await RarComicArchiveCodec.clearLocalArchiveCache(cacheDirectory: cacheDirectory)
  }
  public func trimMemoryCaches(request: ReaderMemoryTrimRequest) async throws {
    comicPageLoader.trimMemoryCaches(request: request)
    if request.mode == .ClearAll { ZipComicArchiveCodec.clearLocalArchiveCache(cacheDirectory: cacheDirectory) }
    try await RarComicArchiveCodec.clearLocalArchiveCache(cacheDirectory: cacheDirectory)
  }
}
