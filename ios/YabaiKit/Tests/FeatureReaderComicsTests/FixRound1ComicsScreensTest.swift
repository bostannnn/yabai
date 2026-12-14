import CoreCommon
import CoreModel
@testable import FeatureReaderCore
import Foundation
import Synchronization
import Testing
@testable import FeatureReaderComics

private final class FixRound1Recorder: JournalReadingSessionRecorder, Sendable {
  private let storage = Mutex<[JournalReadingSessionInput]>([])
  var records: [JournalReadingSessionInput] { storage.withLock { $0 } }
  func recordReadingSession(input: JournalReadingSessionInput) async throws {
    storage.withLock { $0.append(input) }
  }
}

@MainActor struct FixRound1ComicsScreensTest {
  @Test func fixRound1EmptyOpeningDoesNotRecordSession() async throws {
    let scope = TaskScope(), recorder = FixRound1Recorder(), source = try ScreensPageSource(count: 0)
    defer { scope.cancel() }
    let progress = ScreensProgress()
    let screen = ComicsReaderScreenState(item: screenItem(), pageSource: source,
      progressStore: progress, preferencesStore: ScreensPreferences(), scope: scope,
      journalReadingSessionRecorder: recorder, onBack: {})
    try screen.installPages()
    #expect(screen.reader == nil)
    screen.lifecycle.appear()
    try await Task.sleep(for: .milliseconds(20))
    screen.lifecycle.close(); screen.lifecycle.disappear()
    try await Task.sleep(for: .milliseconds(20))
    #expect(recorder.records.isEmpty)
    #expect(progress.flushes == 0)
  }

  @Test func fixRound1DelayedOpeningStartsSessionWhenPagesArrive() async throws {
    let scope = TaskScope(), recorder = FixRound1Recorder(), source = try ScreensPageSource(count: 0)
    defer { scope.cancel() }
    let screen = ComicsReaderScreenState(item: screenItem(), pageSource: source,
      progressStore: ScreensProgress(), preferencesStore: ScreensPreferences(), scope: scope,
      journalReadingSessionRecorder: recorder, onBack: {})
    screen.lifecycle.appear()
    try await Task.sleep(for: .milliseconds(20))
    // End the empty branch, then enter the nonempty content as the view does.
    screen.lifecycle.disappear()
    let pagesArrivedAt = Int64(Date().timeIntervalSince1970 * 1000)
    source.flow.set(samplePages(count: 3)); screen.observed.retry()
    try screen.installPages(); screen.lifecycle.appear()
    try await Task.sleep(for: .milliseconds(20))
    screen.lifecycle.close(); screen.lifecycle.disappear()
    try await comicEventually { !recorder.records.isEmpty }
    try await Task.sleep(for: .milliseconds(20))
    #expect(recorder.records.count == 1)
    #expect(recorder.records.allSatisfy { $0.startedAtEpochMillis >= pagesArrivedAt && $0.pageCount == 3 })
  }

  @Test func fixRound1SettlingPreservesSecondHeldCurl() async throws {
    let scope = TaskScope(), clock = ComicManualClock(), gate = ReaderWorkSignal()
    defer { scope.cancel() }
    let source = try ScreensPageSource(gate: gate)
    // Advance only animation frames. Image composition runs on a real executor,
    // so driving its timeout with fake frames can expire it before the image is ready.
    let screen = ComicsReaderScreenState(item: screenItem(), pageSource: source,
      progressStore: ScreensProgress(), preferencesStore: ScreensPreferences(turn: .Curl),
      scope: scope, clock: clock, onBack: {})
    try screen.installPages()
    let surface = ComicsPagedSurfaceState(screen: screen, shaderSupported: true)
    defer { surface.dispose() }
    let spreads = buildComicPageSpreads(pages: screen.pages, readingDirection: .ltr,
      useDoublePageSpreads: false, pageMetadataById: [:])
    let size = ReaderIntSize(width: 300, height: 400)
    try surface.configure(spreads: spreads, size: size, canvas: TestCanvasColor)
    let touch = try #require(surface.touch), curl = try #require(surface.curl)
    touch.receive([comicPointer(270)])
    touch.receive([comicPointer(105, time: 80)])
    touch.receive([comicPointer(105, pressed: false, time: 81)])
    try await comicEventually { curl.turner.isBusy }
    touch.receive([comicPointer(270, time: 1000)])
    touch.receive([comicPointer(105, time: 1080)])
    let held = try #require(curl.gestures.request)
    gate.complete()
    try await comicFrames(clock) { surface.pager.settledPage == 1 }
    // Exercise both the settle callback and the view's anchor-keyed reconfiguration/image callback.
    try surface.configure(spreads: spreads, size: size, canvas: TestCanvasColor)
    surface.imageLoaded(.init(width: 32, height: 48))
    #expect(curl.gestures.request === held)
    let rebound = try #require(surface.touch)
    rebound.receive([comicPointer(105, pressed: false, time: 1081)])
    try await comicFrames(clock) { !curl.turner.isBusy }
    #expect(surface.pager.settledPage == 2)
    #expect(screen.reader?.currentPage == 2)
  }

