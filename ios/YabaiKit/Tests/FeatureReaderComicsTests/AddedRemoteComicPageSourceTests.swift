import CoreCommon
import CoreGraphics
import CoreModel
import DataRepository
import FeatureReaderCore
import Foundation
import ImageIO
import Synchronization
import Testing
@testable import FeatureReaderComics

private struct RemoteTestSession: StoredSourceSession {
  var sourceType = SourceType.KAVITA
  var displayName = "Test"
  var baseUrl = "https://reader.test///"
  var backupBaseUrl: String?
  var activeBaseUrl: String?
  var username = "reader"
}
private final class RemoteTestDriver: RemoteComicPageDriver, Sendable {
  let session = Mutex<RemoteTestSession?>(RemoteTestSession())
  let strategy = Mutex(RemoteComicPagePreviewStrategy.CachedPageImage)
  let downloads = Mutex(0), previews = Mutex(0), failures = Mutex(0)
  let pageCalls = CurrentValueFlow<[Int]>([])
  let previewCalls = CurrentValueFlow<[Int]>([])
  let pageOperation = Mutex<(@Sendable (Int) async throws -> Data?)?>(nil)
  let operation: @Sendable () async throws -> Data?
  init(_ operation: @escaping @Sendable () async throws -> Data?) { self.operation = operation }
  var pagePreviewStrategy: RemoteComicPagePreviewStrategy { strategy.withLock { $0 } }
  func activeSessionFor(item: ReadableItem) -> RemoteTestSession? { session.withLock { $0 } }
  func downloadPageBytes(session: RemoteTestSession, item: ReadableItem, page: ComicPageSpec) async throws -> Data? {
    downloads.withLock { $0 += 1 }; pageCalls.update { $0.append(page.pageIndex) }
    if let custom = pageOperation.withLock({ $0 }) { return try await custom(page.pageIndex) }
    return try await operation()
  }
  func downloadPagePreviewBytes(session: RemoteTestSession, item: ReadableItem, page: ComicPageSpec) async throws -> Data? {
    previews.withLock { $0 += 1 }; previewCalls.update { $0.append(page.pageIndex) }; return try await operation()
  }
  func onReaderContentFailure(item: ReadableItem, error: any Error) { failures.withLock { $0 += 1 } }
}
private func remoteItem(_ count: Int? = 4) -> ReadableItem {
  .init(id: "book", sourceType: .KAVITA, libraryId: "library", title: "A comic", format: .CBZ, pageCount: count)
}
private func remoteSource(_ driver: RemoteTestDriver, store: PersistentComicPagePreviewStore? = nil, coordinator: ReaderWorkCoordinator = ReaderWorkCoordinator()) -> RemoteComicPageSource<RemoteTestDriver> {
  .init(sourceType: .KAVITA, supportedFormats: [.CBZ, .CBR], missingSessionMessage: "Connect first.", scope: TaskScope(), previewStore: store, readerWorkCoordinator: coordinator, driver: driver)
}
private func remotePNG() throws -> Data {
  let context = try #require(CGContext(data: nil, width: 8, height: 12, bitsPerComponent: 8, bytesPerRow: 32, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
  let image = try #require(context.makeImage())
  let data = NSMutableData()
  let destination = try #require(CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil))
  CGImageDestinationAddImage(destination, image, nil)
  #expect(CGImageDestinationFinalize(destination))
  return data as Data
}
/// A test-owned gate: no scheduler delays or sleeps.
actor RemoteGate {
  var open = false
  var continuations: [CheckedContinuation<Void, Never>] = []
  func wait() async { if open { return }; await withCheckedContinuation { continuations.append($0) } }
  func release() { open = true; let pending = continuations; continuations = []; pending.forEach { $0.resume() } }
}

