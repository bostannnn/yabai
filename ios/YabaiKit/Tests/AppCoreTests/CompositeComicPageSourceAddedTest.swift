import AppCore
import CoreDatabase
import CoreModel
import DataLocal
import FeatureReaderComics
import Foundation
import Testing

private final class RemotePages: SourceComicPages {
  let clears = CurrentValueFlow(0)
  let trims = CurrentValueFlow<[ReaderMemoryTrimRequest]>([])
  let stopped = CurrentValueFlow(0)
  let page = ComicPageSpec(id: "remote", pageIndex: 0, contentDescription: "Streamed page 1")

  func getPages(item: ReadableItem) -> [ComicPageSpec] { [page] }
  func observePages(item: ReadableItem) -> ModelFlow<[ComicPageSpec]> {
    ModelFlow { [page, stopped] in
      AsyncThrowingStream { stream in
        stream.onTermination = { _ in stopped.update { $0 += 1 } }
        stream.yield([page])
      }
    }
  }
  func loadPageImage(item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority)
    async throws -> ComicPageLoadResult
  { .failure("Remote") }
  func clear() { clears.update { $0 += 1 } }
  func trimMemoryCaches(request: ReaderMemoryTrimRequest) { trims.update { $0.append(request) } }
}

struct CompositeComicPageSourceAddedTest {
  private let local = ReadableItem(
    id: "comic-5", sourceType: .LOCAL, libraryId: "local-imports",
    isLocalImport: true, title: "Eclipse", format: .CBZ, pageCount: 1)
  private let server = RemotePages()
  private let other = RemotePages()

  private func composite(_ f: ComicFixture, includeOther: Bool = false) -> CompositeComicPageSource {
    let record = LocalDocumentRecord(
      id: local.id, uri: f.file.absoluteString, displayName: "Eclipse.cbz",
      title: local.title, format: .CBZ, pageCount: 1, pageEntryNames: ["local.png"])
    let provider = LocalComicPageSource { textEquals($0, record.id) ? record : nil }
    var sources: [SourceType: any SourceComicPages] = [.KAVITA: server]
    if includeOther { sources[.GRIMMORY] = other }
    return .init(
      localComicPageSource: provider.makePageSource(
        cacheDirectory: f.root,
        comicArchiveCodecs: defaultComicArchiveCodecs(cacheDirectory: f.root), scope: f.scope),
      downloadedRemoteComicPageSource: f.source, remotePageSources: sources,
      cacheInvalidationDispatcher: f.dispatcher)
  }

  @Test func coldLocalComicWaitsForArchiveIndexBeforeFirstObservation() async throws {
    let f = try ComicFixture("restored", 2)
    defer { f.clean() }
    let page = try comicTestPNG()
    try await f.zip([("1.png", page), ("2.png", page)])
    let dao = ImportedComicArchiveDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    func repository() -> LocalDocumentRepository {
      LocalDocumentRepository(
        importsDirectory: f.root.appendingPathComponent("Documents"), cacheDirectory: f.root,
        filesDirectory: f.root, importedComicArchiveDao: dao, scope: f.scope)
    }
    let original = repository()
    let item = try #require(try await original.import(url: f.file))
    let reopened = repository()
    let source = CompositeComicPageSource(
      localComicPageSource: reopened.comicPages, downloadedRemoteComicPageSource: f.source,
      remotePageSources: [:], cacheInvalidationDispatcher: f.dispatcher, localDocuments: reopened)
    #expect(source.getPages(item: item).isEmpty)
    #expect(source.pagesUnavailableDiagnostic(item: item).kind == .Loading)
    var iterator = source.observePages(item: item).makeAsyncIterator()
    let first = try await iterator.next()
    #expect(first?.map(\.id) == ["1.png", "2.png"])
    #expect(reopened.isHydratedFlow.value)
  }

