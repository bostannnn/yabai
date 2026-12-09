import CoreCommon
@testable import FeatureReaderCore
import Testing
@testable import FeatureReaderComics

@MainActor struct ComicsReaderPageCountRetentionTest {
  @Test func curlWaitsForAdjacentImageAndAcceptsSwipesFromTheMargin() async throws {
    let gate = ReaderWorkSignal(), clock = ComicManualClock(), scope = TaskScope()
    defer { scope.cancel() }
    let source = try ScreensPageSource(gate: gate)
    let pager = ComicPagerState(pageCount: 3, width: 300, clock: clock)
    let r = ComicsReaderState(initialPage: 0, pageCount: 3, initialSpreadMode: .Single, initialPageTurnStyle: .Curl)
    let curl = ComicPageCurlController(item: screenItem(), source: source, canvasColor: TestCanvasColor,
      pager: pager, scope: scope, clock: clock, sleep: { try await clock.sleep($0) })
    defer { curl.dispose() }
    curl.configure(spreads: buildComicPageSpreads(pages: source.flow.value, readingDirection: .ltr,
      useDoublePageSpreads: false, pageMetadataById: [:]), size: .init(width: 300, height: 400), reader: r, shaderSupported: true)
    curl.gestures.receive([comicPointer(298)])
    curl.gestures.receive([comicPointer(2, time: 100)])
    curl.gestures.receive([comicPointer(2, pressed: false, time: 101)])
    try await comicEventually { curl.turner.isBusy }
    #expect(pager.currentPage == 0)
    gate.complete()
    try await comicFrames(clock) { pager.settledPage == 1 && !curl.turner.isBusy }
    #expect(pager.currentPage == 1)
    curl.gestures.receive([comicPointer(270, time: 1000)])
    curl.gestures.receive([comicPointer(30, time: 1080)])
    curl.gestures.receive([comicPointer(30, pressed: false, time: 1081)])
    try await comicFrames(clock) { pager.settledPage == 2 && !curl.turner.isBusy }
    #expect(pager.currentPage == 2)
  }
  @Test func reader_preserves_current_page_when_observed_page_count_changes() async throws {
    let scope = TaskScope(); defer { scope.cancel() }
    let source = try ScreensPageSource(count: 6)
    let screen = ComicsReaderScreenState(item: screenItem(count: 6), pageSource: source,
      progressStore: ScreensProgress(), preferencesStore: ScreensPreferences(), scope: scope, onBack: {})
    try screen.installPages()
    let observe = Task { try await screen.observed.observePages() }; defer { observe.cancel() }
    let h = try ComicGestureHarness(pageCount: 6); defer { h.stop() }
    h.pager.onSettled = { try? screen.reader?.onPageSettled(pageIndex: $0) }
    #expect(screen.reader?.progressLabel == "1 / 6")
    h.swipe(); try await comicFrames(h.clock) { h.pager.settledPage == 1 }
    #expect(screen.reader?.progressLabel == "2 / 6")
    h.swipe(time: 1000); try await comicFrames(h.clock) { h.pager.settledPage == 2 }
    #expect(screen.reader?.progressLabel == "3 / 6")
    source.flow.set(samplePages(count: 4)); try await comicEventually { screen.pages.count == 4 }
    try screen.installPages(); h.pager.syncPageCount(4)
    #expect(screen.reader?.progressLabel == "3 / 4")
    #expect(screen.reader?.progressLabel != "1 / 4")
  }
}
