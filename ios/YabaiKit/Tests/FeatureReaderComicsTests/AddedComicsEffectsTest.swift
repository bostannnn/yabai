import CoreCommon
import CoreModel
@testable import FeatureReaderCore
import Testing
@testable import FeatureReaderComics

@MainActor struct AddedComicsEffectsTest {
  @Test("Added: opening cap, preview delay and save debounce use the injected sleep")
  func addedEffectDeadlines() async throws {
    let scope = TaskScope(), clock = ComicManualClock(), progress = ScreensProgress()
    defer { scope.cancel() }
    let screen = ComicsReaderScreenState(item: screenItem(), pageSource: try ScreensPageSource(),
      progressStore: progress, preferencesStore: ScreensPreferences(), scope: scope, clock: clock,
      sleep: { try await clock.sleep($0) }, onBack: {})
    try screen.installPages()
    let opening = Task { try await screen.openingTimeout() }; defer { opening.cancel() }
    try await comicEventually { clock.pending == 1 }
    clock.advance(5999); await Task.yield(); #expect(!screen.firstPageShown)
    clock.advance(1); try await opening.value; #expect(screen.firstPageShown)
    let stores = Task { try await screen.observeStores() }; defer { stores.cancel() }
    try await comicEventually { screen.canPersist }
    screen.visiblePagesLoaded([0])
    let previews = Task { try await screen.armPreviews() }; defer { previews.cancel() }
    try await comicEventually { clock.pending == 1 }
    clock.advance(2499); await Task.yield(); #expect(!screen.previewLoadingArmed)
    clock.advance(1); try await previews.value; #expect(screen.previewLoadingArmed)
    let save = Task { try await screen.saveDebounced() }; defer { save.cancel() }
    try await comicEventually { clock.pending == 1 }
    clock.advance(249); await Task.yield(); #expect(progress.saveCalls == 0)
    clock.advance(1); try await save.value; #expect(progress.saveCalls == 1)
  }
  @Test("Added: unavailable preview retries exactly once after 300 milliseconds")
  func addedPreviewRetry() async throws {
    let clock = ComicManualClock(), source = try ScreensPageSource()
    let state = ComicPreviewState(sleep: { try await clock.sleep($0) })
    let spread = sampleSpread([.init(spec: source.flow.value[0])])
    let task = Task { try await state.load(item: screenItem(), spread: spread, source: source, enabled: true, retryUnavailable: true) }
    defer { task.cancel() }
    try await comicEventually { clock.pending == 1 }
    #expect(source.previewCalls == 1)
    clock.advance(299); await Task.yield(); #expect(source.previewCalls == 1)
    clock.advance(1); try await task.value; #expect(source.previewCalls == 2)
  }
  @Test("Added: curl preparation times out after five seconds and leaves the pager in place")
  func addedCurlTimeout() async throws {
    let scope = TaskScope(), clock = ComicManualClock(), gate = ReaderWorkSignal()
    defer { scope.cancel() }
    let source = try ScreensPageSource(gate: gate)
    let pager = ComicPagerState(pageCount: 3, width: 300, clock: clock)
    let r = ComicsReaderState(initialPage: 0, pageCount: 3, initialPageTurnStyle: .Curl)
    let curl = ComicPageCurlController(item: screenItem(), source: source, canvasColor: TestCanvasColor,
      pager: pager, scope: scope, clock: clock, sleep: { try await clock.sleep($0) })
    defer { curl.dispose() }
    curl.configure(spreads: buildComicPageSpreads(pages: source.flow.value, readingDirection: .ltr,
      useDoublePageSpreads: false, pageMetadataById: [:]), size: .init(width: 120, height: 180), reader: r, shaderSupported: true)
    var done = false
    let task = Task { let result = try await curl.start(.Next, down: nil); done = true; return result }
    defer { task.cancel() }
    try await comicEventually { clock.pending == 1 }
    clock.advance(4999); await Task.yield(); #expect(!done)
    clock.advance(1)
    try await comicEventually { done }
    #expect(try await task.value == nil)
    #expect(pager.settledPage == 0 && curl.interaction == nil)
  }
  @Test("Added: bound paged surface accepts a drag after a loaded page and retains the reader position")
  func addedBoundPager() async throws {
    let scope = TaskScope(), clock = ComicManualClock(), source = try ScreensPageSource()
    defer { scope.cancel() }
    let screen = ComicsReaderScreenState(item: screenItem(), pageSource: source, progressStore: ScreensProgress(),
      preferencesStore: ScreensPreferences(), scope: scope, clock: clock, sleep: { try await clock.sleep($0) }, onBack: {})
    try screen.installPages()
    let surface = ComicsPagedSurfaceState(screen: screen); defer { surface.dispose() }
    let spreads = buildComicPageSpreads(pages: source.flow.value, readingDirection: .ltr, useDoublePageSpreads: false, pageMetadataById: [:])
    try surface.configure(spreads: spreads, size: .init(width: 300, height: 400), canvas: TestCanvasColor)
    surface.imageLoaded(.init(width: 32, height: 48))
    let touch = try #require(surface.touch)
    touch.receive([comicPointer(270)])
    touch.receive([comicPointer(30, time: 80)])
    touch.receive([comicPointer(30, pressed: false, time: 81)])
    try await comicFrames(clock) { surface.pager.settledPage == 1 }
    #expect(screen.reader?.currentPage == 1)
    try surface.configure(spreads: spreads, size: .init(width: 400, height: 300), canvas: TestCanvasColor)
    #expect(screen.reader?.currentPage == 1 && surface.pager.settledPage == 1)
  }
  @Test("Added: terminal swipe completes only beyond the last page")
  func addedTerminalSwipe() throws {
    let h = try ComicGestureHarness(page: 1); defer { h.stop() }
    var completed = 0
    h.touch.onNavigatePastEnd = { completed += 1 }
    h.swipe(from: 270, to: 240)
    #expect(completed == 0)
    h.swipe(time: 1000)
    #expect(completed == 1)
  }
}
