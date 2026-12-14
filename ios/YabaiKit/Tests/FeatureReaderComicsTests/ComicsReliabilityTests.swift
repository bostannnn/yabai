import CoreCommon
import CoreGraphics
import CoreModel
@testable import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing
@testable import FeatureReaderComics

@MainActor struct ComicsReliabilityTests {
  @Test(arguments: [ComicReadingDirection.ltr, .rtl], [PageTurnStyle.Slide, .Curl])
  func exactSecondPageSurvivesRotationAndLateWideMetadata(
    direction: FeatureReaderPreferences.ComicReadingDirection, style: PageTurnStyle
  ) async throws {
    let source = try ScreensPageSource(count: 8, delayedIndex: 2), scope = TaskScope()
    defer { scope.cancel() }
    let progress = ScreensProgress(initial: 2), preferences = ScreensPreferences(spread: .Auto, turn: style)
    progress.enable()
    let screen = ComicsReaderScreenState(item: screenItem(count: 8), pageSource: source,
      progressStore: progress, preferencesStore: preferences, scope: scope, onBack: {})
    try screen.installPages()
    let reader = try #require(screen.reader)
    reader.onReadingDirectionChanged(direction: direction)
    let stores = Task { try await screen.observeStores() }
    defer { stores.cancel() }
    try await comicEventually { screen.canPersist }
    let surface = ComicsPagedSurfaceState(screen: screen, shaderSupported: true)
    defer { surface.dispose() }

    func display(landscape: Bool) throws -> ComicPageSpread {
      let size = ReaderIntSize(width: landscape ? 852 : 393, height: landscape ? 393 : 852)
      let layout = ComicReaderSpreadLayout(screen: screen, reader: reader,
        window: CGSize(width: size.width, height: size.height))
      try surface.configure(spreads: layout.spreads, size: size, canvas: TestCanvasColor)
      try #require(layout.spreads.indices.contains(surface.pager.settledPage))
      #expect(reader.currentPage == 2)
      #expect(surface.pager.rightToLeft == (direction == .rtl))
      screen.persistPosition()
      #expect(progress.saved == 2)
      #expect(progress.savedFinished == false)
      return layout.spreads[surface.pager.settledPage]
    }

    #expect(try display(landscape: false).pageIndexes == [2])
    let pair = try display(landscape: true)
    #expect(pair.pageIndexes == (direction == .rtl ? [2, 1] : [1, 2]))
    #expect(preferences.savedAnchors.last == 1)
    #expect(try display(landscape: false).pageIndexes == [2])
    #expect(preferences.savedAnchors.last == 2)
    _ = try display(landscape: true)
    try await screen.plan.load(item: screen.item, pages: screen.pages, source: source,
      currentPage: 2, useDoublePageSpreads: true, enabled: true)
    #expect(try display(landscape: true).pageIndexes == [2])
    #expect(preferences.savedAnchors.last == 2)
    let split = buildComicPageSpreads(pages: screen.pages, readingDirection: direction,
      useDoublePageSpreads: true, pageMetadataById: screen.plan.state.metadataByPageId)
    let single = try #require(split.first { $0.id == pair.id })
    #expect(single.pageIndexes == [1])
    #expect(single.contentKey != pair.contentKey)
  }

  @Test func rotatingDuringSlideKeepsTheOriginEvenIfItsIndexIsUnchanged() async throws {
    let source = try ScreensPageSource(count: 8), scope = TaskScope(), clock = ComicManualClock()
    defer { scope.cancel() }
    let screen = ComicsReaderScreenState(item: screenItem(count: 8), pageSource: source,
      progressStore: ScreensProgress(initial: 1), preferencesStore: ScreensPreferences(spread: .Auto),
      scope: scope, clock: clock, onBack: {})
    try screen.installPages()
    let surface = ComicsPagedSurfaceState(screen: screen)
    defer { surface.dispose() }
    let reader = try #require(screen.reader)
    func configure(_ size: ReaderIntSize) throws {
      let layout = ComicReaderSpreadLayout(screen: screen, reader: reader,
        window: CGSize(width: size.width, height: size.height))
      try surface.configure(spreads: layout.spreads, size: size, canvas: TestCanvasColor)
    }
    let portrait = ReaderIntSize(width: 393, height: 852)
    try configure(portrait)
    let turn = Task { try await surface.pager.animateScrollToPage(2) }
    defer { turn.cancel() }
    try await comicEventually { clock.pending > 0 }
    try configure(portrait)
    #expect(surface.pager.isSettling)
    try configure(.init(width: 852, height: 393))
    #expect(!surface.pager.isSettling)
    clock.advance(16)
    try await comicFrames(clock) { !surface.pager.isSettling }
    try await turn.value
    #expect(surface.pager.settledPage == 1)
    #expect(reader.currentPage == 1)
  }

