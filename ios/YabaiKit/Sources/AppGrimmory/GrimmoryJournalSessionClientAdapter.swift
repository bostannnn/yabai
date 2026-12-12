import CoreModel
import DataGrimmory

public final class GrimmoryJournalSessionClientAdapter: GrimmoryJournalSessionClient {
  private let requests: GrimmorySessionRequests

  public init(
    grimmoryApiFactory: any GrimmoryApiFactory, grimmoryCredentialStore: any GrimmoryCredentialStore
  ) {
    requests = GrimmorySessionRequests(grimmoryApiFactory, grimmoryCredentialStore)
  }

  public func pushDirtyJournalEntries(
    items: [ReadableItem], journalRepository: any JournalRepository, pushJournalEntries: Bool,
    pushReadingSessions: Bool
  ) async throws -> [any Error] {
    guard let session = requests.store.sessionFlow.value else { return [] }
    let batch = items.forActiveGrimmoryServer(session)
    guard !batch.isEmpty else { return [] }
    return try await requests.run(session) { api, token in
      try await pushDirtyGrimmoryJournalEntries(
        api: api, accessToken: token, entries: batch, journalRepository: journalRepository,
        pushJournalEntries: pushJournalEntries, pushReadingSessions: pushReadingSessions)
    }
  }
}
