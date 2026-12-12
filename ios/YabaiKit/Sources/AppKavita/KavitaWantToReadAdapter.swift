import CoreModel
import DataKavita
import FeatureLists

public final class KavitaWantToReadAdapter: ServerWantToRead {
  public let sourceType = SourceType.KAVITA
  private let requests: KavitaSessionRequests
  public init(
    kavitaApiFactory: any KavitaApiFactory, kavitaCredentialStore: any KavitaCredentialStore
  ) {
    requests = KavitaSessionRequests(kavitaApiFactory, kavitaCredentialStore)
  }

  public func seriesIdOf(_ item: ReadableItem) -> String? { item.kavitaSeriesId() }

  public func add(seriesIds: ModelStringSet) async throws {
    guard let session = requests.store.sessionFlow.value else { return }
    try await requests.run(session) { api, token, _ in
      try await api.lists.addToWantToRead(accessToken: token, seriesIds: Array(seriesIds))
    }
  }

  public func remove(seriesIds: ModelStringSet) async throws {
    guard let session = requests.store.sessionFlow.value else { return }
    try await requests.run(session) { api, token, _ in
      try await api.lists.removeFromWantToRead(accessToken: token, seriesIds: Array(seriesIds))
    }
  }
}
