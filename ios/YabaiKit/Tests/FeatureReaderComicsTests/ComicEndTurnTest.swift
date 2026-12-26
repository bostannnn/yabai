import CoreCommon
import CoreGraphics
import FeatureReaderCore
import FeatureReaderPreferences
import Testing

@testable import FeatureReaderComics

@Suite @MainActor struct ComicEndTurnTest {
  @Test func reachingTheLastPageFinishesNothingUntilTheNextTurn() async throws {
    let scope = TaskScope(); defer { scope.cancel() }
    let progress = ScreensProgress(initial: 0)
    var completions = 0
    let screen = ComicsReaderScreenState(item: screenItem(count: 3), pageSource: try ScreensPageSource(count: 3),
      progressStore: progress, preferencesStore: ScreensPreferences(spread: .Single), scope: scope,
      sleep: { _ in }, onBack: {}, onCompletion: { completions += 1 })
    progress.enable()
    try screen.installPages()
    let stores = Task { try await screen.observeStores() }
    defer { stores.cancel() }
    try await comicEventually { screen.canPersist }
    try await screen.saveDebounced()
    try screen.selectPage(2)
    try await screen.saveDebounced()
    try await screen.saveDebounced()
    #expect(screen.finished && progress.savedFinished == true)
    #expect(completions == 0)
    screen.navigatePastEnd()
    #expect(completions == 1)
  }

  @Test func theSwipeThatReachesTheLastPageDoesNotFinishTheComic() async throws {
    let h = try ComicGestureHarness(page: 0); defer { h.stop() }
    var completed = 0
    h.touch.onNavigatePastEnd = { completed += 1 }
    h.swipe()
    #expect(completed == 0)
    try await comicEventually { h.pager.isSettling }
    h.swipe(time: 100) // While the page is still turning.
    #expect(completed == 0)
    try await comicFrames(h.clock) { h.pager.settledPage == 1 && !h.pager.isSettling }
    #expect(completed == 0)
    h.swipe(time: 2000)
    #expect(completed == 1)
  }

  @Test func aPullUpFinishesTheComicOnlyFromTheEndOfTheStrip() throws {
    let reader = ComicsReaderState(initialPage: 2, pageCount: 3, initialReaderMode: .verticalScroll)
    let state = ComicsContinuousSurfaceState(reader: reader, pageCount: 3, clock: ComicManualClock())
    var completions = 0
    func strip(_ offset: CGFloat) -> ComicScrollGeometry { .init(offset: offset, contentHeight: 1000, viewportHeight: 400) }
    func pull(from start: CGFloat, to stop: CGFloat, dx: Float = 0, dy: Float = -80, pinch: Bool = false) throws {
      try state.updateGeometry(strip(start))
      let down = ReaderPointerSample(id: 1, position: .init(x: 100, y: 200), pressed: true, timeMillis: 0)
      #expect(!state.pull([down]))
      if pinch {
        var second = down
        second.id = 2
        #expect(!state.pull([down, second]))
      }
      try state.phase(scrolling: true, userDragging: true, geometry: strip(start + 1))
      try state.updateGeometry(strip(stop))
      #expect(state.isUserDragging)
      if state.pull([.init(id: 1, position: .init(x: 100 + dx, y: 200 + dy), pressed: false, timeMillis: 100)]) {
        completions += 1
      }
      try state.phase(scrolling: true, userDragging: false, geometry: strip(stop))
      try state.phase(scrolling: false, userDragging: false, geometry: strip(600))
    }
    try pull(from: 500, to: 660) // Brings the end up and stretches past it.
    #expect(completions == 0)
    try pull(from: 655, to: 630, dy: 50)
    try pull(from: 640, to: 645, dy: -10)
    try pull(from: 600, to: 630, dx: 70)
    try pull(from: 600, to: 630, pinch: true)
    #expect(completions == 0)
    try pull(from: 600, to: 624)
    #expect(completions == 0)
    try pull(from: 600, to: 500)
    #expect(completions == 0)
    try pull(from: 600, to: 630)
    #expect(completions == 1)
    try pull(from: 600, to: 630) // Finished was closed: the next pull opens it again.
    #expect(completions == 2)
  }

  /// Measured on an iPhone 17: the strip rests at its end 62 short of content minus viewport, the bar above it.
  @Test func theBarAboveTheStripDoesNotHideItsEnd() throws {
    let reader = ComicsReaderState(initialPage: 2, pageCount: 4, initialReaderMode: .verticalScroll)
    let state = ComicsContinuousSurfaceState(reader: reader, pageCount: 4, clock: ComicManualClock())
    func strip(_ offset: CGFloat) -> ComicScrollGeometry {
      .init(offset: offset, contentHeight: 2512, viewportHeight: 778, topInset: 62)
    }
    try state.updateGeometry(strip(1660))
    #expect(state.canScrollForward)
    try state.updateGeometry(strip(1672))
    #expect(!state.canScrollForward && state.geometry.stretch == 0)
    try state.updateGeometry(.init(offset: -62, contentHeight: 500, viewportHeight: 778, topInset: 62))
    #expect(!state.canScrollForward && state.geometry.stretch == 0)
  }
}