struct AddedRemoteComicPageSourceTests {
  @Test("added: pages and exact cache keys") func pagesAndKeys() {
    let source = remoteSource(RemoteTestDriver { nil })
    let item = remoteItem()
    let pages = source.getPages(item: item)
    #expect(pages.map(\.id) == ["0", "1", "2", "3"])
    #expect(pages.map(\.pageIndex) == [0, 1, 2, 3])
    #expect(pages[0].contentDescription == "\(item.libraryDisplayLabel()) page 1")
    #expect(source.getPages(item: remoteItem(nil)).isEmpty)
    #expect(source.getPages(item: remoteItem(-1)).isEmpty)
    var wrong = item; wrong.sourceType = .LOCAL
    #expect(source.getPages(item: wrong).isEmpty)
    wrong = item; wrong.format = .PDF
    #expect(source.getPages(item: wrong).isEmpty)
    #expect(cacheIdentityKey(item) == "KAVITA::book::::::::4")
    let key = pageCacheKey(baseUrl: "https://reader.test///", itemKey: cacheIdentityKey(item), pageId: "0")
    #expect(key == "https://reader.test::KAVITA::book::::::::4::0")
    #expect(pagePreviewCacheKey(pageCacheKey: key, options: .default, byteSource: .DedicatedPreview) == "https://reader.test::KAVITA::book::::::::4::0::preview:v4:dedicated:220:90000")
    #expect(pagePreviewPrefetchKey(baseUrl: "https://reader.test/", itemKey: cacheIdentityKey(item), options: .default) == "https://reader.test::KAVITA::book::::::::4::preview-prefetch:220:90000")
  }
  @Test("added: image failures and failure hook") func failures() async throws {
    let item = remoteItem(), page = sampleRasterPage(0)
    let empty = RemoteTestDriver { nil }, emptySource = remoteSource(RemoteTestDriver { nil })
    #expect(try await emptySource.loadPageImage(item: item, page: page) == .failure("Unable to load this page."))
    var wrong = item; wrong.sourceType = .LOCAL
    #expect(try await emptySource.loadPageImage(item: wrong, page: page) == .failure("Unsupported source."))
    empty.session.withLock { $0 = nil }
    let missing = remoteSource(empty)
    #expect(try await missing.loadPageImage(item: item, page: page) == .failure("Connect first."))
    #expect(try await missing.loadPageMetadata(item: item, page: page) == nil)
    #expect(try await remoteSource(RemoteTestDriver { Data([1, 2]) }).loadPageImage(item: item, page: page) == .failure("Unable to decode this page."))
    let throwing = RemoteTestDriver { throw CocoaError(.fileReadUnknown) }
    #expect(try await remoteSource(throwing).loadPageImage(item: item, page: page) == .failure("Unable to load this page."))
    #expect(throwing.failures.withLock { $0 } == 1)
  }
  @Test("added: successful image caches metadata and normalizes trailing slashes") func cachedImage() async throws {
    let png = try remotePNG(), driver = RemoteTestDriver { try remotePNG() }, item = remoteItem()
    #expect(!png.isEmpty)
    let source = remoteSource(driver), page = source.getPages(item: item)[0]
    let first = try await source.loadPageImage(item: item, page: page)
    #expect(first.image != nil)
    driver.session.withLock { $0?.baseUrl = "https://reader.test" }
    #expect(try await source.loadPageImage(item: item, page: page) == first)
    #expect(try await source.loadPageMetadata(item: item, page: page) == ComicPageMetadata(width: 8, height: 12))
    #expect(driver.downloads.withLock { $0 } == 1)
  }
  @Test("added: shared request cancellation interrupts an uncancelled waiter") func cancelledShared() async throws {
    let started = RemoteGate(), release = RemoteGate()
    let driver = RemoteTestDriver { await started.release(); await release.wait(); return try remotePNG() }
    let source = remoteSource(driver), item = remoteItem(), page = sampleRasterPage(0)
    let task = Task { try await source.loadPageImage(item: item, page: page, priority: .Prefetch) }
    await started.wait(); source.clear()
    #expect(try await task.value == .failure("Page prefetch was interrupted."))
    await release.release()
  }
  @Test("added: cancelled awaiter rethrows independently of shared download") func cancelledAwaiter() async throws {
    let started = RemoteGate(), release = RemoteGate()
    let driver = RemoteTestDriver { await started.release(); await release.wait(); return try remotePNG() }
    let source = remoteSource(driver), item = remoteItem(), page = sampleRasterPage(0)
    let task = Task { try await source.loadPageImage(item: item, page: page, priority: .Prefetch) }
    await started.wait(); task.cancel()
    do { _ = try await task.value; Issue.record("Expected cancellation") } catch { #expect(error is CancellationError) }
    await release.release()
    #expect(driver.failures.withLock { $0 } == 0)
  }
  @Test("added: all preview strategies and persistent dedicated key") func previews() async throws {
    let item = remoteItem(), driver = RemoteTestDriver { try remotePNG() }
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = PersistentComicPagePreviewStore(rootDirectory: directory)
    let source = remoteSource(driver, store: store), page = source.getPages(item: item)[0]
    #expect(try await source.loadPagePreview(item: item, page: page) == .unavailable)
    _ = try await source.loadPageImage(item: item, page: page)
    #expect(try await source.loadPagePreview(item: item, page: page).image != nil)
    #expect(try await source.loadCachedPagePreviewMetadata(item: item, page: page) == .init(width: 8, height: 12))
    driver.strategy.withLock { $0 = .DedicatedPreview }
    #expect(try await source.loadPagePreviewMetadata(item: item, page: page) == nil)
    #expect(try await source.loadPagePreview(item: item, page: page).image != nil)
    let exact = "https://reader.test::KAVITA::book::::::::4::0::preview:v4:dedicated:220:90000"
    #expect(FileManager.default.fileExists(atPath: directory.appendingPathComponent(exact.sha256Hex() + ".bin").path))
    source.clear()
    #expect(try await source.loadPagePreview(item: item, page: page).image != nil)
    #expect(driver.previews.withLock { $0 } == 1)
    driver.strategy.withLock { $0 = .PageImagePreview }
    #expect(try await source.loadPagePreview(item: item, page: page).image != nil)
    #expect(driver.downloads.withLock { $0 } == 2)
    #expect(try await source.loadPagePreviewMetadata(item: item, page: page) == nil)
  }
  @Test("added: trim retains near bitmaps but clear drops all") func trim() async throws {
    let driver = RemoteTestDriver { try remotePNG() }, item = remoteItem()
    let source = remoteSource(driver), pages = source.getPages(item: item)
    let first = try await source.loadPageImage(item: item, page: pages[0])
    _ = try await source.loadPageImage(item: item, page: pages[3])
    let retention = try ReaderPageCacheRetention(item: item, pageIds: ["0"])
    source.trimMemoryCaches(request: .dropPreviewsAndDistantPages(retention))
    #expect(try await source.loadPageImage(item: item, page: pages[0]) == first)
    _ = try await source.loadPageImage(item: item, page: pages[3])
    #expect(driver.downloads.withLock { $0 } == 3)
    source.trimMemoryCaches(request: .ClearAll)
    _ = try await source.loadPageImage(item: item, page: pages[0])
    #expect(driver.downloads.withLock { $0 } == 4)
  }
  @Test("added: preview version starts at zero and sums successful keys") func versions() async throws {
    let driver = RemoteTestDriver { try remotePNG() }, item = remoteItem(), source = remoteSource(RemoteTestDriver { nil })
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let noSession = remoteSource(driver, store: PersistentComicPagePreviewStore(rootDirectory: directory))
    driver.session.withLock { $0 = nil }
    var absent = noSession.observePagePreviewVersion(item: item, pages: [], options: .default).makeAsyncIterator()
    #expect(try await absent.next() == 0); #expect(try await absent.next() == nil)
    _ = source
    driver.session.withLock { $0 = RemoteTestSession() }
    driver.strategy.withLock { $0 = .DedicatedPreview }
    let pages = noSession.getPages(item: item)
    var versions = noSession.observePagePreviewVersion(item: item, pages: pages, options: .default).makeAsyncIterator()
    #expect(try await versions.next() == 0)
    _ = try await noSession.loadPagePreview(item: item, page: pages[0])
    #expect(try await versions.next() == 1)
    noSession.clear()
    _ = try await noSession.loadPagePreview(item: item, page: pages[0])
    #expect(driver.previews.withLock { $0 } == 1)
    _ = try await noSession.loadPagePreview(item: item, page: pages[1])
    #expect(try await versions.next() == 2)
  }
  @Test("added: LRU promotion replacement oversized trim and snapshot") func lru() {
    let cache = ComicSizedLRU<Int>(maximum: 5, sizeOf: { $0 })
    cache.put("a", 2); cache.put("b", 2)
    #expect(cache.snapshot == ["a", "b"])
    #expect(cache["a"] == 2); #expect(cache.snapshot == ["b", "a"])
    cache.put("c", 2); #expect(cache.snapshot == ["a", "c"])
    cache.put("a", 1); #expect(cache.size == 3); #expect(cache.snapshot == ["c", "a"])
    cache.put("huge", 6); #expect(cache.snapshot.isEmpty); #expect(cache.size == 0)
    cache.put("a", 1); cache.removeKeys { $0 == "a" }; #expect(cache.snapshot.isEmpty)
  }
  @Test("added: retention clamping ordering blank id and pressure mapping") func retention() throws {
    let item = remoteItem(), pages = samplePages(count: 4)
    #expect(try readerPageCacheRetentionFor(item: item, pages: [], currentPageIndex: nil) == nil)
    #expect(try readerPageCacheRetentionFor(item: item, pages: pages, currentPageIndex: nil)?.pageIds == ["page-0", "page-1"])
    let retained = try readerPageCacheRetentionFor(item: item, pages: pages, currentPageIndex: 99)
    #expect(retained?.pageIds.map { $0 } == ["page-2", "page-3"])
    #expect(try readerPageCacheRetentionFor(item: item, pages: pages, currentPageIndex: -5)?.pageIds == ["page-0", "page-1"])
    var blank = item; blank.id = " \t\n"
    #expect(throws: ComicReaderError.self) { try ReaderPageCacheRetention(item: blank, pageIds: []) }
    #expect(readerMemoryTrimRequest(for: .appBackgrounded, retention: retained) == .dropPreviewsAndDistantPages(retained))
    #expect(readerMemoryTrimRequest(for: .memoryWarning, retention: retained) == .ClearAll)
  }
}

extension AddedRemoteComicPageSourceTests {
  @Test("added: two prefetch callers share one download") func sharedDownload() async throws {
    let started = RemoteGate(), release = RemoteGate()
    let driver = RemoteTestDriver { await started.release(); await release.wait(); return try remotePNG() }
    let source = remoteSource(driver), item = remoteItem(), page = sampleRasterPage(0)
    let a = Task { try await source.loadPageImage(item: item, page: page, priority: .Prefetch) }
    await started.wait()
    let b = Task { try await source.loadPageImage(item: item, page: page, priority: .Prefetch) }
    while source.pendingByteWaiterCount < 2 { await Task.yield() }
    #expect(driver.downloads.withLock { $0 } == 1)
    await release.release()
    #expect(try await a.value.image != nil); #expect(try await b.value.image != nil)
  }
  @Test("added: visible load cancels prefetch and downloads inline") func visiblePreempts() async throws {
    let started = RemoteGate(), release = RemoteGate(), calls = Mutex(0)
    let driver = RemoteTestDriver {
      let call = calls.withLock { $0 += 1; return $0 }
      if call == 1 { await started.release(); await release.wait() }
      return try remotePNG()
    }
    let source = remoteSource(driver), item = remoteItem(), page = sampleRasterPage(0)
    let prefetch = Task { try await source.loadPageImage(item: item, page: page, priority: .Prefetch) }
    await started.wait()
    #expect(try await source.loadPageImage(item: item, page: page).image != nil)
    #expect(try await prefetch.value == .failure("Page prefetch was interrupted."))
    #expect(driver.downloads.withLock { $0 } == 2)
    await release.release()
  }
  @Test("added: visible generation change prevents late cache population") func visibleGeneration() async throws {
    let started = RemoteGate(), release = RemoteGate(), calls = Mutex(0)
    let driver = RemoteTestDriver {
      let call = calls.withLock { $0 += 1; return $0 }
      if call == 1 { await started.release(); await release.wait() }
      return try remotePNG()
    }
    let source = remoteSource(driver), item = remoteItem(), page = sampleRasterPage(0)
    let visible = Task { try await source.loadPageImage(item: item, page: page) }
    await started.wait(); source.clear(); await release.release()
    #expect(try await visible.value.image != nil)
    #expect(try await source.loadPageImage(item: item, page: page).image != nil)
    #expect(driver.downloads.withLock { $0 } == 2)
  }
  @Test("added: metadata shared cancellation returns nil") func cancelledMetadata() async throws {
    let started = RemoteGate(), release = RemoteGate()
    let driver = RemoteTestDriver { await started.release(); await release.wait(); return try remotePNG() }
    let source = remoteSource(driver), item = remoteItem(), page = sampleRasterPage(0)
    let metadata = Task { try await source.loadPageMetadata(item: item, page: page) }
    await started.wait(); source.clear()
    #expect(try await metadata.value == nil)
    await release.release()
  }
  @Test("added: cached preview joins in-flight page bytes") func previewJoinsPage() async throws {
    let started = RemoteGate(), release = RemoteGate()
    let driver = RemoteTestDriver { await started.release(); await release.wait(); return try remotePNG() }
    let source = remoteSource(driver), item = remoteItem(), page = sampleRasterPage(0)
    let image = Task { try await source.loadPageImage(item: item, page: page, priority: .Prefetch) }
    await started.wait()
    let preview = Task { try await source.loadPagePreview(item: item, page: page) }
    while source.pendingByteWaiterCount < 2 { await Task.yield() }
    await release.release()
    #expect(try await preview.value.image != nil); #expect(try await image.value.image != nil)
    #expect(driver.downloads.withLock { $0 } == 1)
  }
  @Test("added: cached metadata reads the persistent cached-page key") func metadataStore() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = PersistentComicPagePreviewStore(rootDirectory: directory), driver = RemoteTestDriver { nil }
    let source = remoteSource(driver, store: store), item = remoteItem(), page = source.getPages(item: item)[0]
    #expect(try await source.loadCachedPagePreviewMetadata(item: item, page: page) == nil)
    try await store.writeBytes(key: "https://reader.test::KAVITA::book::::::::4::0::preview:v4:cached-page:220:90000", bytes: remotePNG())
    #expect(try await source.loadCachedPagePreviewMetadata(item: item, page: page) == .init(width: 8, height: 12))
    #expect(driver.downloads.withLock { $0 } == 0)
  }
  @Test("added: preview warming same priority no-op and clear quiet cancellation") func previewWarming() async throws {
    let started = RemoteGate(), blocker = ComicAsyncSemaphore(permits: 0), cancelled = RemoteGate()
    let driver = RemoteTestDriver {
      await started.release()
      do { try await blocker.acquire() } catch { await cancelled.release(); throw error }
      return try remotePNG()
    }
    driver.strategy.withLock { $0 = .DedicatedPreview }
    let source = remoteSource(driver), item = remoteItem(), pages = source.getPages(item: item)
    source.prefetchPagePreviews(item: item, pages: pages, options: .default, priorityPageIndex: 2)
    await started.wait()
    source.prefetchPagePreviews(item: item, pages: pages, options: .default, priorityPageIndex: 2)
    #expect(source.previewPrefetchJobCount == 1)
    #expect(driver.previews.withLock { $0 } == 1)
    source.clear(); await cancelled.wait()
    #expect(source.previewPrefetchJobCount == 0)
  }
  @Test("added: prefetch ignores one page wrong source and non-dedicated preview strategy") func ignoredPrefetch() {
    let driver = RemoteTestDriver { Issue.record("Unexpected download"); return nil }
    let source = remoteSource(driver), item = remoteItem()
    source.prefetchAround(item: item, settledPageIndex: 0, pageCount: 1)
    var wrong = item; wrong.sourceType = .LOCAL
    source.prefetchAround(item: wrong, settledPageIndex: 0, pageCount: 4)
    source.prefetchPagePreviews(item: item, pages: source.getPages(item: item), options: .default, priorityPageIndex: 0)
    #expect(driver.downloads.withLock { $0 } == 0)
    #expect(driver.previews.withLock { $0 } == 0)
  }
}

