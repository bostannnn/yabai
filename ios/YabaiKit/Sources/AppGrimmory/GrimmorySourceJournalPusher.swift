import CoreModel
import DataGrimmory
import DataRepository

public final class GrimmorySourceJournalPusher: SourceRemoteJournalPusher {
  private let pusher: GrimmoryRemoteJournalPusher
  public let sourceType = SourceType.GRIMMORY
  public let supportedArtifacts: ModelOrderedSet<RemoteSyncArtifact> = [
    .JOURNAL_ENTRY, .READING_SESSION,
  ]

  public init(
    sessionClient: GrimmoryJournalSessionClientAdapter, journalRepository: any JournalRepository
  ) {
    pusher = GrimmoryRemoteJournalPusher(
      sessionClient: sessionClient, journalRepository: journalRepository)
  }

  public func pushPendingJournalEntries(
    items: [ReadableItem], artifacts: ModelOrderedSet<RemoteSyncArtifact>
  ) async throws -> [any Error] {
    try await pusher.pushPendingJournalEntries(
      items: items, pushJournalEntries: artifacts.contains(.JOURNAL_ENTRY),
      pushReadingSessions: artifacts.contains(.READING_SESSION))
  }
}
