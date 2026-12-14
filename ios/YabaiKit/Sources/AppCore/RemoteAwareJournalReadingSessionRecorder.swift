import CoreModel

public struct RemoteAwareJournalReadingSessionRecorder: JournalReadingSessionRecorder {
  private let delegate: any JournalReadingSessionRecorder
  public init(delegate: any JournalReadingSessionRecorder) { self.delegate = delegate }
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