extension AddedRemoteComicPageSourceTests {
  @Test("added: prefetch waits for visible work coordinator lease") func waitsForVisible() async throws {
    let coordinator = ReaderWorkCoordinator(), started = RemoteGate(), release = RemoteGate()
    let visible = Task {
      try await coordinator.runVisiblePageLoad(itemId: "visible") {
        await started.release(); await release.wait(); try Task.checkCancellation()
      }
    }
    await started.wait()
    let driver = RemoteTestDriver {
      #expect(coordinator.isReaderBestEffortWorkAllowed)
      return try remotePNG()
    }
    let source = remoteSource(driver, coordinator: coordinator), item = remoteItem(), entered = RemoteGate()
    let task = Task { await entered.release(); return try await source.loadPageImage(item: item, page: sampleRasterPage(0), priority: .Prefetch) }
    await entered.wait()
    #expect(driver.downloads.withLock { $0 } == 0)
    await release.release(); try await visible.value
    #expect(try await task.value.image != nil)
  }
  @Test("added: metadata loads bytes once and caches bounds") func metadataDownloads() async throws {
    let driver = RemoteTestDriver { try remotePNG() }, item = remoteItem(), source = remoteSource(RemoteTestDriver { nil })
    _ = source
    let actual = remoteSource(driver), page = sampleRasterPage(0)
    #expect(try await actual.loadPageMetadata(item: item, page: page) == .init(width: 8, height: 12))
    #expect(try await actual.loadPageMetadata(item: item, page: page) == .init(width: 8, height: 12))
    #expect(driver.downloads.withLock { $0 } == 1)
  }
  @Test("added: memory cache trim drops bytes and previews but retains metadata") func memoryCaches() throws {
    let memory = ComicPageMemoryCaches(), bytes = try remotePNG()
    let image = try #require(decodeComicPageImage(bytes: bytes)), preview = try #require(try decodeComicPagePreview(bytes: bytes))
    memory.pageBitmapCache.put("keep", image); memory.pageBitmapCache.put("drop", image)
    memory.pageMetadataCache.put("drop", .init(width: 8, height: 12))
    memory.pageBytesCache.put("keep", bytes); memory.previewBytesCache.put("keep", bytes); memory.pagePreviewCache.put("keep", preview)
    memory.trimForMemory(retainPage: { $0 == "keep" })
    #expect(memory.pageBitmapCache["keep"] == image); #expect(memory.pageBitmapCache["drop"] == nil)
    #expect(memory.pageMetadataCache["drop"] != nil)
    #expect(memory.pageBytesCache["keep"] == nil); #expect(memory.previewBytesCache["keep"] == nil); #expect(memory.pagePreviewCache["keep"] == nil)
    memory.evictKeys { $0 == "drop" }; #expect(memory.pageMetadataCache["drop"] == nil)
    memory.evictAll(); #expect(memory.pageBitmapCache["keep"] == nil)
  }
}

