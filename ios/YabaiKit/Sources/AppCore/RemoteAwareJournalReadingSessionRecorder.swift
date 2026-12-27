import CoreModel

public struct RemoteAwareJournalReadingSessionRecorder: JournalReadingSessionRecorder, JournalWriteOrdering {
  private let delegate: any JournalReadingSessionRecorder
  public init(delegate: any JournalReadingSessionRecorder) { self.delegate = delegate }
  package func trackJournalSession(itemId: String) -> @Sendable () -> Bool {
    guard let ordered = delegate as? any JournalWriteOrdering else { return { true } }
    return ordered.trackJournalSession(itemId: itemId)
  }
  package func orderedJournalWrite(
    itemId: String, operation: @escaping @Sendable () async throws -> Void
  ) -> @Sendable () async throws -> Void {
    (delegate as? any JournalWriteOrdering)?.orderedJournalWrite(itemId: itemId, operation: operation)
      ?? operation
  }
  public func recordReadingSession(input: JournalReadingSessionInput) async throws {
    var recorded = input
    recorded.syncState = input.syncState ?? input.remoteReadingSessionSyncState()
    try await delegate.recordReadingSession(input: recorded)
  }
}

extension JournalReadingSessionInput {
  fileprivate func remoteReadingSessionSyncState() -> SyncState {
    item.sourceType.profile.remoteReadingSessionSyncState
  }
}
