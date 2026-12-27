import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Synchronization
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicsReaderSessionAdapterTest {
  @Test("preferences hydration waits for session and inherited preference stores") func test0()
    async throws
  {

    let scope = TaskScope()
    let sessionStore = TestReaderSessionStore(isHydrated: true)
    let directionStore = TestComicReadingDirectionPreferencesStore(isHydrated: false)
    let modeStore = TestComicReaderModePreferencesStore(isHydrated: true)
    let adapter = ComicsReaderSessionAdapter(
      sessionStore: sessionStore, directionPreferencesStore: directionStore,
      readerModePreferencesStore: modeStore, scope: scope)

    assertFalse(adapter.isHydratedFlow.value)

    directionStore.setHydrated(true)
    try await eventually { adapter.isHydratedFlow.value }

    assertTrue(adapter.isHydratedFlow.value)
    scope.cancel()

  }
  @Test("explicit unread reset suppresses saved page and resume restore") func test1() async throws
  {

    let scope = TaskScope()
    let item = comicItem()
    let sessionStore = TestReaderSessionStore(
      isHydrated: true,
      progressByItemId: [
        item.id: ReaderProgressSnapshot(
          itemId: item.id, locatorType: LocatorType.PERCENT, percent: 0.0,
          isExplicitUnreadReset: true, syncState: SyncState.DIRTY)
      ],
      sessionByItemId: [
        item.id: ReaderSessionSnapshot(
          itemId: item.id,
          preferences: buildComicReaderPreferencesPatch(
            resumeAnchorPage: 17, resumeSegment: ComicPageSegment.Full, resumeScrollOffsetRatio: 0.6
          ))
      ])
    let adapter = ComicsReaderSessionAdapter(
      sessionStore: sessionStore,
      directionPreferencesStore: TestComicReadingDirectionPreferencesStore(isHydrated: true),
      readerModePreferencesStore: TestComicReaderModePreferencesStore(isHydrated: true),
      scope: scope)

    assertNull(adapter.loadPage(item: item))
    assertNull(adapter.loadResumeAnchorPage(item: item))
    assertNull(adapter.loadResumeSegment(item: item))
    assertNull(adapter.loadResumeScrollOffsetRatio(item: item))
    let observed = try await first(adapter.observePreferences(item: item))
    assertNull(observed?.resumeAnchorPage)
    assertNull(observed?.resumeSegment)
    assertNull(observed?.resumeScrollOffsetRatio)
    scope.cancel()

  }
  @Test("saved session resume is ignored when page progress has been cleared") func test2()
    async throws
  {

    let scope = TaskScope()
    let item = comicItem()
    let sessionStore = TestReaderSessionStore(
      isHydrated: true,
      sessionByItemId: [
        item.id: ReaderSessionSnapshot(
          itemId: item.id,
          preferences: buildComicReaderPreferencesPatch(
            resumeAnchorPage: 9, resumeSegment: ComicPageSegment.Full, resumeScrollOffsetRatio: 0.3)
        )
      ])
    let adapter = ComicsReaderSessionAdapter(
      sessionStore: sessionStore,
      directionPreferencesStore: TestComicReadingDirectionPreferencesStore(isHydrated: true),
      readerModePreferencesStore: TestComicReaderModePreferencesStore(isHydrated: true),
      scope: scope)

    assertNull(adapter.loadResumeAnchorPage(item: item))
    assertEquals(nil, adapter.savedPreferencesFlow.value[item.id]?.resumeAnchorPage)
    scope.cancel()

  }
  @Test("resume position saved with an older page is dropped once synced progress moves on")
  func test3() async throws {

    let scope = TaskScope()
    let item = comicItem()

    let sessionStore = TestReaderSessionStore(
      isHydrated: true, progressByItemId: [item.id: pageProgress(item: item, page: 30)])
    let adapter = comicsSessionAdapter(sessionStore: sessionStore, scope: scope)
    adapter.saveResumeAnchorPage(item: item, pageIndex: 9, progressPage: 10)
    adapter.saveResumeScrollOffsetRatio(item: item, ratio: 0.4)

    assertEquals(30, adapter.loadPage(item: item))
    assertNull(adapter.loadResumeAnchorPage(item: item))
    assertNull(adapter.loadResumeScrollOffsetRatio(item: item))
    assertNull((try await first(adapter.observePreferences(item: item)))?.resumeAnchorPage)
    scope.cancel()

  }
  @Test("saving the stored page again keeps its timestamp and sync state") func test4() async throws
  {

    let scope = TaskScope()
    let item = comicItem()
    var stored = pageProgress(item: item, page: 10)
    stored.updatedAtEpochMillis = 100
    let sessionStore = TestReaderSessionStore(isHydrated: true, progressByItemId: [item.id: stored])
    let adapter = comicsSessionAdapter(sessionStore: sessionStore, scope: scope)

    adapter.savePage(item: item, pageIndex: 10, pageCount: 24, isFinished: false)

    assertEquals(stored, sessionStore.getProgress(item: item))
    assertEquals(24, sessionStore.getSession(item: item)?.pageCount)

    adapter.savePage(item: item, pageIndex: 11, pageCount: 24, isFinished: false)

    assertEquals(11, sessionStore.getProgress(item: item)?.page)
    assertEquals(SyncState.DIRTY, sessionStore.getProgress(item: item)?.syncState)
    scope.cancel()

  }
  @Test func reopeningAFinishedPageKeepsCompletionUntilAnotherPageIsSaved() {
    let scope = TaskScope()
    defer { scope.cancel() }
    let item = comicItem()
    var finished = pageProgress(item: item, page: 4)
    finished.isFinished = true
    finished.updatedAtEpochMillis = 100
    let store = TestReaderSessionStore(isHydrated: true, progressByItemId: [item.id: finished])
    let adapter = comicsSessionAdapter(sessionStore: store, scope: scope)
    for flag in [false, true] {
      adapter.savePage(item: item, pageIndex: 4, pageCount: 5, isFinished: flag)
      #expect(store.getProgress(item: item) == finished)
      #expect(adapter.isFinished(item: item))
    }
    for page in [3, 4] {
      adapter.savePage(item: item, pageIndex: page, pageCount: 5, isFinished: false)
      #expect(store.getProgress(item: item)?.isFinished == false)
    }
    adapter.savePage(item: item, pageIndex: 4, pageCount: 5, isFinished: true)
    #expect(adapter.isFinished(item: item))
    #expect(store.getProgress(item: item)?.isFinished == true)
  }

  @Test("resume position saved with the current page is kept") func test5() async throws {

    let scope = TaskScope()
    let item = comicItem()
    let sessionStore = TestReaderSessionStore(
      isHydrated: true, progressByItemId: [item.id: pageProgress(item: item, page: 10)])
    let adapter = comicsSessionAdapter(sessionStore: sessionStore, scope: scope)

    adapter.saveResumeAnchorPage(item: item, pageIndex: 9, progressPage: 10)

    assertEquals(9, adapter.loadResumeAnchorPage(item: item))
    assertEquals(9, (try await first(adapter.observePreferences(item: item)))?.resumeAnchorPage)
    scope.cancel()

  }
  @Test("older sessions without the saved page keep only an anchor on the progress page")
  func test6() async throws {

    let scope = TaskScope()
    let item = comicItem()
    let legacySession: ModelStringMap<ReaderSessionSnapshot> = [
      item.id: ReaderSessionSnapshot(
        itemId: item.id, preferences: buildComicReaderPreferencesPatch(resumeAnchorPage: 12))
    ]
    let unchanged = comicsSessionAdapter(
      sessionStore: TestReaderSessionStore(
        isHydrated: true, progressByItemId: [item.id: pageProgress(item: item, page: 12)],
        sessionByItemId: legacySession), scope: scope)
    let moved = comicsSessionAdapter(
      sessionStore: TestReaderSessionStore(
        isHydrated: true, progressByItemId: [item.id: pageProgress(item: item, page: 30)],
        sessionByItemId: legacySession), scope: scope)

    assertEquals(12, unchanged.loadResumeAnchorPage(item: item))
    assertNull(moved.loadResumeAnchorPage(item: item))
    scope.cancel()

  }
  @Test("page turn style defaults to slide for saved sessions without the preference") func test7()
    async throws
  {

    let scope = TaskScope()
    let item = comicItem()
    let sessionStore = TestReaderSessionStore(
      isHydrated: true,
      progressByItemId: [
        item.id: ReaderProgressSnapshot(
          itemId: item.id, locatorType: LocatorType.PAGE, page: 1, syncState: SyncState.CLEAN)
      ],
      sessionByItemId: [
        item.id: ReaderSessionSnapshot(
          itemId: item.id,
          preferences: buildComicReaderPreferencesPatch(pageFitMode: ComicPageFitMode.FitWidth))
      ])
    let adapter = ComicsReaderSessionAdapter(
      sessionStore: sessionStore,
      directionPreferencesStore: TestComicReadingDirectionPreferencesStore(isHydrated: true),
      readerModePreferencesStore: TestComicReaderModePreferencesStore(isHydrated: true),
      scope: scope)

    assertEquals(PageTurnStyle.Slide, adapter.loadPageTurnStyle(item: item))
    assertEquals(
      PageTurnStyle.Slide, (try await first(adapter.observePreferences(item: item)))?.pageTurnStyle)
    scope.cancel()

  }
  @Test("save page turn style writes existing session preference path") func test8() async throws {

    let scope = TaskScope()
    let item = comicItem()
    let sessionStore = TestReaderSessionStore(isHydrated: true)
    let adapter = ComicsReaderSessionAdapter(
      sessionStore: sessionStore,
      directionPreferencesStore: TestComicReadingDirectionPreferencesStore(isHydrated: true),
      readerModePreferencesStore: TestComicReaderModePreferencesStore(isHydrated: true),
      scope: scope)

    adapter.savePageTurnStyle(item: item, pageTurnStyle: PageTurnStyle.Curl)

    assertEquals(
      PageTurnStyle.Curl.rawValue,
      sessionStore.getSession(item: item)?.preferences[ComicsPageTurnStyleKey])
    assertEquals(PageTurnStyle.Curl, adapter.loadPageTurnStyle(item: item))
    scope.cancel()

  }
  @Test("async flush request uses adapter scope") func test9() async throws {

    let scope = TaskScope()
    let sessionStore = TestReaderSessionStore(isHydrated: true)
    let adapter = ComicsReaderSessionAdapter(
      sessionStore: sessionStore,
      directionPreferencesStore: TestComicReadingDirectionPreferencesStore(isHydrated: true),
      readerModePreferencesStore: TestComicReaderModePreferencesStore(isHydrated: true),
      scope: scope)

    adapter.requestFlushPendingWrites()
    try await eventually { sessionStore.flushPendingWritesCalls == 1 }

    assertEquals(1, sessionStore.flushPendingWritesCalls)
    scope.cancel()

  }
}
final class TestReaderSessionStore: ReaderSessionStore {
  let isHydratedFlow: CurrentValueFlow<Bool>
  let progressByItemIdFlow: CurrentValueFlow<ModelStringMap<ReaderProgressSnapshot>>
  let sessionByItemIdFlow: CurrentValueFlow<ModelStringMap<ReaderSessionSnapshot>>
  private let flushCalls = Mutex(0)
  var flushPendingWritesCalls: Int { flushCalls.withLock { $0 } }
  init(
    isHydrated: Bool, progressByItemId: ModelStringMap<ReaderProgressSnapshot> = [:],
    sessionByItemId: ModelStringMap<ReaderSessionSnapshot> = [:]
  ) {
    isHydratedFlow = .init(isHydrated)
    progressByItemIdFlow = .init(progressByItemId)
    sessionByItemIdFlow = .init(sessionByItemId)
  }
  func getProgress(item: ReadableItem) -> ReaderProgressSnapshot? {
    progressByItemIdFlow.value[item.id]
  }
  func getSession(item: ReadableItem) -> ReaderSessionSnapshot? {
    sessionByItemIdFlow.value[item.id]
  }
  func saveProgress(
    item: ReadableItem, locator: ReaderLocator, isFinished: Bool, isExplicitUnreadReset: Bool,
    syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64
  ) {
    progressByItemIdFlow.update {
      $0[item.id] = .init(
        itemId: item.id, locatorType: locator.locatorType, page: locator.page, cfi: locator.cfi,
        percent: locator.percent, isFinished: isFinished,
        isExplicitUnreadReset: isExplicitUnreadReset, syncState: syncState,
        updatedAtEpochMillis: updatedAtEpochMillis)
    }
    if let pageCount { updateSession(itemId: item.id, pageCount: pageCount, preferences: [:]) }
  }
  func replaceProgressIfCurrent(
    expected: ReaderProgressSnapshot, replacement: ReaderProgressSnapshot?
  ) async throws -> Bool { false }
  func flushPendingWrites() async throws { flushCalls.withLock { $0 += 1 } }
  func updateSession(itemId: String, pageCount: Int?, preferences: ModelStringMap<String>) {
    sessionByItemIdFlow.update { sessions in
      var current = sessions[itemId] ?? .init(itemId: itemId)
      current.pageCount = pageCount ?? current.pageCount
      for (key, value) in preferences { current.preferences[key] = value }
      sessions[itemId] = current
    }
  }
  func clearProgress(itemId: String) {}
  func clearItem(itemId: String) {}
  func restoreItem(itemId: String) {}
}
func comicItem() -> ReadableItem {
  .init(
    id: "kavita:item:comic-1", sourceType: .KAVITA, libraryId: "kavita:library:1",
    title: "One Piece", format: .CBZ)
}
func pageProgress(item: ReadableItem, page: Int) -> ReaderProgressSnapshot {
  .init(itemId: item.id, locatorType: .PAGE, page: page, syncState: .CLEAN)
}
func comicsSessionAdapter(sessionStore: TestReaderSessionStore, scope: TaskScope)
  -> ComicsReaderSessionAdapter
{
  .init(
    sessionStore: sessionStore,
    directionPreferencesStore: TestComicReadingDirectionPreferencesStore(isHydrated: true),
    readerModePreferencesStore: TestComicReaderModePreferencesStore(isHydrated: true), scope: scope)
}
final class TestComicReadingDirectionPreferencesStore: ComicReadingDirectionPreferencesStore {
  let isHydratedFlow: CurrentValueFlow<Bool>
  let preferencesFlow = CurrentValueFlow(ComicReadingDirectionPreferences())
  init(isHydrated: Bool) { isHydratedFlow = .init(isHydrated) }
  func setHydrated(_ value: Bool) { isHydratedFlow.set(value) }
  func setLibraryDirection(libraryId: String, direction: ComicReadingDirection) async throws {}
  func setSeriesDirectionOverride(seriesKey: String, direction: ComicReadingDirection?) async throws
  {}
}
final class TestComicReaderModePreferencesStore: ComicReaderModePreferencesStore {
  let isHydratedFlow: CurrentValueFlow<Bool>
  let preferencesFlow = CurrentValueFlow(ComicReaderModePreferences())
  init(isHydrated: Bool) { isHydratedFlow = .init(isHydrated) }
  func setLibraryMode(libraryId: String, mode: ComicReaderMode) async throws {}
  func setSeriesModeOverride(seriesKey: String, mode: ComicReaderMode?) async throws {}
}
func first<T>(_ sequence: ModelFlow<T>) async throws -> T {
  var iterator = sequence.makeAsyncIterator()
  return try #require(await iterator.next())
}
@MainActor func eventually(_ condition: () -> Bool) async throws {
  let deadline = ContinuousClock.now.advanced(by: .seconds(5))
  while !condition() {
    if ContinuousClock.now >= deadline {
      Issue.record("Condition did not become true")
      throw CancellationError()
    }
    try await Task.sleep(for: .milliseconds(1))
  }
}