extension AddedRemoteComicPageSourceTests {
  @Test("added: prefetch window skips cached pages and retargets running work") func prefetchRetarget() async throws {
    let driver = RemoteTestDriver { try remotePNG() }, item = remoteItem(8)
    let source = remoteSource(driver), pages = source.getPages(item: item)
    _ = try await source.loadPageImage(item: item, page: pages[1])
    let blockers = (0..<8).map { _ in ComicAsyncSemaphore(permits: 0) }
    let cancelled = CurrentValueFlow<[Int]>([])
    driver.pageOperation.withLock { $0 = { page in
      do { try await blockers[page].acquire() }
      catch { cancelled.update { $0.append(page) }; throw error }
      return try remotePNG()
    } }
    let window = try ComicPagePrefetchWindow(forwardCount: 2, backwardCount: 0)
    #expect(window.candidateIndexes(settledPageIndex: 0, pageCount: 8) == [1, 2])
    source.prefetchAround(item: item, settledPageIndex: 0, pageCount: 8, window: window)
    for try await calls in driver.pageCalls { if calls.contains(2) { break } }
    #expect(driver.pageCalls.value == [1, 2])
    source.prefetchAround(item: item, settledPageIndex: 4, pageCount: 8, window: window)
    for try await calls in driver.pageCalls { if calls.contains(5) && calls.contains(6) { break } }
    #expect(Set(driver.pageCalls.value) == [1, 2, 5, 6])
    // Retarget cancels the caller job; its scope-owned shared byte download survives.
    #expect(!cancelled.value.contains(2))
    source.clear()
    for try await calls in cancelled { if calls.contains(2) { break } }
  }
  @Test("added: preview priority sorting and changed priority restarts") func previewPriority() async throws {
    let blocker = ComicAsyncSemaphore(permits: 0), cancelled = CurrentValueFlow(0)
    let driver = RemoteTestDriver {
      do { try await blocker.acquire() }
      catch { cancelled.update { $0 += 1 }; throw error }
      return try remotePNG()
    }
    driver.strategy.withLock { $0 = .DedicatedPreview }
    let source = remoteSource(driver), item = remoteItem(6), pages = source.getPages(item: item)
    #expect(sortedByPriority(pages, 3).map(\.pageIndex) == [3, 2, 4, 1, 5, 0])
    #expect(sortedByPriority(pages, nil) == pages)
    source.prefetchPagePreviews(item: item, pages: pages, options: .default, priorityPageIndex: 3)
    for try await calls in driver.previewCalls { if !calls.isEmpty { break } }
    source.prefetchPagePreviews(item: item, pages: pages, options: .default, priorityPageIndex: 0)
    for try await count in cancelled { if count >= 1 { break } }
    for try await calls in driver.previewCalls { if calls.count >= 2 { break } }
    #expect(source.previewPrefetchJobCount == 1)
    source.clear()
  }
}

