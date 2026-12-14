import CoreModel

public protocol RemoteJournalPusher: Sendable {
  func pushPendingJournalEntries(
    sourceType: SourceType, items: [ReadableItem], artifacts: ModelOrderedSet<RemoteSyncArtifact>
  ) async throws -> [any Error]
}

public protocol SourceRemoteJournalPusher: SourceRemoteArtifactSupport {
  func pushPendingJournalEntries(
    items: [ReadableItem], artifacts: ModelOrderedSet<RemoteSyncArtifact>
  ) async throws -> [any Error]
}

extension SourceRemoteJournalPusher {
  public var supportedArtifacts: ModelOrderedSet<RemoteSyncArtifact> { [.JOURNAL_ENTRY] }
}

public struct RemoteJournalPusherRegistry: RemoteJournalPusher {
  private let sourcePushers: [any SourceRemoteJournalPusher]
  public init(sourcePushers: [any SourceRemoteJournalPusher]) { self.sourcePushers = sourcePushers }
  public func pushPendingJournalEntries(
    sourceType: SourceType, items: [ReadableItem], artifacts: ModelOrderedSet<RemoteSyncArtifact>
  ) async throws -> [any Error] {
    try await sourcePushers.first { $0.sourceType == sourceType }?
      .pushPendingJournalEntries(items: items, artifacts: artifacts) ?? []
  }
}

public struct JournalEntrySaveUseCase: Sendable {
  private let journalRepository: any JournalRepository
  public init(journalRepository: any JournalRepository) {
    self.journalRepository = journalRepository
  }
  public func callAsFunction(item: JournalItemRef, rating: Int?, reviewText: String) async throws {
    try await journalRepository.saveJournalEntry(item: item, rating: rating, reviewText: reviewText)
  }
}