  @Test func rotatingDuringTapCurlCannotCommitAnObsoleteTarget() async throws {
    let source = try ScreensPageSource(count: 10), scope = TaskScope(), clock = ComicManualClock()
    defer { scope.cancel() }
    let screen = ComicsReaderScreenState(item: screenItem(count: 10), pageSource: source,
      progressStore: ScreensProgress(initial: 3), preferencesStore: ScreensPreferences(spread: .Auto, turn: .Curl),
      scope: scope, clock: clock, sleep: { try await clock.sleep($0) }, onBack: {})
    try screen.installPages()
    let surface = ComicsPagedSurfaceState(screen: screen, shaderSupported: true)
    defer { surface.dispose() }
    func configure(_ double: Bool) throws {
      let spreads = buildComicPageSpreads(pages: screen.pages, readingDirection: .ltr,
        useDoublePageSpreads: double, pageMetadataById: [:])
      try surface.configure(spreads: spreads, size: .init(width: double ? 360 : 180, height: double ? 180 : 360),
        canvas: TestCanvasColor)
    }
    try configure(false)
    let curl = try #require(surface.curl)
    let tap = Task { try await curl.turner.turn(target: .Next) }
    defer { tap.cancel() }
    try await comicEventually { curl.interaction != nil && clock.pending > 0 }
    #expect(curl.interaction?.targetSpreadIndex == 4)
    try configure(true)
    try await comicFrames(clock) { !curl.turner.isBusy }
    _ = try await tap.value
    #expect(curl.interaction == nil)
    #expect(surface.pager.settledPage == 2)
    #expect(screen.reader?.currentPage == 3)
  }

  @Test func slowNeighbourReportsOnlyWhileActiveAndKeepsTheReadableHalf() async throws {
    let source = PartialSpreadSource(), item = screenItem(), state = ComicSpreadSurfaceState()
    let spreads = buildComicPageSpreads(pages: source.getPages(item: item), readingDirection: .rtl,
      useDoublePageSpreads: true, pageMetadataById: [:])
    let pair = try #require(spreads.last)
    let loading = Task { try await state.load(item: item, spread: pair, source: source) }
    defer { loading.cancel() }
    try await source.entered.wait()
    #expect(state.visibleSize(spread: pair, active: true) == nil)
    source.release.complete()
    try await loading.value
    #expect(state.visibleSize(spread: pair, active: false) == nil)
    #expect(state.visibleSize(spread: pair, active: true) != nil)
    #expect(state.results["page-1"]?.image?.width == 32)
    #expect(state.results["page-2"] == .failure("Unable to load this page."))
    let scroll = ContinuousComicPageState()
    let failed = try #require(pair.pages.first?.spec)
    try await scroll.loadImage(item: item, page: failed, source: source, enabled: true)
    #expect(scroll.result == .failure("Unable to load this page."))
  }

  @Test func memoryAccountingIncludesRowPadding() throws {
    let context = try #require(CGContext(data: nil, width: 7, height: 10, bitsPerComponent: 8, bytesPerRow: 64,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    let image = try #require(context.makeImage())
    let memory = ComicPageMemoryCaches()
    memory.pageBitmapCache.put("p", .success(image))
    memory.pagePreviewCache.put("p", .success(image))
    #expect(image.bytesPerRow > image.width * 4)
    #expect(memory.pageBitmapCache.size == image.bytesPerRow * image.height)
    #expect(memory.pagePreviewCache.size == image.bytesPerRow * image.height)
    memory.evictAll()
    #expect(memory.pageBitmapCache.size == 0 && memory.pagePreviewCache.size == 0)
  }
}

private struct PartialSpreadSource: ComicPageSource {
  let entered = ReaderWorkSignal(), release = ReaderWorkSignal()
  func getPages(item: ReadableItem) -> [ComicPageSpec] { samplePages(count: 3) }
  func loadPageImage(item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority) async throws -> ComicPageLoadResult {
    if page.pageIndex == 2 { throw CocoaError(.fileReadCorruptFile) }
    entered.complete()
    try await release.wait()
    return .success(try solidBitmap(width: 32, height: 48, color: TestCanvasColor))
  }
}

struct ComicArchiveBufferTests {
  @Test func mappingSurvivesCleanupAndKeepsChunkOrder() throws {
    func extract() throws -> (URL, Data) {
      let buffer = ComicArchiveEntryBuffer(threshold: 4)
      try buffer.append(Data([1, 2, 3, 4]))
      #expect(buffer.fileURL == nil)
      try buffer.append(Data(repeating: 5, count: 65536))
      try buffer.append(Data([6, 7]))
      let url = try #require(buffer.fileURL)
      #expect(FileManager.default.fileExists(atPath: url.path))
      return (url, try buffer.finish())
    }
    let (url, bytes) = try extract()
    #expect(!FileManager.default.fileExists(atPath: url.path))
    #expect(bytes == Data([1, 2, 3, 4]) + Data(repeating: 5, count: 65536) + Data([6, 7]))
  }

  @Test func failedExtractionLeavesNoTemporaryFile() throws {
    func abandon() throws -> URL {
      let buffer = ComicArchiveEntryBuffer(threshold: 0)
      try buffer.append(Data([1, 2, 3]))
      return try #require(buffer.fileURL)
    }
    let url = try abandon()
    #expect(!FileManager.default.fileExists(atPath: url.path))
  }

  @Test func deflatedPageWithIncorrectDeclaredSizeFailsIndependently() async throws {
    let directory = try archiveTestDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("sizes.cbz"), codec = ZipComicArchiveCodec()
    try await createTestZip(url, entries: [("bad.png", LOCAL_TEST_PNG_BYTES), ("good.png", LOCAL_TEST_PNG_BYTES)])
    var bytes = try Data(contentsOf: url)
    let central = try #require(bytes.range(of: Data([0x50, 0x4b, 0x01, 0x02])))
    bytes[central.lowerBound + 24] ^= 1
    try bytes.write(to: url)
    #expect(try await codec.readEntryBytes(archiveURL: url, entryName: "bad.png") == nil)
    #expect(try await codec.readEntryBytes(archiveURL: url, entryName: "good.png") == LOCAL_TEST_PNG_BYTES)
  }
}