extension AddedRemoteComicPageSourceTests {
  @Test("added: scope cancellation broadcasts even before an uncooperative download returns") func scopeCancellation() async throws {
    let scope = TaskScope(), started = RemoteGate(), release = RemoteGate()
    let driver = RemoteTestDriver { await started.release(); await release.wait(); return try remotePNG() }
    let source = RemoteComicPageSource(sourceType: .KAVITA, supportedFormats: [.CBZ], missingSessionMessage: "Missing", scope: scope, driver: driver)
    let task = Task { try await source.loadPageImage(item: remoteItem(), page: sampleRasterPage(0), priority: .Prefetch) }
    await started.wait(); scope.cancel()
    #expect(try await task.value == .failure("Page prefetch was interrupted."))
    await release.release()
  }
  @Test("added: cancelled URL download does not invoke failure hook") func urlCancellation() async throws {
    let started = RemoteGate(), gate = ComicAsyncSemaphore(permits: 0), finished = RemoteGate()
    let driver = RemoteTestDriver {
      await started.release()
      do { try await gate.acquire(); return nil }
      catch { await finished.release(); throw URLError(.cancelled) }
    }
    let source = remoteSource(driver)
    let task = Task { try await source.loadPageImage(item: remoteItem(), page: sampleRasterPage(0), priority: .Prefetch) }
    await started.wait(); source.clear(); await finished.wait()
    #expect(try await task.value == .failure("Page prefetch was interrupted."))
    #expect(driver.failures.withLock { $0 } == 0)
  }
}