  @Test func fixRound1MetadataKeepsHeldCurlWithStableSpreadIDs() async throws {
    let scope = TaskScope(), clock = ComicManualClock(), source = try ScreensPageSource()
    defer { scope.cancel() }
    let reader = ComicsReaderState(initialPage: 0, pageCount: 3, initialSpreadMode: .Single, initialPageTurnStyle: .Curl)
    let pager = ComicPagerState(pageCount: 3, width: 300, clock: clock)
    let curl = ComicPageCurlController(item: screenItem(), source: source, canvasColor: TestCanvasColor,
      pager: pager, scope: scope, clock: clock, sleep: { try await clock.sleep($0) })
    defer { curl.dispose() }
    let before = buildComicPageSpreads(pages: source.flow.value, readingDirection: .ltr,
      useDoublePageSpreads: false, pageMetadataById: [:])
    let after = buildComicPageSpreads(pages: source.flow.value, readingDirection: .ltr,
      useDoublePageSpreads: false, pageMetadataById: ["page-0": .init(width: 32, height: 48)])
    #expect(before.map(\.id) == after.map(\.id))
    #expect(before != after)
    curl.configure(spreads: before, size: .init(width: 300, height: 400), reader: reader, shaderSupported: true)
    curl.gestures.receive([comicPointer(270)])
    curl.gestures.receive([comicPointer(105, time: 80)])
    try await comicEventually { curl.interaction != nil }
    let held = try #require(curl.gestures.request)
    curl.configure(spreads: after, size: .init(width: 300, height: 400), reader: reader, shaderSupported: true)
    try await curl.prewarm(loaded: [0])
    #expect(curl.gestures.request === held)
    curl.gestures.receive([comicPointer(105, pressed: false, time: 81)])
    try await comicFrames(clock) { !curl.turner.isBusy }
    #expect(pager.settledPage == 1)
  }

  @Test func fixRound1ContinuousEndUsesEachUserDelta() throws {
    let reader = ComicsReaderState(initialPage: 2, pageCount: 3)
    let state = ComicsContinuousSurfaceState(reader: reader, pageCount: 3, clock: ComicManualClock())
    var completions = 0
    func geometry(_ offset: CGFloat) throws {
      try state.updateGeometry(.init(offset: offset, contentHeight: 1000, viewportHeight: 400), onNavigatePastEnd: { completions += 1 })
    }
    try geometry(600)
    try state.phase(scrolling: true, userDragging: true)
    for offset in [610, 620, 630] { try geometry(CGFloat(offset)) }
    #expect(completions == 0)
    try geometry(630) // An unchanged offset produces no unconsumed input.
    #expect(completions == 0)
    try geometry(654) // Strictly greater than 24, as in Kotlin.
    #expect(completions == 0)
    try state.phase(scrolling: true, userDragging: false)
    try geometry(700)
    #expect(completions == 0)
    try state.phase(scrolling: true, userDragging: true)
    try geometry(710)
    #expect(completions == 0)
    try geometry(735)
    #expect(completions == 1)
    try geometry(770)
    #expect(completions == 1)
  }

  @Test(arguments: [2, Int.max, 3])
  func fixRound1MetadataAssertionRejectsCover(failures: Int) throws {
    let scope = TaskScope(); defer { scope.cancel() }
    let source = try ScreensPageSource(count: 4, delayedIndex: 3, failuresBeforeSuccess: failures)
    let screen = ComicsReaderScreenState(item: screenItem(count: 4), pageSource: source,
      progressStore: ScreensProgress(initial: 2), preferencesStore: ScreensPreferences(spread: .Double),
      scope: scope, onBack: {})
    try screen.installPages()
    let surface = ComicsPagedSurfaceState(screen: screen); defer { surface.dispose() }
    let spreads = buildComicPageSpreads(pages: screen.pages, readingDirection: .ltr,
      useDoublePageSpreads: true, pageMetadataById: [:])
    try surface.configure(spreads: spreads, size: .init(width: 300, height: 400), canvas: TestCanvasColor)
    #expect(metadataRestoredSpreadIsVisible(spreads: spreads, pager: surface.pager))
    surface.pager.scrollToPage(0)
    #expect(spreads[surface.pager.settledPage].id == "spread-cover")
    #expect(!metadataRestoredSpreadIsVisible(spreads: spreads, pager: surface.pager))
  }

  @Test(arguments: [false, true])
  func autoPreviewUsesReaderSize(landscape: Bool) throws {
    let scope = TaskScope(); defer { scope.cancel() }
    let screen = ComicsReaderScreenState(item: screenItem(count: 6), pageSource: try ScreensPageSource(count: 6),
      progressStore: ScreensProgress(initial: 2), preferencesStore: ScreensPreferences(spread: .Auto),
      scope: scope, onBack: {})
    try screen.installPages()
    let reader = try #require(screen.reader)
    let window = landscape ? CGSize(width: 852, height: 393) : CGSize(width: 393, height: 852)
    func chrome() -> ComicsReaderChrome {
      ComicsReaderChrome(screen: screen, currentPageIndexes: [reader.currentPage],
        layout: ComicReaderSpreadLayout(screen: screen, reader: reader, window: window))
    }
    let view = chrome()
    let spreads = view.previewStrip.spreads
    #expect(spreads == view.layout.spreads)
    #expect(spreads.map(\.pageIndexes) == (landscape ? [[0], [1, 2], [3, 4], [5]] : [[0], [1], [2], [3], [4], [5]]))
    #expect(try spreads.map { try $0.previewLabel() } == (landscape ? ["1", "2–3", "4–5", "6"] : ["1", "2", "3", "4", "5", "6"]))
    let selected = try #require(spreads.first { $0.pageIndexes.contains(reader.currentPage) })
    #expect(selected.pageIndexes == (landscape ? [1, 2] : [2]))
    #expect(selected.resumePageIndex == (landscape ? 1 : 2))
    try screen.selectPage(selected.resumePageIndex)
    #expect(reader.currentPage == (landscape ? 1 : 2))
    try reader.onReaderModeChanged(mode: .verticalScroll)
    #expect(chrome().previewStrip.spreads.map(\.pageIndexes) == [[0], [1], [2], [3], [4], [5]])
  }
}
