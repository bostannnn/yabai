import CoreModel
import DataKavita

public final class KavitaJournalSessionClientAdapter: KavitaJournalSessionClient {
  private let requests: KavitaSessionRequests

  public init(
    kavitaApiFactory: any KavitaApiFactory, kavitaCredentialStore: any KavitaCredentialStore
  ) {
    requests = KavitaSessionRequests(kavitaApiFactory, kavitaCredentialStore)
  }

  public func pushDirtyJournalEntries(
    items: [ReadableItem], journalRepository: any JournalRepository, pushJournalEntries: Bool
  ) async throws -> [any Error] {
    guard let session = requests.store.sessionFlow.value else { return [] }
    return try await requests.run(session) { api, token, _ in
      try await pushDirtyKavitaJournalEntries(
        api: api, accessToken: token, entries: items, journalRepository: journalRepository,
        itemsAreWholeCatalog: false, pushJournalEntries: pushJournalEntries)
    }
  }
}