extension AddedRemoteComicPageSourceTests {
  @Test("added: fix round 1, cancelled warming keeps its permit until download cleanup completes")
  func fixRound1WarmingCleanup() async throws {
    #expect(ComicPageLoaderCacheSizing.PREVIEW_PREFETCH_CONCURRENCY == 1)
    let started = RemoteGate(), cleanupStarted = RemoteGate(), releaseCleanup = RemoteGate()
    let replacementStarted = RemoteGate(), releaseReplacement = RemoteGate()
    let blocker = ComicAsyncSemaphore(permits: 0), calls = Mutex(0), cleanupFinished = Mutex(false)
    let driver = RemoteTestDriver {
      let call = calls.withLock { $0 += 1; return $0 }
      if call == 1 {
        await started.release()
        do { try await blocker.acquire() }
        catch {
          await cleanupStarted.release()
          await releaseCleanup.wait()
          cleanupFinished.withLock { $0 = true }
          throw error
        }
      } else {
        #expect(cleanupFinished.withLock { $0 }, "Replacement must wait for cancelled download cleanup")
        await replacementStarted.release()
        await releaseReplacement.wait()
      }
      return nil
    }
    driver.strategy.withLock { $0 = .DedicatedPreview }
    let scope = TaskScope(), item = remoteItem(2)
    let source = RemoteComicPageSource(sourceType: .KAVITA, supportedFormats: [.CBZ], missingSessionMessage: "Missing", scope: scope, driver: driver)
    defer { scope.cancel() }
    let pages = source.getPages(item: item)
    source.prefetchPagePreviews(item: item, pages: [pages[0]], options: .default, priorityPageIndex: 0)
    await started.wait()
    let otherAwaiter = Task { try await source.loadPagePreview(item: item, page: pages[0]) }
    while source.pendingPreviewByteWaiterCount < 2 { await Task.yield() }
    source.prefetchPagePreviews(item: item, pages: [pages[1]], options: .default, priorityPageIndex: 1)
    await cleanupStarted.wait()
    // Broadcasting cancellation must not wait for transport cleanup, even though its owner does.
    #expect(try await otherAwaiter.value == .unavailable)
    #expect(!cleanupFinished.withLock { $0 })
    // Wait for either the correct join + queued replacement, or the erroneous second download.
    while calls.withLock({ $0 }) < 2 &&
      !(source.pendingPreviewCompletionWaiterCount == 1 && source.pendingPreviewPrefetchWaiterCount == 1) {
      await Task.yield()
    }
    #expect(calls.withLock { $0 } == 1, "Cancelled warm must still hold the sole prefetch permit")
    await releaseCleanup.release()
    await replacementStarted.wait()
    #expect(driver.previewCalls.value == [0, 1])
    await releaseReplacement.release()
    while source.previewPrefetchJobCount != 0 { await Task.yield() }
  }

