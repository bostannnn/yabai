import CoreCommon
import CoreModel
import FeatureReaderComics
import FeatureReaderCore
import Foundation
import FeatureReaderPreferences
import Testing

@testable import AppCore

private let journalComic = persistenceItem("local:comic", source: .LOCAL)
private let journalPdf = persistenceItem("local:pdf", source: .LOCAL, format: .PDF, kind: .BOOK)
struct JournalRecordingAdaptersTest {
  // Every runTest/advanceUntilIdle uses a test-owned TaskScope drained before assertions.
  @Test func finishingASavedLastPageRecordsOnceEvenAfterReopeningAndSettlingAgain() async throws {
    let h = try ReaderPersistenceHarness()
    let scope = TaskScope()
    defer { scope.cancel(); h.scope.cancel() }
    try await h.store.hydrate()
    let delegate = ComicsReaderSessionAdapter(sessionStore: h.store, directionPreferencesStore: TestDirectionPreferences(),
      readerModePreferencesStore: TestModePreferences(), scope: scope)
    delegate.savePage(item: journalComic, pageIndex: 9, pageCount: 10, isFinished: false)
    let recorder = RecordingJournalEvents()
    let store = JournalRecordingComicReaderProgressStore(
      delegate: delegate, journalEventRecorder: recorder, scope: h.scope)
    for flag in [false, true, false, true] {
      store.savePage(item: journalComic, pageIndex: 9, pageCount: 10, isFinished: flag)
    }
    try await h.drain()
    let input = try persistenceSingle(recorder.inputs.withLock { $0 })
    #expect(input.isFinished && input.page == 10)
  }

  @MainActor @Test func tallLastPageStaysFinishedAcrossLeaveAndReopen() async throws {
    let h = try ReaderPersistenceHarness()
    let scope = TaskScope()
    defer { scope.cancel(); h.scope.cancel() }
    try await h.store.hydrate()
    let mode = TestModePreferences()
    try await mode.setLibraryMode(libraryId: journalComic.libraryId, mode: .verticalScroll)
    let recorder = RecordingJournalEvents()
    var completions = 0
    for reopening in [false, true] {
      let adapter = ComicsReaderSessionAdapter(sessionStore: h.store, directionPreferencesStore: TestDirectionPreferences(),
        readerModePreferencesStore: mode, scope: scope)
      if !reopening { adapter.savePage(item: journalComic, pageIndex: 9, pageCount: 10, isFinished: false) }
      let journal = JournalRecordingComicReaderProgressStore(
        delegate: adapter, journalEventRecorder: recorder, scope: h.scope)
      let screen = ComicsReaderScreenState(item: journalComic, pageSource: OwnerPages(), progressStore: journal,
        preferencesStore: adapter, scope: scope, onBack: {}, onCompletion: {
          #expect(journal.isFinished(item: journalComic))
          #expect(adapter.loadResumeScrollOffsetRatio(item: journalComic) == ContinuousStripEndOffsetRatio)
          completions += 1
        })
      try screen.installPages()
      let stores = Task { try await screen.observeStores() }
      defer { stores.cancel() }
      try await pendingUntil { screen.canPersist }
      let reader = try #require(screen.reader)
      #expect(reader.currentPage == 9 && reader.readerMode == .verticalScroll)
      #expect(screen.finished == reopening)
      let strip = ComicsContinuousSurfaceState(reader: reader, pageCount: 10, clock: screen.clock)
      try strip.updateGeometry(.init(offset: 9000, contentHeight: 11000, viewportHeight: 800))
      try strip.updateFrames([9: CGRect(x: 0, y: 0, width: 400, height: 2000)])
      if !reopening { screen.navigatePastEnd() }
      try reader.onContinuousPositionSettled(pageIndex: 9, offsetRatio: 0.3)
      screen.leave(.Close)
      try await h.store.flushPendingWrites()
      #expect(journal.isFinished(item: journalComic))
    }
    try await h.drain()
    #expect(completions == 1)
    let finish = try persistenceSingle(recorder.inputs.withLock { $0 })
    #expect(finish.isFinished && finish.page == 10)
  }

