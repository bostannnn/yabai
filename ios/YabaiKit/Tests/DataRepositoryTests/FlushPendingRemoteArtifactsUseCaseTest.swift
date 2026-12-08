import CoreModel
import DataRepository
import Testing

struct FlushPendingRemoteArtifactsUseCaseTest {
  @Test("pushes journal artifacts after data-specific progress failure")
  func pushesJournalArtifactsAfterDataSpecificProgressFailure() async throws {
    let item = artifactItem()
    let journal = RecordingRemoteJournalPusher()
    let useCase = flushUseCase(
      RecordingSourceSync(
        sourceType: .GRIMMORY,
        failures: [
          SourceProgressSyncFailure(
            sourceType: .GRIMMORY, throwable: TestError("Progress rejected"))
        ]),
      journal, [RecordingSourceJournalPusher(sourceType: .GRIMMORY)])
    let failures = try await useCase(request: RemoteArtifactFlushRequest(items: [item]))
    #expect(failures.count == 1)
    #expect((failures.first?.throwable as? TestError)?.message == "Progress rejected")
    #expect(
      journal.calls.value == [
        JournalPushCall(
          source: .GRIMMORY, ids: [item.id], artifacts: [.JOURNAL_ENTRY, .READING_SESSION])
      ])
  }
  @Test("skips journal artifacts for source after source-level progress failure")
  func skipsJournalArtifactsForSourceAfterSourceLevelProgressFailure() async throws {
    let item = artifactItem()
    let journal = RecordingRemoteJournalPusher()
    let useCase = flushUseCase(
      RecordingSourceSync(
        sourceType: .GRIMMORY,
        failures: [
          SourceProgressSyncFailure(
            sourceType: .GRIMMORY, throwable: TestError("Source unavailable"),
            blocksDependentArtifacts: true)
        ]),
      journal, [RecordingSourceJournalPusher(sourceType: .GRIMMORY)])
    let failures = try await useCase(request: RemoteArtifactFlushRequest(items: [item]))
    #expect(failures.count == 1)
    #expect((failures.first?.throwable as? TestError)?.message == "Source unavailable")
    #expect(journal.calls.value.isEmpty)
  }
  @Test("forwards requested journal artifact set to pusher")
  func forwardsRequestedJournalArtifactSetToPusher() async throws {
    let item = artifactItem()
    let journal = RecordingRemoteJournalPusher()
    let useCase = flushUseCase(
      RecordingSourceSync(sourceType: .GRIMMORY), journal,
      [RecordingSourceJournalPusher(sourceType: .GRIMMORY)])
    _ = try await useCase(
      request: RemoteArtifactFlushRequest(items: [item], artifacts: [.JOURNAL_ENTRY]))
    #expect(
      journal.calls.value == [
        JournalPushCall(source: .GRIMMORY, ids: [item.id], artifacts: [.JOURNAL_ENTRY])
      ])
  }
  @Test("rethrows journal cancellation")
  func rethrowsJournalCancellation() async throws {
    let useCase = flushUseCase(
      RecordingSourceSync(sourceType: .GRIMMORY),
      RecordingRemoteJournalPusher(error: CancellationError()),
      [RecordingSourceJournalPusher(sourceType: .GRIMMORY)])
    await #expect(throws: CancellationError.self) {
      try await useCase(request: RemoteArtifactFlushRequest(items: [artifactItem()]))
    }
  }
}
