import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureReaderComics

@MainActor struct AddedComicsScreensTest {
  func release(_ pager: ComicPagerState, clock: ComicManualClock, velocity: Float) async throws {
    let task = Task { try await pager.release(velocity: velocity) }
    try await comicEventually { pager.isSettling }
    try await comicFrames(clock) { !pager.isSettling }
    try await task.value
  }
  @Test("Added: pager drag below halfway with low velocity settles back")
  func addedShortDrag() async throws {
    let clock = ComicManualClock()
    let p = ComicPagerState(pageCount: 6, initialPage: 2, width: 300, clock: clock)
    #expect(p.beginDrag()); p.drag(by: -149)
    #expect(p.visiblePages == [2, 3])
    try await release(p, clock: clock, velocity: 0)
    #expect(p.settledPage == 2 && p.visiblePages == [2])
  }
  @Test("Added: pager drag past halfway settles forward")
  func addedLongDrag() async throws {
    let clock = ComicManualClock()
    let pager = ComicPagerState(pageCount: 6, width: 300, clock: clock)
    #expect(pager.beginDrag()); pager.drag(by: -151)
    try await release(pager, clock: clock, velocity: 0)
    #expect(pager.settledPage == 1)
  }
  @Test("Added: fast short fling turns one page, never two")
  func addedFling() async throws {
    let clock = ComicManualClock()
    let pager = ComicPagerState(pageCount: 6, initialPage: 2, width: 300, clock: clock)
    #expect(pager.beginDrag()); pager.drag(by: -10)
    try await release(pager, clock: clock, velocity: -401)
    #expect(pager.settledPage == 3)
    #expect(pager.beginDrag()); pager.drag(by: -1200)
    #expect(pager.position == 4 && pager.visiblePages.count <= 2)
    try await release(pager, clock: clock, velocity: -10000)
    #expect(pager.settledPage == 4)
  }
  @Test("Added: RTL reverses physical pager direction")
  func addedRTL() async throws {
    let clock = ComicManualClock()
    let pager = ComicPagerState(pageCount: 3, width: 300, rightToLeft: true, clock: clock)
    #expect(pager.beginDrag()); pager.drag(by: 151)
    #expect(pager.translation(for: 1) < 0)
    try await release(pager, clock: clock, velocity: 0)
    #expect(pager.settledPage == 1)
  }
  @Test("Added: pager refuses user scroll while zoomed")
  func addedZoomLock() async throws {
    let h = try ComicGestureHarness(pageCount: 5); defer { h.stop() }
    try await h.doubleTap(150)
    h.pager.userScrollEnabled = false
    #expect(!h.pager.beginDrag())
    h.swipe(time: 1000)
    #expect(h.pager.position == 0)
  }
  @Test("Added: left edge drag yields, but a tap still navigates")
  func addedLeftEdge() async throws {
    let h = try ComicGestureHarness(page: 1); defer { h.stop() }
    #expect(!h.touch.receive([comicPointer(10)]))
    #expect(!h.touch.receive([comicPointer(200, time: 100)]))
    h.touch.receive([comicPointer(200, pressed: false, time: 101)])
    #expect(h.pager.position == 1)
    try await h.tap(10, time: 1000)
    #expect(h.navigation == -1)
  }
  @Test("Added: programmatic animation can travel backwards more than one page")
  func addedProgrammaticJump() async throws {
    let clock = ComicManualClock()
    let p = ComicPagerState(pageCount: 6, initialPage: 5, width: 300, clock: clock)
    let task = Task { try await p.animateScrollToPage(0) }
    try await comicEventually { p.isSettling }
    try await comicFrames(clock) { p.position < 3 }
    #expect(p.isSettling && p.visiblePages.count <= 2)
    try await comicFrames(clock) { !p.isSettling }
    try await task.value
    #expect(p.settledPage == 0)
  }
  @Test("Added: iPhone 16 portrait and landscape strip, title, width and Auto spreads")
  func addedPhoneLayout() {
    for (width, height, portrait) in [(Float(393), Float(852), true), (852, 393, false)] {
      #expect(ComicsReaderPhoneLayout.showsPageStrip(width: width, height: height) == portrait)
      #expect(ComicsReaderPhoneLayout.titleLineCount(width: width, height: height) == (portrait ? 2 : 1))
      #expect(continuousReaderPhoneContentWidth(maxWidth: width, maxHeight: height) == (portrait ? 393 : 420))
      #expect(shouldUseDoublePageSpreads(spreadMode: .Auto, maxWidthDp: width, maxHeightDp: height, pageCount: 6) == !portrait)
      #expect(!shouldUseDoublePageSpreads(spreadMode: .Single, maxWidthDp: width, maxHeightDp: height, pageCount: 6))
      #expect(shouldUseDoublePageSpreads(spreadMode: .Double, maxWidthDp: width, maxHeightDp: height, pageCount: 6))
    }
  }
  @Test("Added: curl cache survives layout configuration, clears while unavailable and on dispose")
  func addedCurlCacheLifecycle() async throws {
    let source = try ScreensPageSource(), scope = TaskScope(), clock = ComicManualClock()
    defer { scope.cancel() }
    let pager = ComicPagerState(pageCount: 3, width: 300, clock: clock)
    let reader = ComicsReaderState(initialPage: 0, pageCount: 3, initialPageTurnStyle: .Curl)
    let c = ComicPageCurlController(item: screenItem(), source: source, canvasColor: TestCanvasColor, pager: pager, scope: scope, clock: clock)
    let spreads = buildComicPageSpreads(pages: source.flow.value, readingDirection: .ltr, useDoublePageSpreads: false, pageMetadataById: [:])
    let cache = c.cache
    c.configure(spreads: spreads, size: .init(width: 120, height: 180), reader: reader, shaderSupported: true)
    try await c.prewarm(loaded: [0]); #expect(cache.cachedCompositeCount == 3)
    c.configure(spreads: spreads, size: .init(width: 180, height: 120), reader: reader, shaderSupported: true)
    #expect(cache === c.cache)
    reader.onCurrentPageZoomChanged(isZoomed: true)
    c.configure(spreads: spreads, size: .init(width: 180, height: 120), reader: reader, shaderSupported: true)
    #expect(cache.cachedCompositeCount == 0)
    reader.onCurrentPageZoomChanged(isZoomed: false)
    c.configure(spreads: spreads, size: .init(width: 180, height: 120), reader: reader, shaderSupported: true)
    try await c.prewarm(loaded: [0]); #expect(cache.cachedCompositeCount == 3)
    c.dispose(); #expect(cache.cachedCompositeCount == 0)
    let replacement = ComicPageCurlController(item: screenItem(), source: source, canvasColor: TestCanvasColor, pager: pager, scope: scope, clock: clock)
    #expect(replacement.cache !== cache); replacement.dispose()
  }
  @Test("Added: continuous position uses top page and only scrolling reports it; end overscroll requires a drag")
  func addedContinuousPosition() throws {
    let reader = ComicsReaderState(initialPage: 0, pageCount: 3, initialReaderMode: .verticalScroll)
    let state = ComicsContinuousSurfaceState(reader: reader, pageCount: 3, clock: ComicManualClock())
    var ends = 0
    try state.updateGeometry(.init(offset: 500, contentHeight: 1600, viewportHeight: 400), onNavigatePastEnd: { ends += 1 })
    try state.updateFrames([1: CGRect(x: 0, y: -100, width: 300, height: 500), 2: CGRect(x: 0, y: 400, width: 300, height: 500)])
    #expect(state.currentVisiblePosition?.pageIndex == 1 && reader.currentPage == 0)
    try state.phase(scrolling: true, userDragging: true)
    #expect(reader.currentPage == 1 && abs((reader.resumeScrollOffsetRatio ?? 0) - 0.2) < 0.001)
    try state.phase(scrolling: false, userDragging: false)
    try state.updateGeometry(.init(offset: 1230, contentHeight: 1600, viewportHeight: 400), onNavigatePastEnd: { ends += 1 })
    #expect(ends == 0)
    try state.phase(scrolling: true, userDragging: true)
    try state.updateGeometry(.init(offset: 1260, contentHeight: 1600, viewportHeight: 400), onNavigatePastEnd: { ends += 1 })
    #expect(ends == 1)
  }
  @Test("Added: continuous restore uses measured page origin and saved fractional pixel offset")
  func addedContinuousRestore() async throws {
    let clock = ComicManualClock()
    let reader = ComicsReaderState(initialPage: 1, pageCount: 3, initialReaderMode: .verticalScroll,
      initialResumeAnchorPage: 1, initialResumeScrollOffsetRatio: 0.25)
    let state = ComicsContinuousSurfaceState(reader: reader, pageCount: 3, clock: clock)
    try state.updateGeometry(.init(offset: 500, contentHeight: 1800, viewportHeight: 400), onNavigatePastEnd: {})
    try state.updateFrames([1: CGRect(x: 0, y: 12, width: 300, height: 600)])
    let task = Task { try await state.restore() }
    try await comicEventually { clock.pending > 0 }
    #expect(state.scrollPosition.viewID(type: Int.self) == 1)
    clock.advance(16)
    try await comicEventually { state.scrollPosition.point != nil }
    #expect(state.scrollPosition.point?.y == 662)
    try await comicFrames(clock) { !state.isRestoring }; try await task.value
    #expect(reader.currentPage == 1 && reader.resumeScrollOffsetRatio == 0.25)
  }
}

