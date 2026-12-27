import CoreCommon
import CoreGraphics
@testable import FeatureReaderCore
import FeatureReaderPreferences
import Testing
@testable import FeatureReaderComics

@MainActor struct ComicsSliderTests {
  @Test(arguments: [ComicReadingDirection.ltr, .rtl])
  func reselectingTheFinalThumbnailOrEitherPageKeepsProgressAndPairAnchor(
    direction: FeatureReaderPreferences.ComicReadingDirection
  ) throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let screen = ComicsReaderScreenState(item: screenItem(count: 5), pageSource: try ScreensPageSource(count: 5),
      progressStore: ScreensProgress(initial: 4), preferencesStore: ScreensPreferences(spread: .Double),
      scope: scope, onBack: {})
    try screen.installPages()
    let reader = try #require(screen.reader)
    reader.onReadingDirectionChanged(direction: direction)
    let layout = ComicReaderSpreadLayout(screen: screen, reader: reader, window: .init(width: 852, height: 393))
    for page in [try #require(layout.spreads.last).resumePageIndex, 4, 3] {
      try screen.selectPage(page, spreads: layout.spreads)
      #expect(reader.currentPage == 4 && reader.resumeAnchorPage == 3 && screen.finished)
    }
    try screen.selectPage(2, spreads: layout.spreads)
    #expect(reader.currentPage == 2 && reader.resumeAnchorPage == 1 && !screen.finished)
  }

  @Test func twoPageVoiceOverAndLongSpreadLabels() throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let screen = ComicsReaderScreenState(item: screenItem(count: 2), pageSource: try ScreensPageSource(count: 2),
      progressStore: ScreensProgress(), preferencesStore: ScreensPreferences(spread: .Single), scope: scope, onBack: {})
    try screen.installPages()
    let reader = try #require(screen.reader)
    let dock = ComicDock(screen: screen, layout: .init(screen: screen, reader: reader, window: .init(width: 393, height: 852)))
    dock.adjust(.increment)
    #expect(reader.currentPage == 1)
    dock.adjust(.decrement)
    #expect(reader.currentPage == 0)
    for (last, label) in [(198, "99%"), (199, "100%")] {
      let position = ComicDockPosition(spreadIndex: 99, indexes: [last - 1, last], pageCount: 200)
      #expect(position.percentLabel == label)
      #expect(position.footer.hasSuffix(label))
    }
  }

  @Test func continuousBoundariesPreserveOffsetAndSavedCompletion() async throws {
    let scope = TaskScope(), progress = ScreensProgress()
    defer { scope.cancel() }
    progress.enable()
    let screen = ComicsReaderScreenState(item: screenItem(count: 40), pageSource: try ScreensPageSource(count: 40),
      progressStore: progress, preferencesStore: ScreensPreferences(mode: .verticalScroll), scope: scope, onBack: {})
    try screen.installPages()
    let reader = try #require(screen.reader)
    let stores = Task { try await screen.observeStores() }
    defer { stores.cancel() }
    try await comicEventually { screen.canPersist }
    let layout = ComicReaderSpreadLayout(screen: screen, reader: reader, window: .init(width: 393, height: 852))
    for (index, offset) in [(0, Float(0.4)), (39, Float(1))] {
      try reader.onContinuousPositionSettled(pageIndex: index, offsetRatio: offset)
      let slider = ComicDock(screen: screen, layout: layout)
      slider.adjust(index == 0 ? .decrement : .increment)
      #expect(reader.resumeScrollOffsetRatio == offset)
      screen.leave(.Close)
      #expect(progress.saved == index)
      #expect(progress.savedFinished == (index == 39))
      slider.adjust(index == 0 ? .increment : .decrement)
      #expect(reader.currentPage == (index == 0 ? 1 : 38))
      #expect(reader.resumeScrollOffsetRatio == 0)
    }
  }

  @Test(arguments: [ComicReadingDirection.ltr, .rtl], [ComicSpreadMode.Single, .Double])
  func turnsAndSavesLikeThePager(direction: FeatureReaderPreferences.ComicReadingDirection, mode: ComicSpreadMode) async throws {
    let scope = TaskScope(), progress = ScreensProgress(initial: 11), preferences = ScreensPreferences(spread: mode)
    defer { scope.cancel() }
    progress.enable()
    // The last spread in Double is a pair, with different progress and resume pages.
    let count = 17
    let screen = ComicsReaderScreenState(item: screenItem(count: count), pageSource: try ScreensPageSource(count: count),
      progressStore: progress, preferencesStore: preferences, scope: scope, onBack: {})
    try screen.installPages()
    let reader = try #require(screen.reader)
    let stores = Task { try await screen.observeStores() }
    defer { stores.cancel() }
    try await comicEventually { screen.canPersist }
    reader.onReadingDirectionChanged(direction: direction)
    let size = ReaderIntSize(width: 852, height: 393)
    let layout = ComicReaderSpreadLayout(screen: screen, reader: reader, window: .init(width: size.width, height: size.height))
    let surface = ComicsPagedSurfaceState(screen: screen)
    defer { surface.dispose() }
    func settle() throws {
      try surface.configure(spreads: layout.spreads, size: size, canvas: TestCanvasColor)
    }
    func slider() throws -> ComicDock {
      let index = surface.pager.settledPage
      try #require(layout.spreads.indices.contains(index))
      return ComicDock(screen: screen, layout: ComicReaderSpreadLayout(screen: screen, reader: reader, window: layout.window))
    }
    try settle()
    let start = surface.pager.settledPage
    #expect(reader.currentPage == 11)
    #expect(try slider().layout.position.pageValue == (mode == .Double ? "Pages 12–13 of 17" : "Page 12 of 17"))
    #expect(try slider().layout.position.positionLabel == (mode == .Double ? "12–13 / 17" : "12 / 17"))

    func turn(_ step: Int) throws {
      let origin = surface.pager.settledPage
      surface.pager.scrollToPage(origin + step)
      let page = reader.currentPage, anchor = reader.resumeAnchorPage, finished = screen.finished
      surface.pager.scrollToPage(origin)
      try slider().adjust(step > 0 ? .increment : .decrement)
      #expect(reader.currentPage == page)
      #expect(reader.resumeAnchorPage == anchor)
      try settle()
      #expect(surface.pager.settledPage == origin + step)
      screen.leave(.Close)
      #expect(progress.saved == page)
      #expect(preferences.savedAnchors.last == anchor)
      #expect(progress.savedFinished == finished)
    }
    try turn(1)
    #expect(progress.saved == (mode == .Double ? 13 : 12))
    try turn(-1)
    #expect(surface.pager.settledPage == start)
    #expect(progress.saved == 11 && preferences.savedAnchors.last == 11)
    surface.pager.scrollToPage(layout.spreads.count - 2)
    try turn(1)
    #expect(progress.saved == 16 && progress.savedFinished == true)
    #expect(preferences.savedAnchors.last == (mode == .Double ? 15 : 16))
    try slider().adjust(.increment)
    screen.leave(.Close)
    #expect(progress.saved == 16 && progress.savedFinished == true)
    #expect(preferences.savedAnchors.last == (mode == .Double ? 15 : 16))
  }
}