  @Test("added: fix round 1, preview version collector survives download scope cancellation")
  func fixRound1VersionCollectorLifetime() async throws {
    let scope = TaskScope(), driver = RemoteTestDriver { try remotePNG() }, item = remoteItem()
    let source = RemoteComicPageSource(sourceType: .KAVITA, supportedFormats: [.CBZ], missingSessionMessage: "Missing", scope: scope, driver: driver)
    let pages = source.getPages(item: item)
    // Visible downloads run inline, and cached-page preview decoding needs no download-scope task.
    #expect(try await source.loadPageImage(item: item, page: pages[0]).image != nil)
    let subscribed = RemoteGate(), versionBumped = RemoteGate()
    let collector = Task<Void, any Error> {
      var versions = source.observePagePreviewVersion(item: item, pages: pages, options: .default).makeAsyncIterator()
      let initial = try await versions.next()
      #expect(initial == 0)
      await subscribed.release()
      await versionBumped.wait()
      #expect(!Task.isCancelled)
      let bumped = try await versions.next()
      #expect(bumped == 1)
    }
    await subscribed.wait()
    scope.cancel()
    #expect(try await source.loadPagePreview(item: item, page: pages[0]).image != nil)
    await versionBumped.release()
    try await collector.value
    #expect(driver.downloads.withLock { $0 } == 1)
  }
}
