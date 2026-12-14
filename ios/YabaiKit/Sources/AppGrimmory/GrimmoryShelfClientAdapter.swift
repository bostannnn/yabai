import CoreModel
import DataGrimmory
import FeatureLists

public final class GrimmoryShelfClientAdapter: ServerShelfClient {
  private let requests: GrimmorySessionRequests
  public let sourceType = SourceType.GRIMMORY

  public init(
    grimmoryApiFactory: any GrimmoryApiFactory, grimmoryCredentialStore: any GrimmoryCredentialStore
  ) {
    requests = GrimmorySessionRequests(grimmoryApiFactory, grimmoryCredentialStore)
  }

  public func fetchShelves() async throws -> [RemoteShelfContents]? {
    guard requests.store.sessionFlow.value != nil else { return nil }
    return try await withShelves { [self] shelves, token in
      let all = try await shelves.getShelves(accessToken: token)
      let userId =
        all.contains(where: \.isPublic)
        ? try await shelves.getCurrentUserId(accessToken: token) : nil
      var result: [RemoteShelfContents] = []
      for shelf in all {
        let owned =
          !shelf.isPublic
          || (userId != nil && userId.map(textKey) == shelf.ownerUserId.map(textKey))
        let books = try await shelves.getShelfBookIds(accessToken: token, shelfId: shelf.id)
        result.append(
          .init(
            shelf: shelf.toRemote(isOwned: owned),
            itemIds: books.map { sourceType.remoteItemId($0) }))
      }
      return result
    }
  }

  public func fetchItems(remoteId: String) async throws -> [String] {
    try await withShelves { [self] shelves, token in
      try await shelves.getShelfBookIds(accessToken: token, shelfId: remoteId).map {
        sourceType.remoteItemId($0)
      }
    }
  }

  public func createShelf(name: String) async throws -> RemoteShelf {
    try await withShelves { shelves, token in
      try await shelves.createShelf(accessToken: token, name: name).toRemote(isOwned: true)
    }
  }

  public func renameShelf(shelf: RemoteShelf, name: String) async throws -> RemoteShelf {
    try await withShelves { shelves, token in
      try await shelves.renameShelf(accessToken: token, shelf: shelf.toGrimmory(), name: name)
        .toRemote(isOwned: shelf.isOwned)
    }
  }

  public func deleteShelf(remoteId: String) async throws {
    try await withShelves { shelves, token in
      try await shelves.deleteShelf(accessToken: token, shelfId: remoteId)
    }
  }

  public func setOnShelf(remoteId: String, itemIds: [String], onShelf: Bool) async throws {
    let prefix = sourceType.remoteItemId("")
    let ids = itemIds.compactMap { id -> String? in
      guard literalPrefix(id, prefix) else { return nil }
      return String(decoding: id.utf16.dropFirst(prefix.utf16.count), as: UTF16.self)
    }
    guard !ids.isEmpty else { return }
    try await withShelves { shelves, token in
      try await shelves.setBookShelves(
        accessToken: token, bookIds: ids,
        assignShelfIds: onShelf ? [remoteId] : [], unassignShelfIds: onShelf ? [] : [remoteId])
    }
  }

  private func withShelves<T: Sendable>(
    _ block: @Sendable (any GrimmoryShelvesApi, String) async throws -> T
  ) async throws -> T {
    try await requests.withLists { api, token in try await block(api.shelves, token) }
  }
}

extension GrimmorySessionRequests {
  /// Kotlin's shelf adapters fail with `IllegalStateException` ("not connected", a server refusal), whose message the
  /// list toast shows; Swift's `GrimmoryError` is that exception, so it becomes `ListsError.illegalState` here.
  /// Transport errors and cancellation pass through unchanged.
  func withLists<T: Sendable>(_ block: @Sendable (any GrimmoryApi, String) async throws -> T)
    async throws -> T
  {
    guard let session = store.sessionFlow.value else {
      throw ListsError.illegalState("Grimmory is not connected.")
    }
    do {
      return try await run(session, block)
    } catch let error as GrimmoryError {
      try Task.checkCancellation()
      throw ListsError.illegalState(error.message)
    }
  }
}

extension GrimmoryShelf {
  fileprivate func toRemote(isOwned: Bool) -> RemoteShelf {
    RemoteShelf(
      remoteId: id, name: name, icon: icon, iconType: iconType, isPublic: isPublic,
      isOwned: isOwned, sortField: sortField, itemCount: bookCount)
  }
}
extension RemoteShelf {
  fileprivate func toGrimmory() -> GrimmoryShelf {
    GrimmoryShelf(
      id: remoteId, name: name, icon: icon, iconType: iconType, sortField: sortField,
      isPublic: isPublic, bookCount: itemCount)
  }
}
