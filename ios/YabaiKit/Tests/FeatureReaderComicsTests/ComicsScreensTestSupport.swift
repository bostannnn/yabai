import CoreCommon
import CoreGraphics
import CoreModel
@testable import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Synchronization
import Testing
@testable import FeatureReaderComics

final class ComicManualClock: Sendable, ReaderFrameClock {
  private struct Sleeper {
    let deadline: Int64
    let signal: ReaderWorkSignal
  }
  private struct State {
    var now: Int64 = 0
    var sleepers: [UUID: Sleeper] = [:]
    var registrations = 0
  }
  private let state = Mutex(State())
  var now: Int64 { state.withLock { $0.now } }
  var pending: Int { state.withLock { $0.sleepers.count } }
  var registrations: Int { state.withLock { $0.registrations } }
  func set(_ now: Int64) { state.withLock { $0.now = now } }
  func advance(_ millis: Int64) {
    let signals = state.withLock { state in
      state.now += millis
      let due = state.sleepers.filter { $0.value.deadline <= state.now }
      for id in due.keys { state.sleepers[id] = nil }
      return due.values.map(\.signal)
    }
    for signal in signals { signal.complete() }
  }
  func sleep(_ milliseconds: Int64) async throws {
    try Task.checkCancellation()
    if milliseconds <= 0 { return }
    let id = UUID()
    let signal = ReaderWorkSignal()
    state.withLock {
      $0.sleepers[id] = Sleeper(deadline: $0.now + milliseconds, signal: signal)
      $0.registrations += 1
    }
    defer { _ = state.withLock { $0.sleepers.removeValue(forKey: id) } }
    try await signal.wait()
  }
  func nextFrameNanos() async throws -> Int64 {
    try await sleep(16)
    return now * 1_000_000
  }
}
struct ComicTestTimeout: Error {}
@MainActor func comicEventually(_ condition: () -> Bool) async throws {
  let deadline = ContinuousClock.now.advanced(by: .seconds(5))
  while !condition() {
    if ContinuousClock.now > deadline { throw ComicTestTimeout() }
    await Task.yield()
  }
}
@MainActor func comicFrames(_ clock: ComicManualClock, until condition: () -> Bool) async throws {
  let deadline = ContinuousClock.now.advanced(by: .seconds(5))
  while !condition() {
    if ContinuousClock.now > deadline { throw ComicTestTimeout() }
    if clock.pending > 0 { clock.advance(16) }
    await Task.yield()
  }
}
func screenItem(count: Int = 3) -> ReadableItem {
  .init(id: "smoke-comic", sourceType: .KAVITA, libraryId: "k-comics", remoteId: "smoke-comic",
    title: "Smoke Test Comic", format: .CBZ, pageCount: count)
}
func comicPointer(_ x: Float, _ y: Float = 200, id: Int = 0, pressed: Bool = true, time: Int64 = 0) -> ReaderPointerSample {
  .init(id: id, position: .init(x: x, y: y), pressed: pressed, timeMillis: time)
}
final class ScreensPageSource: ComicPageSource, Sendable {
  let flow: CurrentValueFlow<[ComicPageSpec]>
  let gate: ReaderWorkSignal?
  let failuresBeforeSuccess: Int
  let delayedIndex: Int?
  let usesItemCount: Bool
  let images: [CGImage]
  private struct State { var getCalls = 0; var attempts = 0; var previewCalls = 0 }
  private let storage = Mutex(State())
  var getCalls: Int { storage.withLock { $0.getCalls } }
  var attempts: Int { storage.withLock { $0.attempts } }
  var previewCalls: Int { storage.withLock { $0.previewCalls } }
  init(count: Int = 3, gate: ReaderWorkSignal? = nil, delayedIndex: Int? = nil,
       failuresBeforeSuccess: Int = 0, usesItemCount: Bool = false) throws {
    flow = CurrentValueFlow(samplePages(count: count)); self.gate = gate
    self.delayedIndex = delayedIndex; self.failuresBeforeSuccess = failuresBeforeSuccess; self.usesItemCount = usesItemCount
    images = try (0..<max(6, count)).map { i in
      try solidBitmap(width: i == delayedIndex ? 96 : 32, height: 48,
        color: i == 0 ? .init(red: 1, green: 0, blue: 0) : i == 1 ? .init(red: 0, green: 1, blue: 0) : .init(red: 0, green: 0, blue: 1))
    }
  }
  func getPages(item: ReadableItem) -> [ComicPageSpec] {
    storage.withLock { $0.getCalls += 1 }
    return usesItemCount ? samplePages(count: item.pageCount ?? 0) : flow.value
  }
  func observePages(item: ReadableItem) -> ModelFlow<[ComicPageSpec]> {
    if usesItemCount {
      let value = samplePages(count: item.pageCount ?? 0)
      return ModelFlow { AsyncThrowingStream { $0.yield(value); $0.finish() } }
    }
    return flow.flow
  }
  func loadPageImage(item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority) async throws -> ComicPageLoadResult {
    if page.pageIndex > 0 { try await gate?.wait() }
    if page.pageIndex == delayedIndex && priority == .Prefetch {
      let attempt = storage.withLock { $0.attempts += 1; return $0.attempts }
      if attempt <= failuresBeforeSuccess { return .failure("Metadata warmup failed") }
    }
    return .success(images[page.pageIndex % images.count])
  }
  func loadPagePreview(item: ReadableItem, page: ComicPageSpec, options: ComicPagePreviewOptions) async throws -> ComicPagePreviewResult {
    storage.withLock { $0.previewCalls += 1 }; return .unavailable
  }
}
final class ScreensProgress: ComicReaderProgressStore, Sendable {
  let isHydratedFlow = CurrentValueFlow(true)
  let savedPagesFlow: CurrentValueFlow<ModelStringMap<Int>>
  private struct State {
    var persisted: ModelStringMap<Int> = [:]
    var savedFinished: Bool?
    var enabled = false; var saves = 0; var flushes = 0
  }
  private let storage = Mutex(State())
  private let initial: ModelStringMap<Int>
  init(initial: Int? = nil, restored: Int? = nil) {
    self.initial = initial.map { ["smoke-comic": $0] } ?? [:]
    savedPagesFlow = CurrentValueFlow(restored.map { ["smoke-comic": $0] } ?? [:])
  }
  var saved: Int? { storage.withLock { $0.persisted["smoke-comic"] } }
  var savedFinished: Bool? { storage.withLock { $0.savedFinished } }
  var saveCalls: Int { storage.withLock { $0.saves } }
  var flushes: Int { storage.withLock { $0.flushes } }
  func enable() { storage.withLock { $0.enabled = true } }
  func hydrateBeforeProjection(page: Int) {
    storage.withLock { $0.persisted["smoke-comic"] = page }
    isHydratedFlow.set(true)
  }
  func loadPage(item: ReadableItem) -> Int? { storage.withLock { $0.persisted[item.id] } ?? initial[item.id] }
  func savePage(item: ReadableItem, pageIndex: Int, pageCount: Int, isFinished: Bool) {
    storage.withLock {
      $0.saves += 1
      if $0.enabled { $0.persisted[item.id] = pageIndex; $0.savedFinished = isFinished }
    }
  }
  func requestFlushPendingWrites() { storage.withLock { $0.flushes += 1 } }
}
final class ScreensPreferences: ComicReaderPreferencesStore, Sendable {
  let isHydratedFlow: CurrentValueFlow<Bool>
  let savedPreferencesFlow = CurrentValueFlow<ModelStringMap<ComicReaderPreferencesSnapshot>>([:])
  let spread: ComicSpreadMode
  let turn: PageTurnStyle
  let mode: ComicReaderMode
  let anchors = Mutex<[Int]>([])
  init(spread: ComicSpreadMode = .Single, turn: PageTurnStyle = .Slide, mode: ComicReaderMode = .paged, hydrated: Bool = true) {
    self.spread = spread; self.turn = turn; self.mode = mode; isHydratedFlow = CurrentValueFlow(hydrated)
  }
  func loadSpreadMode(item: ReadableItem) -> ComicSpreadMode { spread }
  func loadPageTurnStyle(item: ReadableItem) -> PageTurnStyle { turn }
  func loadReaderMode(item: ReadableItem) -> ComicReaderMode { mode }
  func saveResumeAnchorPage(item: ReadableItem, pageIndex: Int?, progressPage: Int?) { if let pageIndex { anchors.withLock { $0.append(pageIndex) } } }
  var savedAnchors: [Int] { anchors.withLock { $0 } }
  func hydrate(anchor: Int) {
    savedPreferencesFlow.set(["smoke-comic": .init(readerMode: mode, readingDirection: .ltr, pageFitMode: .FitPage,
      spreadMode: spread, splitWidePages: false, resumeAnchorPage: anchor, resumeSegment: nil)])
    isHydratedFlow.set(true)
  }
}
@MainActor final class ComicGestureHarness {
  let scope = TaskScope()
  let clock = ComicManualClock()
  let pager: ComicPagerState
  let viewport: ComicPageViewportState
  var overlayVisible: Bool
  var navigation = 0
  var touch: ComicReaderTouchController!
  init(direction: ComicReadingDirection = .ltr, page: Int = 0, overlay: Bool = false, pageCount: Int = 2) throws {
    pager = ComicPagerState(pageCount: pageCount, initialPage: page, width: 300, rightToLeft: direction == .rtl, clock: clock)
    viewport = try ComicPageViewportState(initialScale: 1, initialOffsetX: 0, initialOffsetY: 0, frameClock: clock)
    overlayVisible = overlay
    configure(direction)
  }
  func configure(_ direction: ComicReadingDirection) {
    touch?.cancel()
    pager.rightToLeft = direction == .rtl
    let controller = ComicReaderGestureController(containerSize: .init(width: 300, height: 400), imageSize: .init(width: 1200, height: 1800),
      viewportState: viewport, readingDirection: direction, pageFitMode: .FitPage, animationScope: scope,
      onInteraction: {}, onToggleOverlay: { [weak self] in self?.overlayVisible.toggle() },
      onNavigatePrevious: { [weak self] in self?.navigation -= 1 }, onNavigateNext: { [weak self] in self?.navigation += 1 })
    touch = ComicReaderTouchController(gestures: controller, pager: pager, scope: scope,
      sleep: { [clock] in try await clock.sleep($0) }, isZoomed: { [viewport] in viewport.isZoomed })
  }
  func swipe(from: Float = 270, to: Float = 30, time: Int64 = 0, duration: Int64 = 80) {
    touch.receive([comicPointer(from, time: time)])
    touch.receive([comicPointer(to, time: time + duration)])
    touch.receive([comicPointer(to, pressed: false, time: time + duration + 1)])
  }
  func tap(_ x: Float, time: Int64 = 0) async throws {
    touch.receive([comicPointer(x, time: time)])
    touch.receive([comicPointer(x, pressed: false, time: time + 10)])
    try await comicEventually { clock.pending > 0 }; clock.advance(301)
    for _ in 0..<20 { await Task.yield() }
  }
  func doubleTap(_ x: Float) async throws {
    touch.receive([comicPointer(x)])
    touch.receive([comicPointer(x, pressed: false, time: 10)])
    touch.receive([comicPointer(x, time: 100)])
    touch.receive([comicPointer(x, pressed: false, time: 110)])
    try await comicFrames(clock) { viewport.scale == 2 }
  }
  func stop() { touch.cancel(); scope.cancel() }
}
