import CoreModel
import Testing

@testable import AppCore

struct RemoteAwareJournalReadingSessionRecorderTest {
  // The download/connectivity fakes configured unused constructor arguments and are omitted.
  @Test("marks grimmory reading sessions dirty for server upload")
  func marksGrimmoryReadingSessionsDirtyForServerUpload() async throws {
    let recorder = RecordingReadingSessions()
    try await RemoteAwareJournalReadingSessionRecorder(delegate: recorder).recordReadingSession(
      input: readerJournalInput(source: .GRIMMORY))
    #expect(try persistenceSingle(recorder.inputs.withLock { $0 }).syncState == .DIRTY)
  }
  @Test("keeps kavita reading sessions clean because server reading-time upload is unsupported")
  func keepsKavitaReadingSessionsCleanBecauseServerReadingTimeUploadIsUnsupported() async throws {
    let recorder = RecordingReadingSessions()
    try await RemoteAwareJournalReadingSessionRecorder(delegate: recorder).recordReadingSession(
      input: readerJournalInput(source: .KAVITA))
    #expect(try persistenceSingle(recorder.inputs.withLock { $0 }).syncState == .CLEAN)
  }
  @Test("keeps non downloaded kavita reading sessions clean")
  func keepsNonDownloadedKavitaReadingSessionsClean() async throws {
    let recorder = RecordingReadingSessions()
    try await RemoteAwareJournalReadingSessionRecorder(delegate: recorder).recordReadingSession(
      input: readerJournalInput(source: .KAVITA))
    #expect(try persistenceSingle(recorder.inputs.withLock { $0 }).syncState == .CLEAN)
  }
}
func readerJournalInput(source: SourceType) -> JournalReadingSessionInput {
  JournalReadingSessionInput(
    item: persistenceItem("\(source.rawValue.lowercased()):item:1", source: source),
    startedAtEpochMillis: 1000, endedAtEpochMillis: 61000, fromPage: 1, toPage: 3,
    pageCount: 20, fromPercent: 0.05, toPercent: 0.15)
}
