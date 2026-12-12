import CoreModel
import DataGrimmory
import FeatureLists
import Foundation

public final class GrimmoryMagicShelfClientAdapter: ServerShelfClient {
  private let requests: GrimmorySessionRequests
  public let sourceType = SourceType.GRIMMORY
  public let kind = UserListKind.ServerMagicShelf

  public init(
    grimmoryApiFactory: any GrimmoryApiFactory, grimmoryCredentialStore: any GrimmoryCredentialStore
  ) {
    requests = GrimmorySessionRequests(grimmoryApiFactory, grimmoryCredentialStore)
  }

  public func fetchShelves() async throws -> [RemoteShelfContents]? {
    guard requests.store.sessionFlow.value != nil else { return nil }
    return try await withGrimmory { [self] api, token in
      let all = try await api.magicShelves.getMagicShelves(accessToken: token)
      let needsNames = all.contains {
        $0.filterJson.range(of: "\"shelf\"", options: .literal) != nil
      }
      let names = needsNames ? try await shelfNamesById(api, token) : [:]
      var result: [RemoteShelfContents] = []
      for shelf in all {
        guard let id = shelf.id else { continue }
        let rules = grimmoryFilterJsonToListRules(json: shelf.filterJson) { names[$0] }
        let books = try await api.magicShelves.getMagicShelfBookIds(accessToken: token, shelfId: id)
        result.append(
          .init(
            shelf: shelf.toRemote(rules), itemIds: books.map { sourceType.remoteItemId(String($0)) }
          ))
      }
      return result
    }
  }

  public func fetchItems(remoteId: String) async throws -> [String] {
    try await withGrimmory { [self] api, token in
      try await api.magicShelves.getMagicShelfBookIds(
        accessToken: token, shelfId: shelfId(remoteId)
      )
      .map { sourceType.remoteItemId(String($0)) }
    }
  }

  public func createRuled(name: String, rules: ListRules) async throws -> RemoteShelf {
    try await withGrimmory { [self] api, token in
      let dto = try await GrimmoryMagicShelfDto(
        name: name, filterJson: filterJson(api, token, rules))
      return try await api.magicShelves.saveMagicShelf(accessToken: token, shelf: dto).toRemote(
        rules)
    }
  }

  public func updateRuled(shelf: RemoteShelf, name: String, rules: ListRules) async throws
    -> RemoteShelf
  {
    try await withGrimmory { [self] api, token in
      let filter = try await filterJson(api, token, rules)
      let dto = try GrimmoryMagicShelfDto(
        id: shelfId(shelf.remoteId), name: name, icon: shelf.icon,
        iconType: shelf.iconType, filterJson: filter, isPublic: shelf.isPublic)
      return try await api.magicShelves.saveMagicShelf(accessToken: token, shelf: dto).toRemote(
        rules)
    }
  }

  public func renameShelf(shelf: RemoteShelf, name: String) async throws -> RemoteShelf {
    try await withGrimmory { api, token in
      let all = try await api.magicShelves.getMagicShelves(accessToken: token)
      guard
        var current = all.first(where: {
          $0.id.map { textEquals(String($0), shelf.remoteId) } == true
        })
      else {
        throw GrimmoryError("Grimmory has no magic shelf “\(shelf.name)” now.")
      }
      current.name = name
      return try await api.magicShelves.saveMagicShelf(accessToken: token, shelf: current)
        .toRemote(nil).copy { $0.rules = shelf.rules }
    }
  }

  public func deleteShelf(remoteId: String) async throws {
    try await withGrimmory { api, token in
      try await api.magicShelves.deleteMagicShelf(accessToken: token, shelfId: shelfId(remoteId))
    }
  }

  public func createShelf(name: String) async throws -> RemoteShelf {
    throw GrimmoryError("A magic shelf is made from rules.")
  }

  public func setOnShelf(remoteId: String, itemIds: [String], onShelf: Bool) async throws {
    throw GrimmoryError("A magic shelf picks its own books.")
  }

  private func filterJson(_ api: any GrimmoryApi, _ token: String, _ rules: ListRules) async throws
    -> String
  {
    var ids = ModelStringMap<String>()
    if rules.allRules.contains(where: { $0.field == .Shelf }) {
      for (id, name) in try await shelfNamesById(api, token) { ids[rootLower(name)] = id }
    }
    do { return try rules.toGrimmoryFilterJson { ids[rootLower($0)] } } catch let refused
      as GrimmoryArgumentError
    { throw GrimmoryError(refused.message) }
  }

  private func shelfNamesById(_ api: any GrimmoryApi, _ token: String) async throws
    -> ModelStringMap<String>
  {
    try await ModelStringMap(api.shelves.getShelves(accessToken: token).map { ($0.id, $0.name) })
  }

  private func withGrimmory<T: Sendable>(
    _ block: @Sendable (any GrimmoryApi, String) async throws -> T
  ) async throws -> T {
    guard let session = requests.store.sessionFlow.value else {
      throw GrimmoryError("Grimmory is not connected.")
    }
    return try await requests.run(session, block)
  }
}

private func shelfId(_ value: String) throws -> Int64 {
  guard let id = grimmoryLongOrNull(value) else {
    throw GrimmoryArgumentError("For input string: \"\(value)\"")
  }
  return id
}

extension GrimmoryMagicShelfDto {
  fileprivate func toRemote(_ rules: ListRules?) -> RemoteShelf {
    RemoteShelf(
      remoteId: id.map(String.init) ?? "", name: name, icon: icon, iconType: iconType,
      isPublic: isPublic, isOwned: true, rules: rules?.encode())
  }
}
