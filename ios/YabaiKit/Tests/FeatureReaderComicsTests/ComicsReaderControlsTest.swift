import CoreCommon
import FeatureReaderCore
import FeatureReaderPreferences
import Observation
import SwiftUI
import Synchronization
import Testing
import YabaiUI
@testable import FeatureReaderComics

@MainActor struct ComicsReaderControlsTest {
  @Test func sliderUsesTheDisplayedSpreadInBothDirectionsAndScroll() throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let screen = try controlsScreen(scope)
    let reader = try #require(screen.reader)
    func check(_ expected: [Int]) {
      let layout = ComicReaderSpreadLayout(screen: screen, reader: reader, window: phone)
      let dock = ComicDock(screen: screen, layout: layout)
      for (page, index) in expected.enumerated() {
        let preview = dock.shown(at: Float(page) / 4)
        #expect(preview.spreadIndex == index)
        #expect(preview.indexes.contains(page))
      }
    }
    for direction in ComicReadingDirection.allCases {
      reader.onReadingDirectionChanged(direction: direction)
      check([0, 1, 1, 2, 2])
      let wide = try #require(screen.pages.dropFirst(2).first)
      let spreads = buildComicPageSpreads(pages: screen.pages, readingDirection: direction,
        useDoublePageSpreads: true, pageMetadataById: [wide.id: .init(width: 1200, height: 600)])
      let index = ComicSpreadIndex(spreads: spreads, double: true, pageCount: screen.pages.count)
      #expect(screen.pages.indices.map { index[$0] } == [0, 1, 2, 3, 3])
    }
    reader.onSpreadModeChanged(spreadMode: .Single)
    check([0, 1, 2, 3, 4])
    reader.onSpreadModeChanged(spreadMode: .Double)
    try reader.onReaderModeChanged(mode: .verticalScroll)
    check([0, 1, 2, 3, 4])
  }

  @Test("a preview of the last pair cannot finish the issue before release")
  func previewAndFinish() throws {
    let scope = TaskScope(), progress = ScreensProgress()
    defer { scope.cancel() }
    var finishes = 0
    progress.enable()
    let screen = try controlsScreen(scope, progress: progress) { finishes += 1 }
    let reader = try #require(screen.reader)
    func dock() -> ComicDock {
      ComicDock(screen: screen, layout: .init(screen: screen, reader: reader, window: phone))
    }
    let start = dock()
    #expect(start.shown(at: nil).positionLabel == "1 / 5")
    let middle = start.shown(at: 0.5)
    #expect(middle.positionLabel == "2–3 / 5")
    #expect(middle.percentLabel == "60%")
    #expect(start.previewStrip(middle).selectedIndex == 1)
    let end = start.shown(at: 1)
    #expect(end.positionLabel == "4–5 / 5")
    #expect(end.percentLabel == "100%")
    #expect(start.previewStrip(end).selectedIndex == 2)
    #expect(start.finish == nil)
    #expect(reader.currentPage == 0 && progress.saveCalls == 0)
    start.seek(1)
    #expect(reader.currentPage == 4 && finishes == 0)
    let finish = try #require(dock().finish)
    finish()
    #expect(finishes == 1)
    #expect(progress.saved == 4 && progress.savedFinished == true)
    dock().adjust(.decrement)
    #expect(dock().finish == nil)
  }

  @Test("the strip number opens a pair and the phone picker marks both pages")
  func stripAndPicker() throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let screen = try controlsScreen(scope)
    let reader = try #require(screen.reader)
    func layout() -> ComicReaderSpreadLayout { .init(screen: screen, reader: reader, window: phone) }
    for direction in ComicReadingDirection.allCases {
      reader.onReadingDirectionChanged(direction: direction)
      let spread = try #require(layout().spreads.first { $0.resumePageIndex == 1 })
      #expect(try spread.previewLabel() == "2–3")
      let tile = ComicSpreadTile(screen: screen, spread: spread, enabled: false, selected: false)
      let pixels = try #require(ImageRenderer(content: tile).cgImage)
      #expect(pixels.width == 97 && pixels.height == 93)
      tile.select()
      let dock = ComicDock(screen: screen, layout: layout())
      #expect(dock.reversed == (direction == .rtl))
      screen.panel = .pages
      #expect(!dock.stripVisible)
      #expect(dock.layout.position.footer == "Pages 2–3 of 5 · 60%")
      #expect(dock.layout.position.indexes == [1, 2])
      screen.panel = .none
      try screen.selectPage(3)
      #expect(layout().position.positionLabel == "4–5 / 5")
    }
    try reader.onReaderModeChanged(mode: .verticalScroll)
    #expect(!ComicDock(screen: screen, layout: layout()).reversed)
    // The pair settles on its final page. A mode change keeps that progress.
    #expect(layout().position.indexes == [4])
    #expect(layout().position.atEnd)
    try screen.selectPage(3)
    #expect(layout().position.indexes == [3])
    #expect(!layout().position.atEnd)
    try screen.selectPage(4)
    #expect(layout().position.atEnd)
  }

  @Test("whole page resets the live spread and its pan")
  func wholePage() async throws {
    let scope = TaskScope(), clock = ComicManualClock()
    defer { scope.cancel() }
    let screen = try controlsScreen(scope, clock: clock)
    let reader = try #require(screen.reader)
    try screen.selectPage(1)
    let layout = ComicReaderSpreadLayout(screen: screen, reader: reader, window: phone)
    let surface = ComicsPagedSurfaceState(screen: screen)
    defer { surface.dispose() }
    let size = ReaderIntSize(width: 800, height: 800)
    try surface.configure(spreads: layout.spreads, size: size, canvas: TestCanvasColor)
    surface.imageLoaded(size)
    let viewport = try #require(surface.viewport)
    #expect(screen.zoomPill(for: layout.current) == nil)
    viewport.onGesture(centroid: size.center, zoomChange: 2, panChange: .init(x: 90, y: -80),
      containerSize: size, imageSize: size, fitMode: .FitPage)
    surface.zoomChanged()
    #expect(screen.zoomPill(for: layout.current) === viewport)
    #expect(screen.zoomPill(for: layout.spreads.first) == nil)
    screen.panel = .settings
    #expect(screen.zoomPill(for: layout.current) == nil)
    screen.panel = .none
    let before = viewport.window
    let invalidated = Mutex(false)
    withObservationTracking {
      _ = screen.zoomPill(for: layout.current)
      _ = screen.previewSize(in: ReaderSize(phone), spread: layout.current)
    } onChange: {
      invalidated.withLock { $0 = true }
    }
    viewport.onPan(panChange: .init(x: 10, y: 0), containerSize: size, imageSize: size, fitMode: .FitPage)
    #expect(viewport.window != before)
    screen.showWholePage()
    try await comicFrames(clock) { viewport.scale < 2 }
    #expect(viewport.scale > 1 && viewport.offset.x > 0 && viewport.offset.x < 100)
    try await comicFrames(clock) { viewport.scale == 1 }
    #expect(viewport.offset == .zero)
    #expect(!invalidated.withLock { $0 })
    surface.zoomChanged()
    #expect(screen.zoomPill(for: layout.current) == nil)
  }

  @Test func liveCopyUsesTheVisibleFitAndKeepsTheSameSurface() throws {
    let scope = TaskScope(), progress = ScreensProgress()
    defer { scope.cancel() }
    let screen = try controlsScreen(scope, progress: progress)
    let reader = try #require(screen.reader)
    let layout = ComicReaderSpreadLayout(screen: screen, reader: reader, window: phone)
    let surface = ComicsPagedSurfaceState(screen: screen)
    defer { surface.dispose() }
    func configure() throws {
      try surface.configure(spreads: layout.spreads, size: .init(width: 400, height: 800), canvas: TestCanvasColor)
    }
    try configure()
    surface.imageLoaded(.init(width: 1200, height: 600))
    let original = try #require(surface.viewport)
    screen.panel = .settings
    let page = screen.previewSize(in: ReaderSize(phone), spread: layout.current)
    #expect(page == ReaderSize(width: 400, height: 200))
    let transform = layout.previewTransform(safeArea: .init(top: 60, bottom: 40), page: page.cgSize)
    #expect(transform.center == CGPoint(x: 200, y: 145.5))
    #expect(abs(transform.scale - 0.96) < 0.001)
    let landscape = ComicReaderSpreadLayout(screen: screen, reader: reader, window: .init(width: 720, height: 380))
    let side = landscape.previewTransform(safeArea: .init(bottom: 20, leading: 60, trailing: 20), page: page.cgSize)
    #expect(side.center == CGPoint(x: 180, y: 190))
    #expect(abs(side.scale - 0.86) < 0.001)
    reader.onPageFitModeChanged(fitMode: .FitHeight)
    try configure()
    #expect(screen.previewSize(in: ReaderSize(phone), spread: layout.current) == ReaderSize(phone))
    #expect(surface.viewport === original)
    reader.onPageFitModeChanged(fitMode: .FitWidth)
    try configure()
    #expect(screen.previewSize(in: ReaderSize(phone), spread: layout.current) == page)
    original.zoomTo(targetScale: 2, focalPoint: .zero, resetOffsetAtMinimum: false,
      containerSize: .init(width: 400, height: 800), imageSize: .init(width: 1200, height: 600), fitMode: .FitWidth)
    surface.zoomChanged()
    #expect(screen.previewSize(in: ReaderSize(phone), spread: layout.current) == ReaderSize(phone))
    screen.panel = .none
    #expect(screen.zoomPill(for: layout.current) === original)
    surface.pager.scrollToPage(1)
    #expect(screen.zoomPill(for: layout.current) == nil)
    #expect(surface.viewport !== original)
    try reader.onReaderModeChanged(mode: .verticalScroll)
    #expect(screen.previewSize(in: ReaderSize(phone), spread: nil) == ReaderSize(phone))
    #expect(screen.zoomPill(for: nil) == nil)
    #expect(progress.saveCalls == 0)
  }

  @Test("scroll hides the spread choice and paged display choices but keeps direction and page numbers")
  func settings() throws {
    let reader = ComicsReaderState(initialPage: 0, pageCount: 5)
    func choices(_ tab: ComicSettingsTab) -> String {
      let view = ComicSettingsChoices(reader: reader, tab: tab, pageNumbersVisible: true,
        onPageNumbersVisibleChanged: { _ in })
      var tree = ""
      dump(view.body, to: &tree, maxDepth: 30, maxItems: 1600)
      return tree
    }
    let reading = choices(.reading), display = choices(.display)
    #expect(reading.contains("\"Layout\"") && reading.contains("\"Direction\"") && reading.contains("\"Pages\""))
    #expect(display.contains("\"Fit\"") && display.contains("\"Page turn\"") && display.contains("Hide page numbers"))
    try reader.onReaderModeChanged(mode: .verticalScroll)
    let scroll = choices(.reading), scrollDisplay = choices(.display)
    #expect(scroll.contains("\"Direction\"") && !scroll.contains("\"Pages\""))
    #expect(scroll.contains("Scroll vertically through the issue. Switch to Paged for spreads and page turns."))
    #expect(!scrollDisplay.contains("\"Fit\"") && !scrollDisplay.contains("\"Page turn\""))
    #expect(scrollDisplay.contains("Page turns and fit are available in Paged mode."))
    #expect(scrollDisplay.contains("Hide page numbers"))
  }

  private let phone = CGSize(width: 400, height: 800)
}