  @Test func addedLocalImportDownloadedKavitaAndMissingFileFallback() async throws {
    let f = try ComicFixture("chapter-7", 1)
    defer { f.clean() }
    let source = composite(f)
    #expect(source.getPages(item: local).map(\.id) == ["local.png"])
    try await f.zip([("001.png", try comicTestPNG())])
    #expect(source.getPages(item: f.item).map(\.id) == ["0"])
    let page = try #require(source.getPages(item: f.item).first)
    #expect(try await source.loadPageImage(item: f.item, page: page).image?.width == 32)
    #expect(source.getPages(item: f.item).map(\.id) == ["001.png"])
    try FileManager.default.removeItem(at: f.file)
    #expect(source.getPages(item: f.item) == [server.page])
    let diagnostic = source.pagesUnavailableDiagnostic(item: f.item)
    #expect(diagnostic.detail.contains("selectedPageSource=RemotePages"))
    #expect(diagnostic.detail.contains("downloadedLocalState=Downloaded comic file was not found"))
  }

  @Test func addedRemoteOnlyGrimmoryWithoutAndWithContribution() async throws {
    let f = try ComicFixture("chapter-2", 1)
    defer { f.clean() }
    let item = readerRemoteItem(.GRIMMORY, .CBZ)
    let source = composite(f)
    #expect(source.getPages(item: item).isEmpty)
    #expect(source.pagesUnavailableDiagnostic(item: item).kind == .NotConnected)
    #expect(try await source.loadPageImage(item: item, page: server.page) == .failure("Unsupported source."))
    #expect(try await source.loadPagePreview(item: item, page: server.page) == .unavailable)
    let keyed = composite(f, includeOther: true)
    #expect(keyed.getPages(item: item) == [other.page])
    #expect(!keyed.pagesUnavailableDiagnostic(item: item).detail.contains("downloadedLocalState"))
  }

  @Test @MainActor func addedInvalidationCancelsLiveStreamAndRestartsOnDownloadAndRemoval() async throws {
    let f = try ComicFixture("chapter-8", 1)
    defer { f.clean() }
    let source = composite(f)
    let events = CurrentValueFlow<[[String]]>([])
    let job = f.scope.launch {
      for try await pages in source.observePages(item: f.item) {
        events.update { $0.append(pages.map(\.id)) }
        if events.value.count == 4 { return }
      }
    }
    try await libraryWait { events.value.count == 1 }
    try await f.zip([("002.png", try comicTestPNG())])
    f.dispatcher.invalidate(itemId: f.item.id)
    try await libraryWait { events.value.count == 3 }
    #expect(server.stopped.value == 1)
    try FileManager.default.removeItem(at: f.file)
    f.dispatcher.invalidate(itemId: f.item.id)
    try await libraryWait { events.value.count == 4 }
    try await job.value
    #expect(events.value == [["remote"], ["0"], ["002.png"], ["remote"]])
    try await libraryWait { server.stopped.value == 2 }
  }

  @Test @MainActor func slowRestartJoinsDownloadedLookupBeforeRemoteValue() async throws {
    let calls = CurrentValueFlow(0)
    let events = CurrentValueFlow<[String]>([])
    let release = DispatchSemaphore(value: 0)
    let f = try ComicFixture("slow", 1) {
      calls.update { $0 += 1 }
      // Selection and the numeric fallback each check the file before the archive lookup.
      if calls.value == 3 {
        _ = release.wait(timeout: .now() + 5)
        events.update { $0.append("lookup ended") }
      }
    }
    defer {
      release.signal()
      f.clean()
    }
    try await f.zip([("001.png", try comicTestPNG())])
    let source = composite(f)
    let job = f.scope.launch {
      for try await pages in source.observePages(item: f.item) {
        events.update { $0 += pages.map(\.id) }
        if pages == [self.server.page] { return }
      }
    }
    try await libraryWait { events.value == ["0"] && calls.value == 3 }
    try FileManager.default.removeItem(at: f.file)
    f.dispatcher.invalidate(itemId: f.item.id)
    // Give an unjoined replacement a chance to publish while the old lookup is blocked.
    try await Task.sleep(for: .milliseconds(100))
    release.signal()
    try await libraryWait { events.value.contains("remote") && events.value.contains("lookup ended") }
    try await job.value
    #expect(events.value == ["0", "lookup ended", "remote"])
  }

