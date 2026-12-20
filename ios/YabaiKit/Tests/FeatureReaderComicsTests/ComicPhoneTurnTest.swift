import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Testing
@testable import FeatureReaderComics

@MainActor struct ComicPhoneTurnTest {
  @Test(arguments: [PageTurnStyle.Slide, .Curl], [ComicSpreadMode.Auto, .Single])
  func lateSpreadRemapPreservesSavedPageAndCompletion(style: PageTurnStyle, mode: ComicSpreadMode) async throws {
    let scope = TaskScope(), clock = ComicManualClock()
    defer { scope.cancel() }
    let progress = ScreensProgress(initial: 149)
    progress.enable()
    let preferences = ScreensPreferences(spread: mode, turn: style)
    let source = try ScreensPageSource(count: 202)
    let screen = ComicsReaderScreenState(item: screenItem(count: 202), pageSource: source,
      progressStore: progress, preferencesStore: preferences, scope: scope, clock: clock,
      sleep: { try await clock.sleep($0) }, onBack: {})
    try screen.installPages()
    let reader = try #require(screen.reader)
    let stores = Task { try await screen.observeStores() }
    defer { stores.cancel() }
    try await comicEventually { screen.canPersist }
    let surface = ComicsPagedSurfaceState(screen: screen, shaderSupported: true)
    defer { surface.dispose() }
    let portrait = ReaderIntSize(width: 440, height: 956)
    let landscape = ReaderIntSize(width: 956, height: 440)
    var settlements: [Int] = []
    let settled = surface.pager.onSettled
    surface.pager.onSettled = { settlements.append($0); settled($0) }

    func configure(_ size: ReaderIntSize, expectedSpread: Int) async throws {
      let layout = ComicReaderSpreadLayout(screen: screen, reader: reader,
        window: CGSize(width: size.width, height: size.height))
      settlements.removeAll()
      try surface.configure(spreads: layout.spreads, size: size, canvas: TestCanvasColor)
      #expect((surface.curl != nil) == (style == .Curl))
      #expect(settlements == [expectedSpread])
      #expect(surface.pager.settledPage == expectedSpread)
      try #require(layout.spreads.indices.contains(expectedSpread))
      #expect(layout.spreads[expectedSpread].pageIndexes == (expectedSpread == 75 ? [149, 150] : [149]))
      #expect(reader.currentPage == 149)
      #expect(reader.resumeAnchorPage == 149)
      #expect(!screen.finished)
      let saves = progress.saveCalls
      let save = Task { try await screen.saveDebounced() }
      defer { save.cancel() }
      try await comicEventually { clock.pending == 1 }
      clock.advance(250)
      try await save.value
      #expect(progress.saveCalls == saves + 1)
      #expect(progress.saved == 149)
      #expect(progress.savedFinished == false)
      #expect(preferences.savedAnchors.last == 149)
      #expect(!screen.hasAutoRequestedCompletion)
    }
    try await configure(portrait, expectedSpread: 149)
    try await screen.plan.load(item: screen.item, pages: screen.pages, source: source,
      currentPage: reader.currentPage, useDoublePageSpreads: false, enabled: true)
    if mode == .Auto {
      try await configure(landscape, expectedSpread: 75)
      try await configure(portrait, expectedSpread: 149)
    } else {
      reader.onSpreadModeChanged(spreadMode: .Double)
      try await configure(portrait, expectedSpread: 75)
    }
  }

  // The animation clock can advance seconds while the background renderer is
  // preparing one spread. Keep its deadline on the same real clock as that work.
  private func tapSleep(_ clock: ComicManualClock) -> ComicReaderSleep {
    { milliseconds in
      if milliseconds == ComicPageCurlPreparationTimeoutMillis {
        try await comicReaderSleep(milliseconds)
      } else {
        try await clock.sleep(milliseconds)
      }
    }
  }

