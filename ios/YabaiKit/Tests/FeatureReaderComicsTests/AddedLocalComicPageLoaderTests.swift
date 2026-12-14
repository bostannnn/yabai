import CoreCommon
import CoreModel
import FeatureReaderCore
import Foundation
import Synchronization
import Testing
@testable import FeatureReaderComics

struct AddedLocalComicPageLoaderTests {
  @Test("added: local shared request survives one cancelled waiter") func sharedWaiter() async throws {
    let codec = RecordingComicArchiveCodec(), item = sampleLocalComic(), record = sampleLocalRecord()
    let loader = makeLocalLoader(codec)
    codec.beginBlockingReads()
    let first = Task { try await loader.loadPageMetadata(item: item, record: record, entryName: "0.png") }
    try await codec.awaitReads(1)
    let second = Task { try await loader.loadPageMetadata(item: item, record: record, entryName: "0.png") }
    while loader.pendingByteWaiterCount < 2 { await Task.yield() }
    first.cancel()
    await #expect(throws: CancellationError.self) { try await first.value }
    codec.releaseBlockedReads()
    #expect(try await second.value == ComicPageMetadata(width: 1, height: 1))
    #expect(codec.count("0.png") == 1)
  }
  @Test("added: scope cancellation broadcasts while an archive ignores cancellation") func cancelledScope() async throws {
    let codec = RecordingComicArchiveCodec(), scope = TaskScope(), release = RemoteGate()
    let loader = makeLocalLoader(codec, scope: scope), item = sampleLocalComic(), record = sampleLocalRecord()
    codec.operation.withLock { $0 = { await release.wait(); return LOCAL_TEST_PNG_BYTES } }
    let request = Task { try await loader.loadPageImage(item: item, record: record, entryName: "0.png", priority: .Prefetch) }
    try await codec.awaitReads(1); scope.cancel()
    #expect(try await request.value == .failure("Page prefetch was interrupted."))
    await release.release()
    codec.operation.withLock { $0 = nil }
    // Visible reads are inline and remain usable after the application download scope was cancelled.
    #expect(try await loader.loadPageImage(item: item, record: record, entryName: "0.png", priority: .Visible).image != nil)
    #expect(codec.count("0.png") == 2)
  }
  @Test("added: clearItem cancels only its own reads and advances its generation") func clearOne() async throws {
    let codec = RecordingComicArchiveCodec()
    let subject = makeLocalLoader(codec), item = sampleLocalComic(), record = sampleLocalRecord()
    var other = item; other.id = "another"
    let otherItem = other
    codec.beginBlockingReads()
    let first = Task { try await subject.loadPageMetadata(item: item, record: record, entryName: "0.png") }
    let second = Task { try await subject.loadPageMetadata(item: otherItem, record: record, entryName: "0.png") }
    try await codec.awaitReads(2)
    subject.clear(itemId: item.id)
    #expect(try await first.value == nil)
    codec.releaseBlockedReads()
    #expect(try await second.value != nil)
    #expect(try await subject.loadPageMetadata(item: item, record: record, entryName: "0.png") != nil)
    #expect(codec.count("0.png") == 3)
  }
  @Test("added: clearAll interrupts preview requests without fallback archive reads") func clearPreviews() async throws {
    let codec = RecordingComicArchiveCodec()
    let subject = makeLocalLoader(codec), item = sampleLocalComic(), record = sampleLocalRecord()
    codec.beginBlockingReads()
    let preview = Task { try await subject.loadPagePreview(item: item, record: record, entryName: "0.png", options: .default) }
    try await codec.awaitReads(1); subject.clearAll()
    #expect(try await preview.value == .unavailable)
    codec.releaseBlockedReads()
    #expect(codec.count("0.png") == 1)
    #expect(try await subject.loadPagePreview(item: item, record: record, entryName: "0.png", options: .default).image != nil)
    #expect(codec.count("0.png") == 2)
  }
  @Test("added: preview persistence, exact keys and version collection") func persistenceAndVersion() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let codec = RecordingComicArchiveCodec(), scope = TaskScope(), store = PersistentComicPagePreviewStore(rootDirectory: directory)
    let loader = makeLocalLoader(codec, scope: scope, store: store), item = sampleLocalComic(), record = sampleLocalRecord()
    let keys = loader.pagePreviewCacheKeys(item: item, record: record, entryNames: ["0.png", "0.png"], options: .default)
    let expected = "comic-local-1::file:///example/comic.cbz::unknown::12::12::0.png::preview:220:90000"
    #expect(Array(keys) == [expected])
    var versions = loader.observePagePreviewVersion(previewCacheKeys: keys).makeAsyncIterator()
    #expect(try await versions.next() == 0)
    #expect(try await loader.loadPagePreview(item: item, record: record, entryName: "0.png", options: .default).image != nil)
    #expect(try await versions.next() == 1)
    scope.cancel()
    #expect(FileManager.default.fileExists(atPath: directory.appendingPathComponent(expected.sha256Hex() + ".bin").path))
    let stored = try #require(try await store.readBytes(key: expected)); #expect(hasJpegSignature(stored))
    let second = RecordingComicArchiveCodec()
    let fromDisk = makeLocalLoader(second, store: store)
    #expect(try await fromDisk.loadPagePreview(item: item, record: record, entryName: "0.png", options: .default).image != nil)
    #expect(second.requestedEntryNames.isEmpty)
  }
  @Test("added: preview prefetch has stable same-priority job and warms every entry") func warming() async throws {
    let codec = RecordingComicArchiveCodec(), scope = TaskScope(), item = sampleLocalComic(), record = sampleLocalRecord()
    defer { scope.cancel() }
    let loader = makeLocalLoader(codec, scope: scope), entries = ["0.png", "1.png", "2.png"]
    #expect(localSortedByPriority([0, 1, 2, 3, 4], 2) == [2, 1, 3, 0, 4])
    codec.beginBlockingReads()
    loader.prefetchPagePreviews(item: item, record: record, entryNames: entries, options: .default, priorityPageIndex: 1)
    try await codec.awaitReads(1)
    let ids = loader.previewPrefetchJobIDs
    loader.prefetchPagePreviews(item: item, record: record, entryNames: entries, options: .default, priorityPageIndex: 1)
    #expect(loader.previewPrefetchJobIDs == ids)
    codec.releaseBlockedReads()
    let keys = loader.pagePreviewCacheKeys(item: item, record: record, entryNames: entries, options: .default)
    for try await version in loader.observePagePreviewVersion(previewCacheKeys: keys) { if version == 3 { break } }
    while loader.previewPrefetchJobCount > 0 { await Task.yield() }
    #expect(codec.requestedEntryNames.sorted() == entries)
    for entry in entries {
      #expect(try await loader.loadPagePreview(item: item, record: record, entryName: entry, options: .default).image != nil)
    }
    #expect(codec.requestedEntryNames.count == 3)
  }
  @Test("added: replacing preview window cancels warming job but retains its shared read") func replaceWarmingWindow() async throws {
    let codec = RecordingComicArchiveCodec(), scope = TaskScope(), item = sampleLocalComic(), record = sampleLocalRecord()
    defer { scope.cancel() }
    let loader = makeLocalLoader(codec, scope: scope)
    codec.beginBlockingReads()
    loader.prefetchPagePreviews(item: item, record: record, entryNames: ["0.png"], options: .default, priorityPageIndex: 0)
    try await codec.awaitReads(1)
    let first = loader.previewPrefetchJobIDs
    loader.prefetchPagePreviews(item: item, record: record, entryNames: ["1.png"], options: .default, priorityPageIndex: 0)
    #expect(loader.previewPrefetchJobIDs != first); #expect(loader.previewPrefetchJobCount == 1)
    try await codec.awaitReads(2)
    codec.releaseBlockedReads()
    let keys = loader.pagePreviewCacheKeys(item: item, record: record, entryNames: ["0.png", "1.png"], options: .default)
    for try await version in loader.observePagePreviewVersion(previewCacheKeys: keys) { if version == 2 { break } }
    #expect(codec.count("0.png") == 1); #expect(codec.count("1.png") == 1)
  }
  @Test("added: unsupported and undecodable archive pages use exact failure messages") func failures() async throws {
    let item = sampleLocalComic(), record = sampleLocalRecord(), codec = RecordingComicArchiveCodec()
    let empty = LocalComicPageLoader(comicArchiveCodecs: [], scope: TaskScope())
    #expect(try await empty.loadPageImage(item: item, record: record, entryName: "0.png", priority: .Visible) == .failure("Unsupported archive format."))
    #expect(try await empty.loadPageMetadata(item: item, record: record, entryName: "0.png") == nil)
    #expect(try await empty.loadPagePreview(item: item, record: record, entryName: "0.png", options: .default) == .unavailable)
    let loader = makeLocalLoader(codec)
    codec.operation.withLock { $0 = { throw CocoaError(.fileReadUnknown) } }
    #expect(try await loader.loadPageImage(item: item, record: record, entryName: "0.png", priority: .Visible) == .failure("Unable to decode this page."))
    codec.operation.withLock { $0 = { Data([1, 2]) } }
    #expect(try await loader.loadPageImage(item: item, record: record, entryName: "0.png", priority: .Visible) == .failure("Unable to decode this page."))
    #expect(try await loader.loadPagePreview(item: item, record: record, entryName: "0.png", options: .default) == .unavailable)
  }
}
