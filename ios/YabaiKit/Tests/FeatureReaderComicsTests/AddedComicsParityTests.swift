import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import ImageIO
import Testing

@testable import FeatureReaderComics

@MainActor struct AddedComicsParityTests {
  @Test("added: stored Float ratios keep Kotlin plain and exponent spelling")
  func storedFloatSpelling() {
    let cases: [(Float, String)] = [
      (0.0001, "1.0E-4"), (0.001, "0.001"), (0.125, "0.125"),
      (1, "1.0"), (-0.0, "-0.0"), (10_000_000, "1.0E7"), (.infinity, "Infinity"), (.nan, "NaN"),
    ]
    for (value, expected) in cases {
      #expect(
        buildComicReaderPreferencesPatch(resumeScrollOffsetRatio: value)[
          ComicsResumeScrollOffsetRatioKey] == expected)
    }
  }
  @Test("added: gesture callbacks preserve RTL taps overlay behavior and zoom semantics")
  func gestureCallbacks() throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let viewport = try viewportState()
    let size = ReaderIntSize(width: 600, height: 800)
    var events: [String] = []
    let gestures = ComicReaderGestureController(
      containerSize: size, imageSize: size, viewportState: viewport,
      readingDirection: .rtl, pageFitMode: .FitPage, animationScope: scope,
      onInteraction: { events.append("interaction") },
      onToggleOverlay: { events.append("overlay") },
      onNavigatePrevious: { events.append("previous") }, onNavigateNext: { events.append("next") })
    gestures.onTap(.init(x: 10, y: 400))
    gestures.onTap(size.center)
    gestures.onTap(.init(x: 590, y: 400))
    #expect(events == ["interaction", "next", "overlay", "interaction", "previous"])
    viewport.zoomTo(
      targetScale: 2, focalPoint: size.center, resetOffsetAtMinimum: false,
      containerSize: size, imageSize: size, fitMode: .FitPage)
    #expect(try gestures.zoomDescription() == "200% zoom")
    gestures.onTap(.init(x: 10, y: 400))
    #expect(events.last == "overlay")
    let zero = ComicReaderGestureController(
      containerSize: .init(width: 0, height: 800), imageSize: size, viewportState: viewport,
      readingDirection: .rtl, pageFitMode: .FitPage, animationScope: scope,
      onInteraction: { events.append("unexpected") },
      onToggleOverlay: { events.append("unexpected") },
      onNavigatePrevious: { events.append("unexpected") },
      onNavigateNext: { events.append("unexpected") })
    zero.onTap(.init(x: 0, y: 0))
    #expect(events.last == "overlay")
  }
  @Test("added: preview labels retain en dash and reject an empty spread")
  func previewLabels() throws {
    let pages = samplePages(count: 3)
    #expect(
      try sampleSpread([.init(spec: pages[1]), .init(spec: pages[2])]).previewLabel() == "2–3")
    #expect(try sampleSpread([.init(spec: pages[0])]).previewLabel() == "1")
    let empty = ComicPageSpread(
      id: "empty", pages: [], pageIndexes: [], resumePageIndex: 0, progressLabel: "")
    #expect(throws: ComicReaderError.self) { try empty.previewLabel() }
  }
  @Test("added: raw JPEG bounds ignore EXIF orientation 6") func rawOrientation() throws {
    let source = try solidBitmap(width: 80, height: 40, color: .init(red: 1, green: 0, blue: 0))
    let bytes = try encodeImage(
      source, type: "public.jpeg", properties: [kCGImagePropertyOrientation: 6])
    #expect(decodeComicPageMetadata(bytes: bytes) == ComicPageMetadata(width: 80, height: 40))
    let image = try #require(decodeComicPageImage(bytes: bytes)?.image)
    #expect(image.width == 80 && image.height == 40)
  }
  @Test("added: sampled dimensions stay within one pixel of ceil size over sample")
  func sampledBounds() throws {
    let bytes = try encodedBitmap(width: 1001, height: 703)
    let options = try ComicPageImageDecodeOptions(maxLongEdge: 300, maxPixelCount: 100_000)
    let sample = comicPageBitmapSampleSize(width: 1001, height: 703, options: options)
    let image = try #require(decodeComicPageImage(bytes: bytes, options: options)?.image)
    #expect(abs(image.width - Int(ceil(1001 / Double(sample)))) <= 1)
    #expect(abs(image.height - Int(ceil(703 / Double(sample)))) <= 1)
  }
  @Test("added: garbage bytes return nil for every image decoder") func garbage() throws {
    let data = Data("not an image".utf8)
    #expect(decodeComicPageMetadata(bytes: data) == nil)
    #expect(decodeComicPageImage(bytes: data) == nil)
    #expect(try decodeComicPagePreview(bytes: data) == nil)
    #expect(try decodeComicPagePreviewBytes(bytes: data) == nil)
  }
  @Test("added: preview JPEG bytes decode back to an image") func previewJPEG() throws {
    let bytes = try encodedBitmap(width: 600, height: 900)
    let jpeg = try #require(try decodeComicPagePreviewBytes(bytes: bytes))
    #expect(jpeg.prefix(2) == Data([0xff, 0xd8]))
    let image = try #require(decodeComicPageImage(bytes: jpeg)?.image)
    #expect(image.width > 0 && image.height <= 220)
    #expect(comicPageBitmapCacheEntryBytes(image: image) == image.width * image.height * 4)
    #expect(comicPagePreviewCacheEntryBytes(image: image) == image.width * image.height * 4)
  }
  @Test("added: all cache budgets use the fixed 512 MiB default") func budgets() {
    #expect(ComicPageLoaderCacheSizing.defaultMaxMemoryBytes == 512 * 1024 * 1024)
    #expect(ComicPageLoaderCacheSizing.bitmapCacheBytes() == 64 * 1024 * 1024)
    #expect(ComicPageLoaderCacheSizing.pageByteCacheBytes() == 16 * 1024 * 1024)
    #expect(ComicPageLoaderCacheSizing.previewCacheBytes() == 16 * 1024 * 1024)
    #expect(ComicPageLoaderCacheSizing.previewByteCacheBytes() == 8 * 1024 * 1024)
    #expect(ComicPageLoaderCacheSizing.previewByteCacheBytes(maxMemoryBytes: 1) == 2 * 1024 * 1024)
    #expect(
      ComicPageLoaderCacheSizing.previewByteCacheBytes(maxMemoryBytes: Int64.max) == 16 * 1024
        * 1024)
  }
  @Test("added: RTL raster background and page positions read back from pixels") func rtlPixels()
    throws
  {
    let pages = samplePages(count: 3)
    let spread = buildComicPageSpreads(
      pages: pages, readingDirection: .rtl, useDoublePageSpreads: true, pageMetadataById: [:])[1]
    let red = try solidBitmap(width: 100, height: 200, color: .init(red: 1, green: 0, blue: 0))
    let blue = try solidBitmap(width: 100, height: 200, color: .init(red: 0, green: 0, blue: 1))
    let image = try ComicSpreadRasterizer.rasterize(
      spread: spread,
      pageImagesById: [pages[1].id: ComicImage(red), pages[2].id: ComicImage(blue)],
      canvasSize: .init(width: 500, height: 300), pageFitMode: .FitPage,
      backgroundColor: TestCanvasColor)
    let background = try pixel(image, 0, 0)
    #expect(background == [10, 13, 17, 255])
    #expect(try pixel(image, 499, 299) == [10, 13, 17, 255])
    let left = try pixel(image, 175, 150)
    #expect(left == [0, 0, 255, 255])
    let right = try pixel(image, 325, 150)
    #expect(right == [255, 0, 0, 255])
  }
  @Test("added: raster preserves top and bottom image orientation") func topLeftPixels() throws {
    let c = try #require(comicBitmapContext(width: 20, height: 20))
    c.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
    c.fill(CGRect(x: 0, y: 10, width: 20, height: 10))
    c.setFillColor(CGColor(red: 0, green: 0, blue: 1, alpha: 1))
    c.fill(CGRect(x: 0, y: 0, width: 20, height: 10))
    let source = try #require(c.makeImage())
    let spread = sampleSpread([.init(spec: sampleRasterPage(0))])
    let result = try ComicSpreadRasterizer.rasterize(
      spread: spread, pageImagesById: ["page-0": ComicImage(source)],
      canvasSize: .init(width: 20, height: 20), pageFitMode: .FitPage,
      backgroundColor: TestCanvasColor)
    #expect(try pixel(result, 5, 2) == pixel(source, 5, 2))
    #expect(try pixel(result, 5, 18) == pixel(source, 5, 18))
  }
  @Test("added: stitched spread compares matching edges and respects segments") func stitched()
    throws
  {
    let pages = samplePages(count: 3)
    let image = try solidBitmap(width: 20, height: 30, color: .init(red: 1, green: 0, blue: 0))
    let spread = buildComicPageSpreads(
      pages: pages, readingDirection: .ltr, useDoublePageSpreads: true, pageMetadataById: [:])[1]
    #expect(
      spread.isLikelyStitchedSpread(loadedImagesByPageId: [
        pages[1].id: ComicImage(image), pages[2].id: ComicImage(image),
      ]))
    let blue = try solidBitmap(width: 20, height: 30, color: .init(red: 0, green: 0, blue: 1))
    #expect(
      !spread.isLikelyStitchedSpread(loadedImagesByPageId: [
        pages[1].id: ComicImage(image), pages[2].id: ComicImage(blue),
      ]))
    #expect(
      !spread.copy { $0.pages[0].segment = .LeftHalf }.isLikelyStitchedSpread(
        loadedImagesByPageId: [pages[1].id: ComicImage(image), pages[2].id: ComicImage(image)]))
  }
  @Test("added: preview store writes reads overwrites touches removes tmp and clears")
  func previewStore() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let store = PersistentComicPagePreviewStore(rootDirectory: root)
    #expect(try await store.readBytes(key: "missing") == nil)
    try await store.writeBytes(key: "page", bytes: Data([1, 2, 3]))
    let file = root.appendingPathComponent("page".sha256Hex() + ".bin")
    try FileManager.default.setAttributes(
      [.modificationDate: Date(timeIntervalSince1970: 1)], ofItemAtPath: file.path)
    #expect(try await store.readBytes(key: "page") == Data([1, 2, 3]))
    let touched =
      try FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date
    #expect((touched ?? .distantPast) > Date(timeIntervalSince1970: 2))
    try await store.writeBytes(key: "page", bytes: Data([4, 5]))
    #expect(try await store.readBytes(key: "page") == Data([4, 5]))
    try await store.writeBytes(key: "page", bytes: Data())
    #expect(try await store.readBytes(key: "page") == Data([4, 5]))
    #expect(
      try FileManager.default.contentsOfDirectory(atPath: root.path) == [file.lastPathComponent])
    try await store.clear()
    #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)
  }
  @Test("added: preview store trims the oldest first using the real 256 MiB limit")
  func trimOldest() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    for (name, date) in [("old", 1.0), ("new", 2.0)] {
      let file = root.appendingPathComponent(name + ".bin")
      #expect(FileManager.default.createFile(atPath: file.path, contents: Data()))
      let handle = try FileHandle(forWritingTo: file)
      try handle.truncate(atOffset: 150 * 1024 * 1024)
      try handle.close()
      try FileManager.default.setAttributes(
        [.modificationDate: Date(timeIntervalSince1970: date)], ofItemAtPath: file.path)
    }
    let temporary = root.appendingPathComponent("keep.tmp")
    try Data([1]).write(to: temporary)
    let store = PersistentComicPagePreviewStore(rootDirectory: root)
    try await store.writeBytes(key: "trigger", bytes: Data([1]))
    #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent("old.bin").path))
    #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("new.bin").path))
    #expect(FileManager.default.fileExists(atPath: temporary.path))
  }
  @Test("added: adapter flows expose initial values before hydration and changes") func flows()
    async throws
  {
    let scope = TaskScope()
    defer { scope.cancel() }
    let item = comicItem()
    let store = TestReaderSessionStore(isHydrated: false)
    let direction = TestComicReadingDirectionPreferencesStore(isHydrated: false)
    let mode = TestComicReaderModePreferencesStore(isHydrated: false)
    let adapter = ComicsReaderSessionAdapter(
      sessionStore: store, directionPreferencesStore: direction, readerModePreferencesStore: mode,
      scope: scope)
    #expect(!adapter.isHydratedFlow.value)
    #expect(adapter.savedPagesFlow.value.isEmpty)
    #expect(adapter.savedPreferencesFlow.value.isEmpty)
    let initial = try #require(await first(adapter.observePreferences(item: item)))
    #expect(
      initial.readerMode == .paged && initial.readingDirection == .ltr
        && initial.resumeAnchorPage == nil)
    var pages = adapter.savedPagesFlow.makeAsyncIterator()
    #expect(try await pages.next()?.isEmpty == true)
    store.progressByItemIdFlow.set([item.id: pageProgress(item: item, page: 7)])
    #expect(try await pages.next()?[item.id] == 7)
    var preferences = adapter.observePreferences(item: item).makeAsyncIterator()
    _ = try await preferences.next()
    store.updateSession(
      item: item, preferences: buildComicReaderPreferencesPatch(pageFitMode: .FitWidth))
    var next = try await preferences.next()
    while next??.pageFitMode != .FitWidth { next = try await preferences.next() }
    #expect(next??.pageFitMode == .FitWidth)
    store.isHydratedFlow.set(true)
    direction.setHydrated(true)
    mode.isHydratedFlow.set(true)
    try await eventually { adapter.isHydratedFlow.value }
  }
  @Test("added: state saved form Codable round trip preserves values and explicit selection")
  func stateSaved() throws {
    let state = comicsReaderState(
      initialPage: 3, initialResumeAnchorPage: 2, initialResumeSegment: .Full)
    state.onReadingDirectionChanged(direction: .rtl)
    state.onPageTurnStyleChanged(pageTurnStyle: .Curl)
    try state.onContinuousPositionSettled(pageIndex: 4, offsetRatio: 0.625)
    state.onCurrentPageZoomChanged(isZoomed: true)
    let saved = state.save()
    let decoded = try JSONDecoder().decode(
      ComicsReaderSavedState.self, from: JSONEncoder().encode(saved))
    let restored = try ComicsReaderState.restore(decoded, pageCount: 6)
    #expect(restored.save() == saved)
    #expect(!restored.restoreReadingDirectionIfUnchanged(direction: .ltr))
    #expect(try !restored.restorePageIfUnchanged(pageIndex: 0))
  }
  @Test("added: viewport saved form restores normalized pan across layout") func viewportSaved()
    throws
  {
    let state = try viewportState()
    let size = ReaderIntSize(width: 1000, height: 1000)
    state.zoomTo(
      targetScale: 2, focalPoint: size.center, resetOffsetAtMinimum: false, containerSize: size,
      imageSize: size, fitMode: .FitPage)
    state.onPan(
      panChange: .init(x: 250, y: -125), containerSize: size, imageSize: size, fitMode: .FitPage)
    let saved = state.save()
    let decoded = try JSONDecoder().decode(
      ComicPageViewportSavedState.self, from: JSONEncoder().encode(saved))
    let restored = try ComicPageViewportState.restore(decoded)
    restored.reconcileLayout(containerSize: size, imageSize: size, fitMode: .FitPage)
    #expect(restored.save() == saved)
    #expect(restored.offset == state.offset)
  }
  @Test("added: percent ties round half up and labels retain en dash and middle dot")
  func rounding() throws {
    for (index, count, expected) in [(0, 200, "1%"), (0, 8, "13%"), (2, 8, "38%"),
                                      (198, 200, "99%"), (0, 0, "0%"), (2, 1, "100%")] {
      #expect(readerPagePercentLabel(index, count) == expected)
    }
    #expect(try comicRoundToInt(Float(-1.5)) == -1)
    #expect(try comicRoundToInt(Float(1.5)) == 2)
    #expect(comicDockPositionLabel(pageIndexes: [1, 2], pageCount: 8) == "2–3 / 8")
    #expect(ComicDockPosition(spreadIndex: 0, indexes: [0], pageCount: 1).footer == "Page 1 of 1 · 100%")
  }
  @Test("added: spread planning degrades at three failures and ignores later metadata")
  func retries() throws {
    let pages = samplePages(count: 2)
    var result = ComicSpreadPlanningUpdate(
      metadataByPageId: [:], failureCountsByPageId: [:], degradedPageIds: [], shouldRetry: true)
    for i in 1...3 {
      result = try applySpreadPlanningResults(
        pages: pages, requiredIndexes: [0], loadResults: [(pages[0].id, nil), (pages[1].id, nil)],
        pageMetadataById: result.metadataByPageId,
        spreadPlanningFailuresById: result.failureCountsByPageId,
        degradedSpreadPlanningPageIds: result.degradedPageIds,
        maxMetadataRetries: SpreadPlanningMaxMetadataRetries)
      #expect(result.shouldRetry == (i < 3))
      #expect(result.failureCountsByPageId[pages[1].id] == nil)
    }
    result = try applySpreadPlanningResults(
      pages: pages, requiredIndexes: [0],
      loadResults: [(pages[0].id, .init(width: 100, height: 200))],
      pageMetadataById: result.metadataByPageId,
      spreadPlanningFailuresById: result.failureCountsByPageId,
      degradedSpreadPlanningPageIds: result.degradedPageIds, maxMetadataRetries: 3)
    #expect(result.metadataByPageId.isEmpty && result.degradedPageIds.contains(pages[0].id))
  }
}
