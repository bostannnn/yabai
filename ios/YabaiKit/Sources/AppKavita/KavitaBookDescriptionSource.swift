import CoreModel
import DataKavita
import FeatureLibrary
import Foundation
import Synchronization

extension ReadableItem {
  func kavitaSeriesId() -> String? {
    guard let key = kavitaCatalogSeriesKey() else { return nil }
    guard let separator = key.range(of: "::", options: [.literal, .backwards]) else {
      return nonblank(key)
    }
    return nonblank(String(key[separator.upperBound...]))
  }
}

public final class KavitaBookDescriptionSource: RemoteBookDescriptionSource {
  private let requests: KavitaSessionRequests
  private let summariesBySeriesId = Mutex<ModelStringMap<FetchedDescription>>([:])

  public init(
    kavitaApiFactory: any KavitaApiFactory, kavitaCredentialStore: any KavitaCredentialStore
  ) {
    requests = KavitaSessionRequests(kavitaApiFactory, kavitaCredentialStore)
  }

  public func fetch(_ item: ReadableItem) async throws -> FetchedDescription? {
    guard let id = item.kavitaSeriesId() else { return nil }
    if let cached = summariesBySeriesId.withLock({ $0[id] }) { return cached }
    guard let session = requests.store.sessionFlow.value else { return nil }
    do {
      let text = try await requests.run(session) { api, token, _ in
        try await api.getSeriesSummary(accessToken: token, seriesId: id)
      }
      let fetched = FetchedDescription(text)
      summariesBySeriesId.withLock { $0[id] = fetched }
      return fetched
    } catch {
      if isCancellation(error) { throw CancellationError() }
      try Task.checkCancellation()
      return nil
    }
  }
}
