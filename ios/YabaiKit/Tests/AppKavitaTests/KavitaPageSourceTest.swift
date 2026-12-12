import CoreModel
import DataKavita
import DataRepository
import FeatureReaderComics
import FeatureReaderCore
import Foundation
import Synchronization
import Testing

@testable import AppKavita
@testable import CoreCommon

struct KavitaPageSourceTest {
  private let api = RecordingKavitaPageApi()
  private let scope = TaskScope()
  private let policy = RemoteSourceConnectivityPolicy()
  private let store = FakeStore(storedSession(accessToken: "access-token"))
  private let item = sampleKavitaComic(12)

  private func source(
    api: RecordingKavitaPageApi? = nil, credentials: (any KavitaCredentialStore)? = nil,
    preview: PersistentComicPagePreviewStore? = nil,
    work: ReaderWorkCoordinator = ReaderWorkCoordinator()
  ) -> KavitaPageSource {
    let client = api ?? self.api
    return KavitaPageSource(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in client },
      kavitaCredentialStore: credentials ?? store,
      remoteSourceConnectivityPolicy: policy, scope: scope, previewStore: preview,
      readerWorkCoordinator: work)
  }

  private func page(_ index: Int) -> ComicPageSpec {
    .init(id: String(index), pageIndex: index, contentDescription: "Page \(index + 1)")
  }

  private func waitUntil(_ condition: () -> Bool) async throws {
    let deadline = ContinuousClock.now + .seconds(5)
    while !condition() {
      if ContinuousClock.now >= deadline { throw KavitaError("Timed out waiting for page work") }
      try await Task.sleep(for: .milliseconds(1))
    }
  }

  @Test("load page image reuses cached bitmap for repeated requests")
  func loadPageImageReusesCachedBitmapForRepeatedRequests() async throws {
    let pages = source()
    let first = try await pages.loadPageImage(item: item, page: page(3), priority: .Visible)
    let second = try await pages.loadPageImage(item: item, page: page(3), priority: .Visible)
    #expect(first.image != nil)
    #expect(second.image != nil)
    #expect(api.indexes == [3])
  }

  @Test("kavita remote page source supports cbr comics")
  func kavitaRemotePageSourceSupportsCbrComics() async throws {
    let comic = sampleKavitaComic(2, format: .CBR)
    let pages = source()
    let specs = pages.getPages(item: comic)
    let first = try #require(specs.first)
    let result = try await pages.loadPageImage(item: comic, page: first, priority: .Visible)
    #expect(specs.map(\.id) == ["0", "1"])
    #expect(result.image != nil)
    #expect(api.indexes == [0])
  }

  @Test("successful kavita page load marks source reachable")
  func successfulKavitaPageLoadMarksSourceReachable() async throws {
    policy.markUnavailable(.KAVITA)
    _ = try await source().loadPageImage(item: item, page: page(3), priority: .Visible)
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
  }

  @Test("failed kavita page load marks source unavailable")
  func failedKavitaPageLoadMarksSourceUnavailable() async throws {
    api.imageFailure.withLock { $0 = URLError(.timedOut) }
    policy.markReachable(.KAVITA)
    let result = try await source().loadPageImage(item: item, page: page(3), priority: .Visible)
    #expect(result.image == nil)
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
  }

  @Test("prefetch around requests nearest surrounding pages for kavita comics")
  func prefetchAroundRequestsNearestSurroundingPagesForKavitaComics() async throws {
    let pages = source()
    pages.prefetchAround(item: item, settledPageIndex: 5, pageCount: 12)
    try await waitUntil { scope.trackedTaskCount == 0 }
    let expected = [6, 7, 8, 9, 4, 3, 2, 1]
    // Swift's pool can start jobs out of order. Check the priority order and actual requests separately.
    #expect(
      try ComicPagePrefetchWindow().candidateIndexes(settledPageIndex: 5, pageCount: 12) == expected
    )
    #expect(api.indexes.sorted() == expected.sorted())
  }

  @Test("custom prefetch window requests a larger forward-biased range for kavita comics")
  func customPrefetchWindowRequestsALargerForwardBiasedRangeForKavitaComics() async throws {
    let pages = source()
    pages.prefetchAround(
      item: sampleKavitaComic(20), settledPageIndex: 5, pageCount: 20,
      window: try ComicPagePrefetchWindow(forwardCount: 6, backwardCount: 2))
    try await waitUntil { scope.trackedTaskCount == 0 }
    #expect(api.indexes.count == 8)
    #expect(api.indexes.sorted() == [3, 4, 6, 7, 8, 9, 10, 11])
  }

  @Test("page preview uses full page image instead of kavita thumbnail endpoint")
  func pagePreviewUsesFullPageImageInsteadOfKavitaThumbnailEndpoint() async throws {
    let result = try await source().loadPagePreview(item: item, page: page(3))
    #expect(result.image != nil)
    #expect(api.indexes == [3])
    #expect(api.thumbnails.isEmpty)
  }

  @Test("page metadata uses kavita chapter dimensions before full image bytes")
  func pageMetadataUsesKavitaChapterDimensionsBeforeFullImageBytes() async throws {
    api.dimensions([
      .init(width: 800, height: 1200, pageNumber: 1),
      .init(width: 1600, height: 1000, pageNumber: 2),
    ])
    let metadata = try await source().loadPageMetadata(item: sampleKavitaComic(4), page: page(1))
    #expect(metadata == ComicPageMetadata(width: 1600, height: 1000))
    #expect(api.includeDimensions == [true])
    #expect(api.indexes.isEmpty)
  }

  @Test("wide kavita page preview uses full page image without consulting dimensions")
  func wideKavitaPagePreviewUsesFullPageImageWithoutConsultingDimensions() async throws {
    api.dimensions([
      .init(width: 800, height: 1200, pageNumber: 1),
      .init(width: 2400, height: 1200, pageNumber: 2),
    ])
    let preview = try await source().loadPagePreview(item: sampleKavitaComic(4), page: page(1))
    #expect(preview.image != nil)
    #expect(api.includeDimensions.isEmpty)
    #expect(api.indexes == [1])
    #expect(api.thumbnails.isEmpty)
  }

  @Test("page metadata falls back to full image when kavita chapter dimensions fail")
  func pageMetadataFallsBackToFullImageWhenKavitaChapterDimensionsFail() async throws {
    api.infoFailure.withLock { $0 = KavitaError("chapter info unavailable") }
    let metadata = try await source().loadPageMetadata(item: sampleKavitaComic(4), page: page(2))
    #expect(metadata == ComicPageMetadata(width: 1, height: 1))
    #expect(api.includeDimensions == [true])
    #expect(api.indexes == [2])
  }

  @Test("page preview ignores kavita chapter dimension failures")
  func pagePreviewIgnoresKavitaChapterDimensionFailures() async throws {
    api.infoFailure.withLock { $0 = KavitaError("chapter info unavailable") }
    let preview = try await source().loadPagePreview(item: sampleKavitaComic(4), page: page(2))
    #expect(preview.image != nil)
    #expect(api.includeDimensions.isEmpty)
    #expect(api.indexes == [2])
    #expect(api.thumbnails.isEmpty)
  }

  @Test("concurrent kavita metadata requests share one chapter dimensions request")
  func concurrentKavitaMetadataRequestsShareOneChapterDimensionsRequest() async throws {
    let comic = sampleKavitaComic(4)
    api.dimensions([
      .init(width: 800, height: 1200, pageNumber: 1),
      .init(width: 900, height: 1300, pageNumber: 2),
      .init(width: 1000, height: 1400, pageNumber: 3),
    ])
    let pages = source()
    let metadata = try await withThrowingTaskGroup(of: (Int, ComicPageMetadata?).self) { group in
      for spec in pages.getPages(item: comic).prefix(3) {
        group.addTask {
          (spec.pageIndex, try await pages.loadPageMetadata(item: comic, page: spec))
        }
      }
      var results: [(Int, ComicPageMetadata?)] = []
      for try await value in group { results.append(value) }
      try Task.checkCancellation()
      return results.sorted { $0.0 < $1.0 }.map(\.1)
    }
    #expect(
      metadata == [
        .init(width: 800, height: 1200), .init(width: 900, height: 1300),
        .init(width: 1000, height: 1400),
      ])
    #expect(api.includeDimensions == [true])
  }

  @Test("clearing kavita source cache clears chapter dimensions metadata")
  func clearingKavitaSourceCacheClearsChapterDimensionsMetadata() async throws {
    try await checkMetadataReset(changeServer: false)
  }

  @Test("kavita chapter dimensions metadata is keyed by server url")
  func kavitaChapterDimensionsMetadataIsKeyedByServerUrl() async throws {
    try await checkMetadataReset(changeServer: true)
  }

  private func checkMetadataReset(changeServer: Bool) async throws {
    let comic = sampleKavitaComic(4)
    let session = storedSession(accessToken: "access-token")
    if changeServer {
      try await store.save(session: session.copy { $0.baseUrl = "https://first-kavita.example" })
    }
    api.dimensions([.init(width: 800, height: 1200, pageNumber: 1)])
    let pages = source()
    let first = try await pages.loadPageMetadata(item: comic, page: page(0))
    api.dimensions([.init(width: 900, height: 1300, pageNumber: 1)])
    if changeServer {
      try await store.save(session: session.copy { $0.baseUrl = "https://second-kavita.example" })
    } else {
      pages.clear()
    }
    let second = try await pages.loadPageMetadata(item: comic, page: page(0))
    #expect(first == .init(width: 800, height: 1200))
    #expect(second == .init(width: 900, height: 1300))
    #expect(api.includeDimensions == [true, true])
  }

  @Test("page image preview warms authoritative page metadata")
  func pageImagePreviewWarmsAuthoritativePageMetadata() async throws {
    let pages = source()
    let comic = sampleKavitaComic(4)
    _ = try await pages.loadPagePreview(item: comic, page: page(2))
    let preview = try await pages.loadPagePreviewMetadata(item: comic, page: page(2))
    let metadata = try await pages.loadPageMetadata(item: comic, page: page(2))
    #expect(preview == nil)
    #expect(metadata == .init(width: 1, height: 1))
    #expect(api.indexes == [2])
    #expect(api.thumbnails.isEmpty)
  }

  @Test("preview prefetch is disabled for kavita page image previews")
  func previewPrefetchIsDisabledForKavitaPageImagePreviews() async throws {
    let pages = source()
    let comic = sampleKavitaComic(6)
    pages.prefetchPagePreviews(item: comic, pages: pages.getPages(item: comic))
    try await waitUntil { scope.trackedTaskCount == 0 }
    #expect(api.indexes.isEmpty)
    #expect(api.thumbnails.isEmpty)
  }

  @Test("preview prefetch priority is ignored for kavita page image previews")
  func previewPrefetchPriorityIsIgnoredForKavitaPageImagePreviews() async throws {
    let pages = source()
    let comic = sampleKavitaComic(6)
    pages.prefetchPagePreviews(
      item: comic, pages: pages.getPages(item: comic), priorityPageIndex: 3)
    try await waitUntil { scope.trackedTaskCount == 0 }
    #expect(api.indexes.isEmpty)
    #expect(api.thumbnails.isEmpty)
  }

  @Test("visible preview requests the matching full page image")
  func visiblePreviewRequestsTheMatchingFullPageImage() async throws {
    let comic = sampleKavitaComic(6)
    let pages = source()
    let spec = try #require(pages.getPages(item: comic).dropFirst(3).first)
    let preview = try await pages.loadPagePreview(item: comic, page: spec)
    #expect(preview.image != nil)
    #expect(api.indexes == [3])
    #expect(api.thumbnails.isEmpty)
  }

  @Test("page image preview does not reuse persistent thumbnail bytes after source recreation")
  func pageImagePreviewDoesNotReusePersistentThumbnailBytesAfterSourceRecreation() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let previews = PersistentComicPagePreviewStore(rootDirectory: root)
    _ = try await source(preview: previews).loadPagePreview(item: item, page: page(3))
    let second = RecordingKavitaPageApi()
    let preview = try await source(api: second, preview: previews).loadPagePreview(
      item: item, page: page(3))
    #expect(preview.image != nil)
    #expect(api.indexes == [3])
    #expect(api.thumbnails.isEmpty)
    #expect(second.indexes == [3])
    #expect(second.thumbnails.isEmpty)
  }

  @Test("page preview version updates after page image preview bytes are cached")
  func pagePreviewVersionUpdatesAfterPageImagePreviewBytesAreCached() async throws {
    let pages = source()
    var versions = try pages.observePagePreviewVersion(
      item: item, pages: [page(3)], options: ComicPagePreviewOptions()
    ).makeAsyncIterator()
    #expect(try await versions.next() == 0)
    let result = try await pages.loadPagePreview(item: item, page: page(3))
    #expect(result.image != nil)
    #expect(api.indexes == [3])
    #expect(api.thumbnails.isEmpty)
    #expect(try await versions.next() == 1)
  }

  @Test("clear invalidates cached kavita pages")
  func clearInvalidatesCachedKavitaPages() async throws {
    let pages = source()
    _ = try await pages.loadPageImage(item: item, page: page(3), priority: .Visible)
    pages.clear()
    _ = try await pages.loadPageImage(item: item, page: page(3), priority: .Visible)
    #expect(api.indexes == [3, 3])
  }

  @Test("clear prevents in flight request from re populating cache")
  func clearPreventsInFlightRequestFromRePopulatingCache() async throws {
    let pages = source()
    api.imagesBlocked.set(true)
    defer { api.imagesBlocked.set(false) }
    let pending = Task {
      try await pages.loadPageImage(item: item, page: page(3), priority: .Visible)
    }
    try await waitUntil { api.indexes == [3] }
    pages.clear()
    api.imagesBlocked.set(false)
    _ = try await pending.value
    _ = try await pages.loadPageImage(item: item, page: page(3), priority: .Visible)
    #expect(api.indexes == [3, 3])
  }

  @Test("cancelled visible caller cancels page request and releases coordinator")
  func cancelledVisibleCallerCancelsPageRequestAndReleasesCoordinator() async throws {
    let work = ReaderWorkCoordinator(openingGraceMillis: 0)
    let pages = source(work: work)
    api.imagesBlocked.set(true)
    defer { api.imagesBlocked.set(false) }
    let pending = Task {
      try await pages.loadPageImage(item: item, page: page(3), priority: .Visible)
    }
    try await waitUntil { api.indexes == [3] }
    #expect(work.hasVisiblePageLoads)
    pending.cancel()
    await #expect(throws: CancellationError.self) { try await pending.value }
    #expect(!work.hasVisiblePageLoads)
    api.imagesBlocked.set(false)
    try await waitUntil { scope.trackedTaskCount == 0 }
    #expect(!work.hasVisiblePageLoads)
  }

  @Test("visible load interrupts in flight metadata page request")
  func visibleLoadInterruptsInFlightMetadataPageRequest() async throws {
    let pages = source()
    api.imagesBlocked.set(true)
    defer { api.imagesBlocked.set(false) }
    let metadata = Task { try await pages.loadPageMetadata(item: item, page: page(3)) }
    try await waitUntil { api.indexes == [3] }
    let visible = Task {
      try await pages.loadPageImage(item: item, page: page(3), priority: .Visible)
    }
    try await waitUntil { api.indexes == [3, 3] }
    api.imagesBlocked.set(false)
    _ = try await metadata.value
    _ = try await visible.value
    #expect(api.indexes == [3, 3])
  }

  @Test("visible load interrupts in flight prefetched page request")
  func visibleLoadInterruptsInFlightPrefetchedPageRequest() async throws {
    let pages = source()
    api.imagesBlocked.set(true)
    defer { api.imagesBlocked.set(false) }
    pages.prefetchAround(item: item, settledPageIndex: 2, pageCount: 12)
    try await waitUntil { api.indexes.contains(3) }
    let visible = Task {
      try await pages.loadPageImage(item: item, page: page(3), priority: .Visible)
    }
    try await waitUntil { api.indexes.filter { $0 == 3 }.count == 2 }
    api.imagesBlocked.set(false)
    _ = try await visible.value
    try await waitUntil { scope.trackedTaskCount == 0 }
    #expect(api.indexes.filter { $0 == 3 }.count == 2)
  }

  @Test("completed metadata request warms byte cache before later visible load")
  func completedMetadataRequestWarmsByteCacheBeforeLaterVisibleLoad() async throws {
    let pages = source()
    api.imagesBlocked.set(true)
    defer { api.imagesBlocked.set(false) }
    let metadata = Task { try await pages.loadPageMetadata(item: item, page: page(3)) }
    try await waitUntil { api.indexes == [3] }
    api.imagesBlocked.set(false)
    try await waitUntil { scope.trackedTaskCount == 0 }
    _ = try await pages.loadPageImage(item: item, page: page(3), priority: .Visible)
    _ = try await metadata.value
    #expect(api.indexes == [3])
  }

  @Test("load aborts when kavita session is cleared before deferred byte fetch starts")
  func loadAbortsWhenKavitaSessionIsClearedBeforeDeferredByteFetchStarts() async throws {
    let credentials = ClearingStore()
    let pages = source(credentials: credentials)
    let result = try await pages.loadPageImage(item: item, page: page(3), priority: .Visible)
    #expect(result.image == nil)
    #expect(credentials.reads.withLock { $0 } == 2)
    #expect(api.indexes.isEmpty)
  }

  @Test func addedMetadataFailureRetriesAndPageFailureKeepsSuccessfulDimensions() async throws {
    let pages = source()
    api.infoFailure.withLock { $0 = KavitaError("Unavailable") }
    let fallback = try await pages.loadPageMetadata(item: item, page: page(0))
    #expect(fallback == .init(width: 1, height: 1))
    api.infoFailure.withLock { $0 = nil }
    api.dimensions([.init(width: 12, height: 13, pageNumber: 0)])
    let actual = try await pages.loadPageMetadata(item: item, page: page(0))
    #expect(actual == .init(width: 12, height: 13))
    api.imageFailure.withLock { $0 = URLError(.timedOut) }
    _ = try await pages.loadPageImage(item: item, page: page(1))
    #expect(try await pages.loadPageMetadata(item: item, page: page(0)) == actual)
    #expect(api.includeDimensions == [true, true])
  }

  @Test func addedCancelledWaiterLeavesSharedFetchRunningAndClearCancelsIt() async throws {
    let pages = source()
    api.infoBlocked.set(true)
    defer { api.infoBlocked.set(false) }
    let first = Task { try await pages.loadPageMetadata(item: item, page: page(0)) }
    try await waitUntil { api.includeDimensions == [true] }
    first.cancel()
    await #expect(throws: CancellationError.self) { try await first.value }
    #expect(scope.trackedTaskCount == 1)
    pages.clear()
    try await waitUntil { scope.trackedTaskCount == 0 }
    api.infoBlocked.set(false)
    api.dimensions([.init(width: 30, height: 40)])
    #expect(
      try await pages.loadPageMetadata(item: item, page: page(0)) == .init(width: 30, height: 40))
    #expect(api.includeDimensions == [true, true])
  }

  @Test func addedCancelledURLMetadataNeverFallsBackToPageBytes() async throws {
    let pages = source()
    api.infoFailure.withLock { $0 = URLError(.cancelled) }
    await #expect(throws: CancellationError.self) {
      try await pages.loadPageMetadata(item: item, page: page(3))
    }
    #expect(api.indexes.isEmpty)
  }

  @Test func addedScopeCancellationReleasesMetadataWaitersWithoutImageFallback() async throws {
    let pages = source()
    api.infoBlocked.set(true)
    defer { api.infoBlocked.set(false) }
    let pending = Task { try await pages.loadPageMetadata(item: item, page: page(0)) }
    try await waitUntil { api.includeDimensions == [true] }
    scope.cancel()
    await #expect(throws: CancellationError.self) { try await pending.value }
    try await waitUntil { scope.trackedTaskCount == 0 }
    #expect(api.indexes.isEmpty)
  }

  @Test func addedActiveAddressAndTrailingSlashControlMetadataCache() async throws {
    let pages = source()
    let session = storedSession(accessToken: "access-token")
    api.dimensions([.init(width: 8, height: 12)])
    _ = try await pages.loadPageMetadata(item: item, page: page(0))
    try await store.save(session: session.copy { $0.activeBaseUrl = session.baseUrl + "///" })
    _ = try await pages.loadPageMetadata(item: item, page: page(0))
    #expect(api.includeDimensions == [true])
    try await store.save(
      session: session.copy {
        $0.backupBaseUrl = "https://backup.example"
        $0.activeBaseUrl = $0.backupBaseUrl
      })
    api.dimensions([.init(width: 10, height: 15)])
    #expect(
      try await pages.loadPageMetadata(item: item, page: page(0)) == .init(width: 10, height: 15))
    #expect(api.includeDimensions == [true, true])
  }

  @Test func addedLiteralMetadataKeysAndDimensionNumbering() async throws {
    let pages = source()
    api.dimensions([
      .init(width: 5, height: 6, pageNumber: 0), .init(width: 7, height: 8),
      .init(width: 10, height: 11, pageNumber: 0), .init(width: -1, height: 9, pageNumber: 1),
      .init(width: 30, height: 40, pageNumber: 12),
    ])
    let first = item.copy { $0.remoteFileType = "é" }
    let second = item.copy { $0.remoteFileType = "e\u{301}" }
    #expect(
      try await pages.loadPageMetadata(item: first, page: page(0)) == .init(width: 10, height: 11))
    #expect(
      try await pages.loadPageMetadata(item: first, page: page(1)) == .init(width: 7, height: 8))
    api.dimensions([.init(width: 42, height: 55)])
    #expect(
      try await pages.loadPageMetadata(item: second, page: page(0)) == .init(width: 42, height: 55))
    #expect(api.includeDimensions == [true, true])
    #expect(api.indexes.isEmpty)
  }
}

