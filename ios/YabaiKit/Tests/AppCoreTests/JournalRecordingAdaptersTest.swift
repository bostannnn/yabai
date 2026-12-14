import CoreCommon
import CoreModel
import FeatureReaderComics
import FeatureReaderCore
import Testing

@testable import AppCore

private let journalComic = persistenceItem("local:comic", source: .LOCAL)
private let journalPdf = persistenceItem("local:pdf", source: .LOCAL, format: .PDF, kind: .BOOK)
struct JournalRecordingAdaptersTest {
  // Every runTest/advanceUntilIdle uses a test-owned TaskScope drained before assertions.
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