  @Test func addedClearAndTrimRouteByIdentityAndPreserveOnlyTheActiveBitmap() async throws {
    let f = try ComicFixture("chapter-9", 1)
    defer { f.clean() }
    let source = composite(f, includeOther: true)
    let controller: any ComicPageSourceCacheController = source
    controller.clearSourcePageCache(sourceType: .KAVITA)
    #expect(server.clears.value == 1 && other.clears.value == 0)
    let remoteTrim = ReaderMemoryTrimRequest.dropPreviewsAndDistantPages(
      try .init(item: f.item, pageIds: ["remote"]))
    try await controller.trimReaderMemoryCaches(request: remoteTrim)
    #expect(server.trims.value == [remoteTrim])
    #expect(other.trims.value == [.dropPreviewsAndDistantPages(nil)])
    let png = try comicTestPNG()
    try await f.zip([("local.png", png)])
    let page = try #require(source.getPages(item: local).first)
    let localImage = try #require(await source.loadPageImage(item: local, page: page).image)
    let downloaded = try #require(await source.loadPageImage(item: f.item, page: page).image)
    try await controller.trimReaderMemoryCaches(
      request: .dropPreviewsAndDistantPages(
        try .init(item: f.item, pageIds: [page.id])))
    #expect(server.trims.value.last == .dropPreviewsAndDistantPages(nil))
    let nextLocal = try #require(await source.loadPageImage(item: local, page: page).image)
    #expect(nextLocal !== localImage)
    #expect(try await source.loadPageImage(item: f.item, page: page).image === downloaded)
    try await controller.clearReaderMemoryCaches()
    #expect(server.trims.value.last == .ClearAll && other.trims.value.last == .ClearAll)
    #expect(try await source.loadPageImage(item: f.item, page: page).image !== downloaded)
    #expect(try await source.loadPageImage(item: local, page: page).image !== nextLocal)
    #expect(FileManager.default.fileExists(atPath: f.file.path))
  }

  @Test func defaultWitnessHasNoEmptySameSignatureExtension() throws {
    let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("Sources/AppCore/RemoteSourceLibraryLists.swift")
    let source = try String(contentsOf: file, encoding: .utf8)
    let emptyDefault = #"func\s+clearReaderMemoryCaches\(\)\s+async\s+throws\s*\{\s*\}"#
    #expect(source.range(of: emptyDefault, options: .regularExpression) == nil)
  }

  @Test func defaultWitnessClearsOnceThroughProtocolOnClearAll() async throws {
    final class Cache: ComicPageSourceCacheController {
      let count = CurrentValueFlow(0)
      func clearSourcePageCache(sourceType: SourceType) {}
      func clearReaderMemoryCaches() async throws { count.update { $0 += 1 } }
    }
    let plain = FixturePageCache()
    let defaultController: any ComicPageSourceCacheController = plain
    try await defaultController.trimReaderMemoryCaches(request: .ClearAll)
    #expect(plain.clearedSourceTypes.isEmpty)

    let cache = Cache()
    let controller: any ComicPageSourceCacheController = cache
    try await controller.trimReaderMemoryCaches(request: .dropPreviewsAndDistantPages(nil))
    #expect(cache.count.value == 0)
    try await controller.trimReaderMemoryCaches(request: .ClearAll)
    #expect(cache.count.value == 1)
  }

  @Test @MainActor func addedDiagnosticsRestartAndRecomputeAfterArchiveInspection() async throws {
    let f = try ComicFixture("chapter-10", nil)
    defer { f.clean() }
    let source = composite(f)
    let values = CurrentValueFlow<[ComicPagesUnavailableDiagnostic]>([])
    let job = f.scope.launch {
      for try await diagnostic in source.observePagesUnavailableDiagnostic(item: f.item) {
        values.update { $0.append(diagnostic) }
        if values.value.count == 3 { return }
      }
    }
    try await libraryWait { values.value.count == 1 }
    #expect(
      values.value.first?.detail.contains("downloadedLocalState=Downloaded comic file was not found") == true)
    try await f.zip([("ComicInfo.xml", Data("metadata".utf8))])
    f.dispatcher.invalidate(itemId: f.item.id)
    try await libraryWait { values.value.count == 3 }
    try await job.value
    let last = try #require(values.value.last)
    #expect(last.title == "Downloaded comic archive has no readable pages")
    #expect(last.kind == .NoPages)
    #expect(last.detail.contains("firstEntries=ComicInfo.xml"))
    #expect(!last.detail.contains("selectedPageSource"))
  }
}