private func sampleKavitaComic(_ count: Int, format: FormatType = .CBZ) -> ReadableItem {
  ReadableItem(
    id: SourceType.KAVITA.remoteItemId("chapter-1"), sourceType: .KAVITA,
    libraryId: SourceType.KAVITA.remoteLibraryId("library-1"), remoteId: "chapter-1",
    title: "Remote Comic", format: format, pageCount: count)
}

// Visible loads re-read the session inline on Swift. Clear precisely at that second read.
private final class ClearingStore: KavitaCredentialStore {
  private let flow = CurrentValueFlow<KavitaStoredSession?>(
    storedSession(accessToken: "access-token"))
  let reads = Mutex(0)
  var sessionFlow: CurrentValueFlow<KavitaStoredSession?> {
    if reads.withLock({
      $0 += 1
      return $0
    }) == 2 {
      flow.set(nil)
    }
    return flow
  }
  func save(session: KavitaStoredSession) async throws { flow.set(session) }
  func clear() async throws { flow.set(nil) }
}

private final class RecordingKavitaPageApi: StubKavitaApi {
  // Hold the target page only. Other prefetch jobs can take both permits before page 3 starts.
  let imagesBlocked = CurrentValueFlow(false)
  let infoBlocked = CurrentValueFlow(false)
  let imageFailure = Mutex<(any Error)?>(nil)
  let infoFailure = Mutex<(any Error)?>(nil)
  private let info = Mutex(KavitaChapterInfoDto())
  private let calls = Mutex((images: [Int](), thumbnails: [Int](), dimensions: [Bool]()))
  var indexes: [Int] { calls.withLock { $0.images } }
  var thumbnails: [Int] { calls.withLock { $0.thumbnails } }
  var includeDimensions: [Bool] { calls.withLock { $0.dimensions } }

