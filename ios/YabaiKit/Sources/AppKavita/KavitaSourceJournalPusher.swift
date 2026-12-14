import CoreModel
import DataKavita
import DataRepository

public final class KavitaSourceJournalPusher: SourceRemoteJournalPusher {
  private let pusher: KavitaRemoteJournalPusher
  public let sourceType = SourceType.KAVITA
  public let supportedArtifacts: ModelOrderedSet<RemoteSyncArtifact> = [.JOURNAL_ENTRY]

  public init(
    sessionClient: KavitaJournalSessionClientAdapter, journalRepository: any JournalRepository
  ) {
    pusher = KavitaRemoteJournalPusher(
      sessionClient: sessionClient, journalRepository: journalRepository)
  }

  public func pushPendingJournalEntries(
    items: [ReadableItem], artifacts: ModelOrderedSet<RemoteSyncArtifact>
  ) async throws -> [any Error] {
    try await pusher.pushPendingJournalEntries(
      items: items, pushJournalEntries: artifacts.contains(.JOURNAL_ENTRY))
  }
}