  @Test("comic save at restored page does not record journal progress")
  func comicSaveAtRestoredPageDoesNotRecordJournalProgress() async throws {
    let delegate = RecordingComicProgress(item: journalComic, page: 5)
    let recorder = RecordingJournalEvents()
    let scope = TaskScope()
    let store = JournalRecordingComicReaderProgressStore(
      delegate: delegate, journalEventRecorder: recorder, scope: scope)
    store.savePage(item: journalComic, pageIndex: 5, pageCount: 10, isFinished: false)
    try await drainReaderScope(scope)
    #expect(recorder.inputs.withLock { $0.isEmpty })
    #expect(delegate.loadPage(item: journalComic) == 5)
  }
  @Test("comic forward page save records journal progress")
  func comicForwardPageSaveRecordsJournalProgress() async throws {
    let delegate = RecordingComicProgress(item: journalComic, page: 5)
    let recorder = RecordingJournalEvents()
    let scope = TaskScope()
    let store = JournalRecordingComicReaderProgressStore(
      delegate: delegate, journalEventRecorder: recorder, scope: scope)
    store.savePage(item: journalComic, pageIndex: 8, pageCount: 10, isFinished: false)
    try await drainReaderScope(scope)
    let input = try persistenceSingle(recorder.inputs.withLock { $0 })
    #expect(input.page == 9)
    #expect(input.percent == 0.9)
  }
  @Test("comic backward page save records journal progress with the reader visit")
  func comicBackwardPageSaveRecordsJournalProgressWithTheReaderVisit() async throws {
    let delegate = RecordingComicProgress(item: journalComic, page: 9)
    let recorder = RecordingJournalEvents()
    let scope = TaskScope()
    let store = JournalRecordingComicReaderProgressStore(
      delegate: delegate, journalEventRecorder: recorder,
      visitStartedAt: { $0 == journalComic.id ? 500 : nil }, scope: scope)
    store.savePage(item: journalComic, pageIndex: 2, pageCount: 10, isFinished: false)
    try await drainReaderScope(scope)
    let input = try persistenceSingle(recorder.inputs.withLock { $0 })
    #expect(input.page == 3)
    #expect(!input.isFinished)
    #expect(input.visitStartedAtEpochMillis == 500)
  }
  @Test("session saves carry the reader visit")
  func sessionSavesCarryTheReaderVisit() async throws {
    let h = try ReaderPersistenceHarness()
    let recorder = RecordingJournalEvents()
    let store = JournalRecordingReaderSessionStore(
      delegate: h.store, journalEventRecorder: recorder,
      visitStartedAt: { $0 == journalPdf.id ? 700 : nil }, scope: h.scope)
    store.saveProgress(
      item: journalPdf, locator: ReaderLocator(locatorType: .PAGE, page: 3, percent: 0.4),
      pageCount: 10)
    try await h.drain()
    #expect(try persistenceSingle(recorder.inputs.withLock { $0 }).visitStartedAtEpochMillis == 700)
  }
  @Test("comic first automatic page save does not record journal progress")
  func comicFirstAutomaticPageSaveDoesNotRecordJournalProgress() async throws {
    let delegate = RecordingComicProgress(item: journalComic, page: nil)
    let recorder = RecordingJournalEvents()
    let scope = TaskScope()
    let store = JournalRecordingComicReaderProgressStore(
      delegate: delegate, journalEventRecorder: recorder, scope: scope)
    store.savePage(item: journalComic, pageIndex: 0, pageCount: 10, isFinished: false)
    try await drainReaderScope(scope)
    #expect(recorder.inputs.withLock { $0.isEmpty })
    #expect(delegate.loadPage(item: journalComic) == 0)
  }
  @Test("page locator session saves record one based journal page")
  func pageLocatorSessionSavesRecordOneBasedJournalPage() async throws {
    let h = try ReaderPersistenceHarness()
    let recorder = RecordingJournalEvents()
    let store = JournalRecordingReaderSessionStore(
      delegate: h.store, journalEventRecorder: recorder, scope: h.scope)
    store.saveProgress(
      item: journalPdf, locator: ReaderLocator(locatorType: .PAGE, page: 0, percent: 0.1),
      pageCount: 10)
    try await h.drain()
    let input = try persistenceSingle(recorder.inputs.withLock { $0 })
    #expect(input.page == 1)
    #expect(input.percent == 0.1)
  }
}
