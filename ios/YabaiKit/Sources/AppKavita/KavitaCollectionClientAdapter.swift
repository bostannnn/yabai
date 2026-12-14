import CoreModel
import DataKavita
import FeatureLists
import Foundation

public final class KavitaCollectionClientAdapter: ServerShelfClient {
  public let sourceType = SourceType.KAVITA
  public let kind = UserListKind.ServerCollection
  private let requests: KavitaSessionRequests

  public init(
    kavitaApiFactory: any KavitaApiFactory, kavitaCredentialStore: any KavitaCredentialStore
  ) {
    requests = KavitaSessionRequests(kavitaApiFactory, kavitaCredentialStore)
  }

  public func fetchShelves() async throws -> [RemoteShelfContents]? {
    guard let username = requests.store.sessionFlow.value?.username else { return nil }
    return try await requests.withLists { lists, token in
      try await lists.getCollections(accessToken: token).map { collection in
        let owned =
          collection.ownerUserName.map { caseInsensitiveCompare($0, username) == 0 }
          ?? !collection.promoted
        return RemoteShelfContents(
          shelf: RemoteShelf(
            remoteId: collection.id, name: collection.title, isPublic: collection.promoted,
            isOwned: !collection.isFromKavitaPlus && owned, itemCount: collection.itemCount),
          itemIds: nil)
      }
    }
  }

  public func fetchItems(remoteId: String) async throws -> [String] {
    try await requests.withLists { lists, token in
      try await lists.getCollectionSeries(accessToken: token, collectionId: remoteId).map {
        try seriesContainerId(
          sourceType: .KAVITA,
          seriesKey: "\(SourceType.KAVITA.remoteLibraryId($0.libraryId))::\($0.seriesId)")
      }
    }
  }

  public func renameShelf(shelf: RemoteShelf, name: String) async throws -> RemoteShelf {
    try await requests.withLists { lists, token in
      let collection = try await current(lists, token, shelf.remoteId)
      try await lists.renameCollection(accessToken: token, collection: collection, title: name)
      return shelf.copy { $0.name = name }
    }
  }

  public func deleteShelf(remoteId: String) async throws {
    try await requests.withLists {
      try await $0.deleteCollection(accessToken: $1, collectionId: remoteId)
    }
  }

  public func setOnShelf(remoteId: String, itemIds: [String], onShelf: Bool) async throws {
    if onShelf { throw KavitaError("Series go into a Kavita collection from Kavita.") }
    let ids = itemIds.compactMap { id -> String? in
      guard let separator = id.range(of: "::", options: [.literal, .backwards]),
        separator.upperBound != id.endIndex
      else { return nil }
      return String(id[separator.upperBound...])
    }
    guard !ids.isEmpty else { return }
    try await requests.withLists { lists, token in
      let collection = try await current(lists, token, remoteId)
      try await lists.removeSeriesFromCollection(
        accessToken: token, collection: collection, seriesIds: ids)
    }
  }

  public func createShelf(name: String) async throws -> RemoteShelf {
    throw KavitaError("Collections are made in Kavita.")
  }

  private func current(_ lists: any KavitaListsApi, _ token: String, _ id: String) async throws
    -> KavitaCollection
  {
    guard
      let collection = try await lists.getCollections(accessToken: token).first(where: {
        textEquals($0.id, id)
      })
    else { throw KavitaError("Kavita has no such collection now.") }
    return collection
  }
}