  func dimensions(_ values: [KavitaFileDimensionDto]) {
    info.withLock { $0 = .init(pageDimensions: values) }
  }

  private func waitForRelease(_ blocked: CurrentValueFlow<Bool>) async throws {
    for try await waiting in blocked {
      if !waiting { break }
    }
    try Task.checkCancellation()
  }

  func getChapterInfo(accessToken: String, chapterId: String, includeDimensions: Bool) async throws
    -> KavitaChapterInfoDto
  {
    calls.withLock { $0.dimensions.append(includeDimensions) }
    if let failure = infoFailure.withLock({ $0 }) { throw failure }
    try await waitForRelease(infoBlocked)
    return info.withLock { $0 }
  }

  func downloadPageImage(accessToken: String, chapterId: String, pageIndex: Int, apiKey: String?)
    async throws -> Data
  {
    calls.withLock { $0.images.append(pageIndex) }
    if let failure = imageFailure.withLock({ $0 }) { throw failure }
    if pageIndex == 3 { try await waitForRelease(imagesBlocked) }
    return testPNG
  }

  func downloadPageThumbnail(
    accessToken: String, chapterId: String, pageNumber: Int, apiKey: String?
  ) async throws -> Data {
    calls.withLock { $0.thumbnails.append(pageNumber) }
    try await waitForRelease(imagesBlocked)
    return testPNG
  }
}

private let testPNG = Data([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0,
  0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99, 0x3D, 0x1D, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45,
  0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
])