@MainActor func controlsScreen(_ scope: TaskScope, progress: ScreensProgress = ScreensProgress(),
  clock: ComicManualClock = ComicManualClock(), onCompletion: @escaping () -> Void = {}) throws -> ComicsReaderScreenState {
  let screen = ComicsReaderScreenState(item: screenItem(count: 5), pageSource: try ScreensPageSource(count: 5),
    progressStore: progress, preferencesStore: ScreensPreferences(spread: .Double), scope: scope,
    clock: clock, onBack: {}, onCompletion: onCompletion)
  try screen.installPages()
  return screen
}

#if os(macOS)
import AppKit

extension ComicsReaderControlsTest {
  @Test("a tap between the bars' buttons does not reach the page")
  func tapsBetweenControls() throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let screen = try controlsScreen(scope)
    let reader = try #require(screen.reader)
    var taps = 0
    let content = ZStack {
      Color.black.onTapGesture { taps += 1 }
      ComicsReaderChrome(screen: screen, reader: reader,
        layout: .init(screen: screen, reader: reader, window: phone), safeArea: .init())
    }.frame(width: phone.width, height: phone.height)
    let host = NSHostingView(rootView: content)
    let window = NSWindow(contentRect: CGRect(origin: .zero, size: phone),
      styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    window.orderFront(nil)
    defer { window.orderOut(nil); window.contentView = nil }
    host.layoutSubtreeIfNeeded()
    func tap(_ point: CGPoint) throws {
      let location = host.convert(point, to: nil)
      for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        let event = try #require(NSEvent.mouseEvent(with: type, location: location, modifierFlags: [],
          timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
          context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        window.sendEvent(event)
      }
    }
    try tap(CGPoint(x: 200, y: 75))
    try tap(CGPoint(x: 348, y: 750))
    #expect(taps == 0)
    #expect(reader.currentPage == 0)
    try tap(CGPoint(x: 200, y: 400))
    #expect(taps == 1)
  }
}
#endif
