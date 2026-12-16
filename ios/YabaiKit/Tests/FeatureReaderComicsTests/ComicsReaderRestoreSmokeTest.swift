import CoreCommon
import CoreModel
import FeatureReaderCore
import Testing
@testable import FeatureReaderComics

@MainActor private final class SmokeHarness {
  let scope = TaskScope(), clock = ComicManualClock()
  let screen: ComicsReaderScreenState
  let progress: ScreensProgress
  let preferences: ScreensPreferences
  let gestures: ComicGestureHarness
  var stores: Task<Void, any Error>?
  init(progress: ScreensProgress, preferences: ScreensPreferences = ScreensPreferences(), count: Int = 3,
    openMode: ReaderOpenMode = .Default, onBack: @escaping () -> Void = {}) throws {
    self.progress = progress; self.preferences = preferences
    screen = ComicsReaderScreenState(item: screenItem(count: count), pageSource: try ScreensPageSource(count: count),
      progressStore: progress, preferencesStore: preferences, scope: scope, clock: clock,
      sleep: { [clock] in try await clock.sleep($0) }, openMode: openMode, onBack: onBack)
    try screen.installPages()
    gestures = try ComicGestureHarness(page: screen.reader?.currentPage ?? 0, pageCount: count)
    gestures.pager.onSettled = { [screen] in try? screen.reader?.onPageSettled(pageIndex: $0) }
  }
  func start(waitReady: Bool = true) async throws {
    stores = Task { try await screen.observeStores() }
    if waitReady { try await comicEventually { screen.canPersist } }
    screen.lifecycle.appear()
  }
  func next() async throws {
    let target = gestures.pager.settledPage + 1
    gestures.swipe()
    try await comicFrames(gestures.clock) { gestures.pager.settledPage == target }
  }
  func stop() { stores?.cancel(); gestures.stop(); scope.cancel() }
}
@MainActor func metadataRestoredSpreadIsVisible(spreads: [ComicPageSpread], pager: ComicPagerState) -> Bool {
  pager.visiblePages.contains { index in
    spreads.indices.contains(index) && spreads[index].id == "spread-1"
  }
}
@MainActor struct ComicsReaderRestoreSmokeTest {
  @Test func reader_restores_latest_page_after_close_and_reopen() async throws {
    let progress = ScreensProgress(initial: 1)
    let h = try SmokeHarness(progress: progress, onBack: { progress.enable() }); defer { h.stop() }
    try await h.start(); #expect(h.screen.reader?.progressLabel == "2 / 3")
    try await h.next(); #expect(h.screen.reader?.progressLabel == "3 / 3")
    #expect(progress.saved == nil)
    h.screen.lifecycle.close(); h.screen.lifecycle.disappear()
    #expect(progress.saved == 2)
    let reopened = try SmokeHarness(progress: progress); defer { reopened.stop() }
    try await reopened.start(); #expect(reopened.screen.reader?.progressLabel == "3 / 3")
  }
  @Test func reader_persists_latest_page_before_back_callback_closes_reader() async throws {
    let progress = ScreensProgress(initial: 1); progress.enable()
    var closed = false
    let h = try SmokeHarness(progress: progress, onBack: { #expect(progress.saved == 2); closed = true }); defer { h.stop() }
    try await h.start(); #expect(h.screen.reader?.progressLabel == "2 / 3")
    try await h.next(); #expect(h.screen.reader?.progressLabel == "3 / 3")
    h.screen.lifecycle.close()
    #expect(closed && progress.saved == 2)
  }
  @Test(.disabled("Requires a real iOS scene entering background and returning; the explicit Stop/Start callbacks are covered by addedBackgroundCallbacks."))
  func reader_persists_latest_page_when_activity_stops() {}

  @Test("Added: background lifecycle callback persists latest page and foreground retains it")
  func addedBackgroundCallbacks() async throws {
    let progress = ScreensProgress(initial: 1)
    let h = try SmokeHarness(progress: progress); defer { h.stop() }
    try await h.start(); try await h.next()
    #expect(progress.saved == nil)
    progress.enable(); h.screen.lifecycle.background()
    #expect(progress.saved == 2)
    h.screen.lifecycle.foreground(); #expect(h.screen.reader?.progressLabel == "3 / 3")
  }
  private func metadata(failures: Int) async throws {
    let clock = ComicManualClock()
    let source = try ScreensPageSource(count: 4, delayedIndex: 3, failuresBeforeSuccess: failures)
    let plan = ComicSpreadPlanController(sleep: { try await clock.sleep($0) })
    var done = false
    let task = Task {
      try await plan.load(item: screenItem(count: 4), pages: source.flow.value, source: source,
        currentPage: 2, useDoublePageSpreads: true, enabled: true)
      done = true
    }
    defer { task.cancel() }
    let before = buildComicPageSpreads(pages: source.flow.value, readingDirection: .ltr, useDoublePageSpreads: true, pageMetadataById: [:])
    let scope = TaskScope()
    defer { scope.cancel() }
    let screen = ComicsReaderScreenState(item: screenItem(count: 4), pageSource: source,
      progressStore: ScreensProgress(initial: 2), preferencesStore: ScreensPreferences(spread: .Double),
      scope: scope, clock: clock, onBack: {})
    try screen.installPages()
    let surface = ComicsPagedSurfaceState(screen: screen)
    defer { surface.dispose() }
    try surface.configure(spreads: before, size: .init(width: 300, height: 400), canvas: TestCanvasColor)
    #expect(metadataRestoredSpreadIsVisible(spreads: before, pager: surface.pager))
    try await comicFrames(clock) { done }
    try await task.value
    #expect(source.attempts == 3)
    clock.advance(1500)
    for _ in 0..<20 { await Task.yield() }
    #expect(source.attempts == 3)
    if failures >= 3 { #expect(plan.degraded.contains("page-3")) }
    else { #expect(plan.state.metadataByPageId["page-3"]?.width == 96) }
  }
  @Test func reader_retries_required_metadata_until_spread_is_ready() async throws { try await metadata(failures: 2) }
  @Test func reader_falls_back_after_permanent_required_metadata_failures() async throws { try await metadata(failures: .max) }
  @Test func reader_does_not_reclassify_after_temporary_fallback_threshold() async throws { try await metadata(failures: 3) }
  @Test(arguments: [nil, 1] as [Int?])
  func coldRestoreReadsHydratedPageBeforeSavingWhileProjectionLags(projected: Int?) async throws {
    let progress = ScreensProgress(restored: projected)
    progress.isHydratedFlow.set(false)
    progress.enable()
    let h = try SmokeHarness(progress: progress, count: 4)
    defer { h.stop() }
    try await h.start(waitReady: false)
    try await comicEventually { h.screen.preferencesRestoreCompleted }
    h.screen.persistPosition()
    #expect(progress.saveCalls == 0)
    progress.hydrateBeforeProjection(page: 2)
    try await comicEventually { h.screen.canPersist }
    #expect(progress.savedPagesFlow.value["smoke-comic"] == projected)
    #expect(h.screen.reader?.currentPage == 2)
    h.screen.persistPosition()
    #expect(progress.saveCalls == 1)
    #expect(progress.saved == 2)
  }
  @Test func reader_does_not_persist_resume_anchor_before_preferences_hydrate() async throws {
    let progress = ScreensProgress(restored: 2), preferences = ScreensPreferences(spread: .Double, hydrated: false)
    let h = try SmokeHarness(progress: progress, preferences: preferences, count: 4); defer { h.stop() }
    try await h.start(waitReady: false)
    try await comicEventually { h.screen.reader?.currentPage == 2 }
    #expect(h.screen.reader?.progressLabel == "3 / 4")
    h.screen.persistPosition(); #expect(progress.saveCalls == 0 && preferences.savedAnchors.isEmpty)
    preferences.hydrate(anchor: 1)
    try await comicEventually { h.screen.canPersist }
    h.screen.persistPosition()
    #expect(progress.saveCalls > 0 && preferences.savedAnchors.first == 1)
    #expect(!preferences.savedAnchors.contains(2))
  }
  @Test func reader_start_from_beginning_ignores_saved_progress_for_auto_next_open() async throws {
    let h = try SmokeHarness(progress: ScreensProgress(initial: 2, restored: 2), count: 4, openMode: .StartFromBeginning); defer { h.stop() }
    try await h.start(); #expect(h.screen.reader?.progressLabel == "1 / 4")
  }
}