  @Test(arguments: [PageTurnStyle.Slide, .Curl])
  func rightTapSurvivesLateWidePageMetadata(style: PageTurnStyle) async throws {
    let scope = TaskScope(), clock = ComicManualClock()
    defer { scope.cancel() }
    let source = try ScreensPageSource(count: 202, delayedIndex: 78)
    let screen = ComicsReaderScreenState(item: screenItem(count: 202), pageSource: source,
      progressStore: ScreensProgress(initial: 77), preferencesStore: ScreensPreferences(spread: .Auto, turn: style),
      scope: scope, clock: clock, sleep: tapSleep(clock), onBack: {})
    try screen.installPages()
    let reader = try #require(screen.reader)
    let size = ReaderIntSize(width: 440, height: 956)
    let window = CGSize(width: size.width, height: size.height)
    let surface = ComicsPagedSurfaceState(screen: screen, shaderSupported: true)
    defer { surface.dispose() }
    let before = ComicReaderSpreadLayout(screen: screen, reader: reader, window: window)
    try surface.configure(spreads: before.spreads, size: size, canvas: TestCanvasColor)
    surface.imageLoaded(.init(width: 32, height: 48))
    #expect(reader.currentPage == 77)
    let touch = try #require(surface.touch)
    touch.receive([comicPointer(400)])
    touch.receive([comicPointer(400, pressed: false, time: 50)])
    try await comicEventually { clock.pending == 1 }
    clock.advance(100)
    try await screen.plan.load(item: screen.item, pages: screen.pages, source: source,
      currentPage: reader.currentPage, useDoublePageSpreads: before.double, enabled: true)
    #expect(screen.plan.state.metadataByPageId["page-78"]?.isWide() == true)
    let after = ComicReaderSpreadLayout(screen: screen, reader: reader, window: window)
    #expect(before.spreads != after.spreads)
    #expect(before.spreads.map { textKey($0.id) } == after.spreads.map { textKey($0.id) })
    try surface.configure(spreads: after.spreads, size: size, canvas: TestCanvasColor)
    clock.advance(200)
    if style == .Curl { try await comicEventually { surface.curl?.interaction != nil } }
    try await comicFrames(clock) { reader.currentPage != 77 && surface.curl?.turner.isBusy != true }
    #expect(surface.pager.settledPage == 78)
    #expect(reader.currentPage == 78)
  }

  enum TapChange: CaseIterable { case spread, container, image, direction, fit }

  @Test(arguments: TapChange.allCases)
  func changedGestureInputCancelsPendingTap(_ change: TapChange) async throws {
    let scope = TaskScope(), clock = ComicManualClock()
    defer { scope.cancel() }
    let screen = ComicsReaderScreenState(item: screenItem(), pageSource: try ScreensPageSource(),
      progressStore: ScreensProgress(), preferencesStore: ScreensPreferences(),
      scope: scope, clock: clock, sleep: { try await clock.sleep($0) }, onBack: {})
    try screen.installPages()
    let reader = try #require(screen.reader)
    let surface = ComicsPagedSurfaceState(screen: screen)
    defer { surface.dispose() }
    var size = ReaderIntSize(width: 440, height: 956)
    let spreads = ComicReaderSpreadLayout(screen: screen, reader: reader, window: .init(width: 440, height: 956)).spreads
    try surface.configure(spreads: spreads, size: size, canvas: TestCanvasColor)
    let touch = try #require(surface.touch)
    touch.receive([comicPointer(400)])
    touch.receive([comicPointer(400, pressed: false, time: 50)])
    try await comicEventually { clock.pending == 1 }
    clock.advance(100)
    switch change {
    case .spread: try screen.selectPage(1)
    case .container: size.height -= 1
    case .image: surface.imageLoaded(.init(width: 32, height: 48))
    case .direction: reader.onReadingDirectionChanged(direction: .rtl)
    case .fit: reader.onPageFitModeChanged(fitMode: .FitWidth)
    }
    try surface.configure(spreads: spreads, size: size, canvas: TestCanvasColor)
    try await comicEventually { clock.pending == 0 }
    #expect(reader.currentPage == (change == .spread ? 1 : 0))
  }

