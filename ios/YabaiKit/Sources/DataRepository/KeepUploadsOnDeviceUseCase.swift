import CoreModel

public struct KeepUploadsOnDeviceUseCase: Sendable {
  private let progressSyncStore: any ProgressSyncStore
  private let journalRepository: any JournalRepository
  public init(progressSyncStore: any ProgressSyncStore, journalRepository: any JournalRepository) {
    self.progressSyncStore = progressSyncStore
    self.journalRepository = journalRepository
  }
  public func callAsFunction(itemIds: ModelStringSet) async throws {
    if itemIds.isEmpty { return }
    for progress in progressSyncStore.currentProgressByItemId().values
    where itemIds.contains(progress.itemId)
      && (progress.syncState == .DIRTY || progress.syncState == .FAILED)
    {
      _ = try await progressSyncStore.replaceProgressIfCurrent(
        expected: progress, replacement: progress.copy { $0.syncState = .CLEAN })
    }
    for source in SourceType.allCases where source != .LOCAL {
      for entry in try await journalRepository.getDirtyJournalEntriesForSource(sourceType: source)
      where itemIds.contains(entry.itemId) {
        try await journalRepository.markJournalEntrySyncState(
          itemId: entry.itemId, syncState: .LOCAL_ONLY)
      }
      for session in try await journalRepository.getDirtyReadingSessionsForSource(
        sourceType: source)
      where itemIds.contains(session.itemId) {
        try await journalRepository.markReadingSessionSyncState(
          sessionId: session.id, syncState: .LOCAL_ONLY)
      }
    }
  }
}
