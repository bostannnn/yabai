import CoreModel
import DataGrimmory
import FeatureLibrary

public final class GrimmoryBookDescriptionSource: RemoteBookDescriptionSource {
  private let requests: GrimmorySessionRequests

  public init(
    grimmoryApiFactory: any GrimmoryApiFactory, grimmoryCredentialStore: any GrimmoryCredentialStore
  ) {
    requests = GrimmorySessionRequests(grimmoryApiFactory, grimmoryCredentialStore)
  }

  public func fetch(_ item: ReadableItem) async throws -> FetchedDescription? {
    guard let id = nonblank(item.remoteId), let session = requests.store.sessionFlow.value else {
      return nil
    }
    do {
      let text = try await requests.run(session) { api, token in
        try await api.getBookDescription(accessToken: token, bookId: id)
      }
      return FetchedDescription(text)
    } catch {
      if isCancellation(error) { throw CancellationError() }
      try Task.checkCancellation()
      return nil
    }
  }
}