  @Test(arguments: [PageTurnStyle.Slide, .Curl], [false, true])
  func autoTapTurnsOneSpreadFromPage78(style: PageTurnStyle, landscape: Bool) async throws {
    let scope = TaskScope(), clock = ComicManualClock()
    defer { scope.cancel() }
    let source = try ScreensPageSource(count: 100)
    let screen = ComicsReaderScreenState(item: screenItem(count: 100), pageSource: source,
      progressStore: ScreensProgress(initial: 77), preferencesStore: ScreensPreferences(spread: .Auto, turn: style),
      scope: scope, clock: clock, sleep: tapSleep(clock), onBack: {})
    try screen.installPages()
    let reader = try #require(screen.reader)
    #expect(reader.readerMode == .paged)
    #expect(reader.spreadMode == .Auto)
    #expect(reader.currentPage == 77)
    let size = ReaderIntSize(width: landscape ? 874 : 402, height: landscape ? 402 : 874)
    let window = CGSize(width: size.width, height: size.height)
    let double = ComicReaderSpreadLayout(screen: screen, reader: reader, window: window).double
    try await screen.plan.load(item: screen.item, pages: screen.pages, source: source,
      currentPage: reader.currentPage, useDoublePageSpreads: double, enabled: true)
    let metadata = screen.plan.state.metadataByPageId
    #expect(metadata["page-77"] == ComicPageMetadata(width: 32, height: 48))
    let spreads = ComicReaderSpreadLayout(screen: screen, reader: reader, window: window).spreads
    let surface = ComicsPagedSurfaceState(screen: screen, shaderSupported: true)
    defer { surface.dispose() }
    try surface.configure(spreads: spreads, size: size, canvas: TestCanvasColor)
    #expect((surface.curl != nil) == (style == .Curl))
    let start = surface.pager.settledPage
    #expect(spreads[start].pageIndexes == (landscape ? [77, 78] : [77]))

    func tap(_ fraction: Float, at time: Int64) async throws {
      let touch = try #require(surface.touch)
      let x = Float(size.width) * fraction
      let previous = surface.pager.settledPage
      touch.receive([comicPointer(x, time: time)])
      touch.receive([comicPointer(x, pressed: false, time: time + 50)])
      try await comicFrames(clock) {
        surface.pager.settledPage != previous && surface.curl?.turner.isBusy != true
      }
      try surface.configure(spreads: spreads, size: size, canvas: TestCanvasColor)
    }
    try await tap(0.9, at: 0)
    #expect(surface.pager.settledPage == start + 1)
    #expect(reader.currentPage + 1 == (landscape ? 80 : 79))
    #expect(spreads[surface.pager.settledPage].pageIndexes == (landscape ? [79, 80] : [78]))
    try await tap(0.1, at: 1000)
    #expect(surface.pager.settledPage == start)
    #expect(reader.currentPage + 1 == 78)

    // The real surface relies on the window-level reservation, including for curl.
    let touch = try #require(surface.touch)
    let input = ReaderTouchSource(onSamples: touch.receive, onCancel: touch.cancel)
    let down = comicPointer(10, time: 2000)
    let edge = try #require(ReaderLeftEdge(start: down.position))
    _ = input.route([down], edge: edge, windowPoint: down.position)
    let release = comicPointer(300, pressed: false, time: 2080)
    let result = input.route([release], edge: edge, windowPoint: release.position)
    #expect(result == .yieldToBack)
    #expect(surface.curl?.gestures.request == nil)
    #expect(surface.pager.position == Float(start))
    #expect(reader.currentPage + 1 == 78)
  }

  @Test(arguments: [ComicReadingDirection.ltr, .rtl])
  func leftEdgeLeavesButTapAndInsideSwipeFollowDirection(direction: FeatureReaderPreferences.ComicReadingDirection) async throws {
    let h = try ComicGestureHarness(direction: direction, page: 1, pageCount: 3)
    defer { h.stop() }
    let edge = try #require(ReaderLeftEdge(start: comicPointer(10).position))
    #expect(edge.leavesBook(translation: .init(x: 260, y: 0)))
    h.swipe(from: 10, to: 270)
    #expect(h.pager.position == 1 && !h.pager.isDragging)
    #expect(h.navigation == 0)
    try await h.tap(10, time: 1000)
    #expect(h.navigation == (direction == .rtl ? 1 : -1))
    h.swipe(from: 30, to: 270, time: 2000)
    try await comicFrames(h.clock) { h.pager.settledPage != 1 }
    #expect(h.pager.settledPage == (direction == .rtl ? 2 : 0))
  }
}