@MainActor struct AddedComicsRenderTest {
  @Test("Added: ImageRenderer spread places red and green pages on the LTR and RTL sides", arguments: [ComicReadingDirection.ltr, .rtl])
  func addedSpreadRendering(direction: FeatureReaderPreferences.ComicReadingDirection) throws {
    let pages = samplePages(count: 3)
    let spread = buildComicPageSpreads(pages: pages, readingDirection: direction, useDoublePageSpreads: true, pageMetadataById: [:])[1]
    let results: ModelStringMap<ComicPageLoadResult> = [pages[1].id: .success(try solidBitmap(width: 100, height: 200, color: .init(red: 1, green: 0, blue: 0))),
      pages[2].id: .success(try solidBitmap(width: 100, height: 200, color: .init(red: 0, green: 1, blue: 0)))]
    let renderer = ImageRenderer(content: ComicSpreadContent(spread: spread, pageFitMode: .FitPage, results: results).frame(width: 500, height: 300))
    let image = try #require(renderer.cgImage)
    let left = try pixel(image, 175, 150), right = try pixel(image, 325, 150)
    #expect(left[direction == .ltr ? 0 : 1] > 240)
    #expect(right[direction == .ltr ? 1 : 0] > 240)
    #expect(left[direction == .ltr ? 1 : 0] < 10)
    #expect(right[direction == .ltr ? 0 : 1] < 10)
  }
  @Test("Added: ImageRenderer all three fit modes match their page rectangles", arguments: ComicPageFitMode.allCases)
  func addedFitRendering(mode: ComicPageFitMode) throws {
    let page = sampleRasterPage(0), spread = sampleSpread([.init(spec: sampleRasterPage(0), metadata: .init(width: 100, height: 200))])
    let results: ModelStringMap<ComicPageLoadResult> = [page.id: .success(try solidBitmap(width: 100, height: 200, color: .init(red: 1, green: 0, blue: 0)))]
    let layout = try ComicSpreadRasterizer.layout(spread: spread, imageSizesByPageId: [page.id: .init(width: 100, height: 200)], canvasSize: .init(width: 300, height: 300), pageFitMode: mode)
    let expected = mode == .FitWidth ? ComicRasterRect(left: 0, top: -150, width: 300, height: 600) : .init(left: 75, top: 0, width: 150, height: 300)
    #expect(layout.pages.first?.destinationBounds == expected)
    let image = try #require(ImageRenderer(content: ComicSpreadContent(spread: spread, pageFitMode: mode, results: results).frame(width: 300, height: 300)).cgImage)
    #expect(try pixel(image, 150, 150)[0] > 240)
    #expect((try pixel(image, 10, 150)[0] > 240) == (mode == .FitWidth))
  }
}
