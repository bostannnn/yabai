import CoreCommon
import CoreModel
import FeatureReaderCore
import Foundation
import Synchronization
import Testing
@testable import FeatureReaderComics

private final class ArchiveTestProvider: ArchiveComicRecordProvider, Sendable {
  let record = Mutex<LocalDocumentRecord?>(sampleLocalRecord())
  let known = Mutex(false), missingEntry = Mutex(false), reads = Mutex(0)
  func getPages(item: ReadableItem) -> [ComicPageSpec] { [] }
  func recordFor(item: ReadableItem) async throws -> LocalDocumentRecord? { reads.withLock { $0 += 1 }; return record.withLock { $0 } }
  func knownRecordFor(item: ReadableItem) -> LocalDocumentRecord? { known.withLock { $0 } ? record.withLock { $0 } : nil }
  func entryNameFor(record: LocalDocumentRecord, page: ComicPageSpec) -> String? { missingEntry.withLock { $0 } ? nil : page.id }
}
struct AddedArchiveComicPageSourceTests {
  @Test("added: local source pages, defaults and archive failures") func pagesAndFailures() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let record = sampleLocalRecord(), item = sampleLocalComic(), codec = RecordingComicArchiveCodec()
    let provider = LocalComicPageSource { id in id == item.id ? record : nil }
    let source = provider.makePageSource(cacheDirectory: directory, comicArchiveCodecs: [codec], scope: TaskScope())
    let pages = source.getPages(item: item)
    #expect(pages.map(\.id) == record.pageEntryNames); #expect(pages.map(\.pageIndex) == Array(0..<12))
    #expect(pages.map(\.contentDescription) == (1...12).map { "\(item.libraryDisplayLabel()) page \($0)" })
    var absent = item; absent.id = "absent"
    #expect(source.getPages(item: absent).isEmpty)
    let page = try #require(pages.first)
    #expect(try await source.loadPageImage(item: absent, page: page, priority: .Visible) == .failure("Unable to find imported archive."))
    #expect(try await source.loadPagePreview(item: absent, page: page, options: .default) == .unavailable)
    var version = source.observePagePreviewVersion(item: absent, pages: pages, options: .default).makeAsyncIterator()
    let zero = try await version.next(), end = try await version.next()
    #expect(zero == 0); #expect(end == nil)
    var observed = source.observePages(item: item).makeAsyncIterator()
    #expect(try await observed.next() == pages)
    let downloadedProvider = ArchiveTestProvider()
    let downloaded = ArchiveComicPageSource(cacheDirectory: directory, comicArchiveCodecs: [codec], scope: TaskScope(), archiveLabel: "downloaded", provider: downloadedProvider)
    downloadedProvider.record.withLock { $0 = nil }
    #expect(try await downloaded.loadPageImage(item: item, page: page, priority: .Visible) == .failure("Unable to find downloaded archive."))
    downloadedProvider.record.withLock { $0 = record }; downloadedProvider.missingEntry.withLock { $0 = true }
    #expect(try await downloaded.loadPageImage(item: item, page: page, priority: .Visible) == .failure("Unable to find downloaded page."))
    let importedMissing = ArchiveComicPageSource(cacheDirectory: directory, comicArchiveCodecs: [codec], scope: TaskScope(), archiveLabel: "imported", provider: downloadedProvider)
    #expect(try await importedMissing.loadPageImage(item: item, page: page, priority: .Visible) == .failure("Unable to find imported page."))
  }
  @Test("added: archive preview metadata is page metadata and cached metadata uses only known records") func metadata() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let provider = ArchiveTestProvider(), codec = RecordingComicArchiveCodec(), item = sampleLocalComic()
    let source = ArchiveComicPageSource(cacheDirectory: directory, comicArchiveCodecs: [codec], scope: TaskScope(), archiveLabel: "downloaded", provider: provider)
    let page = ComicPageSpec(id: "0.png", pageIndex: 0, contentDescription: "page")
    #expect(try await source.loadCachedPagePreviewMetadata(item: item, page: page, options: .default) == nil)
    #expect(provider.reads.withLock { $0 } == 0)
    let metadata = try await source.loadPageMetadata(item: item, page: page)
    #expect(metadata == ComicPageMetadata(width: 1, height: 1))
    #expect(try await source.loadPagePreviewMetadata(item: item, page: page, options: .default) == metadata)
    #expect(try await source.loadCachedPagePreviewMetadata(item: item, page: page, options: .default) == nil)
    provider.known.withLock { $0 = true }
    #expect(try await source.loadCachedPagePreviewMetadata(item: item, page: page, options: .default) == metadata)
    #expect(provider.reads.withLock { $0 } == 2); #expect(codec.count("0.png") == 1)
  }
  @Test("added: clearItem, clearMemoryCaches and both trims reach loader and RAR cache") func clearAndTrim() async throws {
    let directory = try archiveTestDirectory(); defer { try? FileManager.default.removeItem(at: directory) }
    let record = sampleLocalRecord(), item = sampleLocalComic(), codec = RecordingComicArchiveCodec()
    let source = LocalComicPageSource { _ in record }.makePageSource(cacheDirectory: directory, comicArchiveCodecs: [codec], scope: TaskScope())
    let page = try #require(source.getPages(item: item).first), root = directory.appendingPathComponent("comic-archives-solid")
    _ = try await source.loadPageImage(item: item, page: page, priority: .Visible)
    source.clearItem(itemId: item.id)
    _ = try await source.loadPageImage(item: item, page: page, priority: .Visible)
    #expect(codec.count("0.png") == 2)
    for action in 0..<3 {
      try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
      try Data([1]).write(to: root.appendingPathComponent("marker"))
      if action == 0 { try await source.clearMemoryCaches() }
      else { try await source.trimMemoryCaches(request: action == 1 ? .ClearAll : .dropPreviewsAndDistantPages(nil)) }
      #expect(!FileManager.default.fileExists(atPath: root.path))
      _ = try await source.loadPageImage(item: item, page: page, priority: .Visible)
      #expect(codec.count("0.png") == action + 3)
    }
  }
}
