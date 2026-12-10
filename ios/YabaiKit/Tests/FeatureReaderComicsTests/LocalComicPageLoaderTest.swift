import CoreCommon
import CoreModel
import FeatureReaderCore
import Foundation
import Testing
@testable import FeatureReaderComics

struct LocalComicPageLoaderTest {
  @Test("visible load interrupts in flight metadata archive read") func visibleInterruptsMetadata() async throws {
    let codec = RecordingComicArchiveCodec(), item = sampleLocalComic(), record = sampleLocalRecord()
    let loader = makeLocalLoader(codec)
    codec.beginBlockingReads()
    let metadata = Task { try await loader.loadPageMetadata(item: item, record: record, entryName: "3.png") }
    try await codec.awaitReads(1)
    let image = Task { try await loader.loadPageImage(item: item, record: record, entryName: "3.png", priority: .Visible) }
    try await codec.awaitReads(2); codec.releaseBlockedReads()
    _ = try await metadata.value; _ = try await image.value
    #expect(codec.count("3.png") == 2)
  }
  @Test("visible load interrupts in flight prefetched archive read") func visibleInterruptsPrefetch() async throws {
    let codec = RecordingComicArchiveCodec(), scope = TaskScope(), item = sampleLocalComic(), record = sampleLocalRecord()
    defer { scope.cancel() }
    let loader = makeLocalLoader(codec, scope: scope)
    codec.beginBlockingReads()
    loader.prefetchAround(item: item, record: record, settledPageIndex: 2, pageCount: 12,
      window: try ComicPagePrefetchWindow(forwardCount: 1, backwardCount: 0))
    try await codec.awaitReads(1)
    let image = Task { try await loader.loadPageImage(item: item, record: record, entryName: "3.png", priority: .Visible) }
    try await codec.awaitReads(2); codec.releaseBlockedReads()
    _ = try await image.value
    #expect(codec.count("3.png") == 2)
  }
  @Test("visible load interrupts in flight preview archive read") func visibleInterruptsPreview() async throws {
    let codec = RecordingComicArchiveCodec(), item = sampleLocalComic(), record = sampleLocalRecord()
    let loader = makeLocalLoader(codec)
    codec.beginBlockingReads()
    let preview = Task { try await loader.loadPagePreview(item: item, record: record, entryName: "3.png", options: .default) }
    try await codec.awaitReads(1)
    let image = Task { try await loader.loadPageImage(item: item, record: record, entryName: "3.png", priority: .Visible) }
    try await codec.awaitReads(2); codec.releaseBlockedReads()
    #expect(try await preview.value == .unavailable)
    _ = try await image.value
    #expect(codec.count("3.png") == 2)
  }
  @Test("cancelled visible caller cancels archive read and releases coordinator") func visibleCancellation() async throws {
    let codec = RecordingComicArchiveCodec(), coordinator = ReaderWorkCoordinator(openingGraceMillis: 0)
    let loader = makeLocalLoader(codec, coordinator: coordinator)
    codec.beginBlockingReads()
    let visible = Task { try await loader.loadPageImage(item: sampleLocalComic(), record: sampleLocalRecord(), entryName: "3.png", priority: .Visible) }
    try await codec.awaitReads(1)
    #expect(coordinator.hasVisiblePageLoads)
    visible.cancel()
    await #expect(throws: CancellationError.self) { try await visible.value }
    #expect(!coordinator.hasVisiblePageLoads)
    codec.releaseBlockedReads()
    #expect(!coordinator.hasVisiblePageLoads)
  }
  @Test("trim keeps retained decoded page and reloads distant pages and previews") func trimRetention() async throws {
    let codec = RecordingComicArchiveCodec(), item = sampleLocalComic(pageCount: 5), record = sampleLocalRecord(pageCount: 5)
    let loader = makeLocalLoader(codec)
    _ = try await loader.loadPageImage(item: item, record: record, entryName: "0.png", priority: .Visible)
    _ = try await loader.loadPageImage(item: item, record: record, entryName: "3.png", priority: .Visible)
    _ = try await loader.loadPagePreview(item: item, record: record, entryName: "2.png", options: .default)
    loader.trimMemoryCaches(request: .dropPreviewsAndDistantPages(try ReaderPageCacheRetention(item: item, pageIds: ["0.png", "1.png"])))
    _ = try await loader.loadPageImage(item: item, record: record, entryName: "0.png", priority: .Visible)
    _ = try await loader.loadPageImage(item: item, record: record, entryName: "3.png", priority: .Visible)
    #expect(try await loader.loadPagePreview(item: item, record: record, entryName: "2.png", options: .default).image != nil)
    #expect(codec.count("0.png") == 1); #expect(codec.count("3.png") == 2); #expect(codec.count("2.png") == 2)
  }
  @Test("trim does not retain another item whose key contains active item id") func trimItemPrefix() async throws {
    let codec = RecordingComicArchiveCodec(), record = sampleLocalRecord(pageCount: 5)
    var active = sampleLocalComic(pageCount: 5), other = sampleLocalComic(pageCount: 5)
    active.id = "comic"; other.id = "other-comic"
    let loader = makeLocalLoader(codec)
    _ = try await loader.loadPageImage(item: active, record: record, entryName: "0.png", priority: .Visible)
    _ = try await loader.loadPageImage(item: other, record: record, entryName: "0.png", priority: .Visible)
    loader.trimMemoryCaches(request: .dropPreviewsAndDistantPages(try ReaderPageCacheRetention(item: active, pageIds: ["0.png"])))
    _ = try await loader.loadPageImage(item: active, record: record, entryName: "0.png", priority: .Visible)
    _ = try await loader.loadPageImage(item: other, record: record, entryName: "0.png", priority: .Visible)
    #expect(codec.count("0.png") == 3)
  }
  @Test("trim prevents in flight visible load from repopulating caches") func trimGeneration() async throws {
    let codec = RecordingComicArchiveCodec(), item = sampleLocalComic(pageCount: 5), record = sampleLocalRecord(pageCount: 5)
    let loader = makeLocalLoader(codec)
    codec.beginBlockingReads()
    let visible = Task { try await loader.loadPageImage(item: item, record: record, entryName: "0.png", priority: .Visible) }
    try await codec.awaitReads(1)
    loader.trimMemoryCaches(request: .dropPreviewsAndDistantPages(try ReaderPageCacheRetention(item: item, pageIds: ["0.png"])))
    codec.releaseBlockedReads(); _ = try await visible.value
    _ = try await loader.loadPageImage(item: item, record: record, entryName: "0.png", priority: .Visible)
    #expect(codec.count("0.png") == 2)
  }
  @Test("preview load ignores invalid persistent preview bytes and regenerates from archive") func invalidPersistentPreview() async throws {
    let directory = try archiveTestDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = PersistentComicPagePreviewStore(rootDirectory: directory)
    let codec = RecordingComicArchiveCodec(), item = sampleLocalComic(), record = sampleLocalRecord()
    let first = makeLocalLoader(codec, store: store)
    #expect(try await first.loadPagePreview(item: item, record: record, entryName: "3.png", options: .default).image != nil)
    let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
    #expect(!files.isEmpty)
    for file in files { try Data([1, 2, 3]).write(to: file) }
    #expect(try files.allSatisfy { try Data(contentsOf: $0) == Data([1, 2, 3]) })
    let secondCodec = RecordingComicArchiveCodec()
    let loader = makeLocalLoader(secondCodec, store: store)
    #expect(try await loader.loadPagePreview(item: item, record: record, entryName: "3.png", options: .default).image != nil)
    #expect(secondCodec.count("3.png") == 1)
  }
}
