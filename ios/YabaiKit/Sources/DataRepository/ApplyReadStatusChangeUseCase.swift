import CoreModel

public struct ReadStatusChangeResult: Hashable, Sendable, ModelCopying {
  public var applied: Bool
  public init(applied: Bool) { self.applied = applied }
}

public struct ApplyReadStatusChangeUseCase: Sendable {
  private let progressSyncStore: any ProgressSyncStore
  private let journalRepository: (any JournalRepository)?
  public init(
    progressSyncStore: any ProgressSyncStore, journalRepository: (any JournalRepository)? = nil
  ) {
    self.progressSyncStore = progressSyncStore
    self.journalRepository = journalRepository
  }
  public func callAsFunction(item: ReadableItem, markAsRead: Bool) async throws
    -> ReadStatusChangeResult
  {
    guard let updateJournal = begin(item: item, markAsRead: markAsRead) else {
      return ReadStatusChangeResult(applied: false)
    }
    try await updateJournal()
    return ReadStatusChangeResult(applied: true)
  }

  // Save locally before the caller can suspend. Only unsupported items return nil.
  package func begin(item: ReadableItem, markAsRead: Bool) -> (@Sendable () async throws -> Void)? {
    guard item.supportsManualReadStatusAction() else { return nil }
    let now = currentEpochMillis()
    progressSyncStore.saveProgress(
      item: item, locator: ProgressSyncLocator(locatorType: .PERCENT, percent: markAsRead ? 1 : 0),
      isFinished: markAsRead, isExplicitUnreadReset: !markAsRead, syncState: .DIRTY,
      pageCount: item.pageCount, updatedAtEpochMillis: now)
    if !markAsRead { progressSyncStore.clearLocalReaderPosition(item: item) }
    guard let journalRepository else { return {} }
    let write: @Sendable () async throws -> Void = {
      if markAsRead {
        try await journalRepository.recordReaderProgress(
          input: JournalProgressInput(
            item: item, page: item.pageCount, percent: 1, pageCount: item.pageCount,
            isFinished: true, occurredAtEpochMillis: now))
      } else {
        try await journalRepository.takeBackFinishesSince(
          itemId: item.id, sinceEpochMillis: now &- (24 * 60 * 60 * 1000))
      }
    }
    return (journalRepository as? any JournalWriteOrdering)?
      .orderedJournalWrite(itemId: item.id, operation: write) ?? write
  }
}
