import CoreModel
import CoreNetwork
// Port of KavitaCollectionsApi.kt.
import Foundation

public struct KavitaCollection: Hashable, Sendable, ModelCopying {
  public var `id`: String
  public var `title`: String
  public var `summary`: String?
  public var `promoted`: Bool
  public var `coverImageLocked`: Bool
  public var `itemCount`: Int
  public var `ownerUserName`: String?
  public var `isFromKavitaPlus`: Bool
  public init(
    id: String, title: String, summary: String? = nil, promoted: Bool = false,
    coverImageLocked: Bool = false, itemCount: Int = 0, ownerUserName: String? = nil,
    isFromKavitaPlus: Bool = false
  ) {
    self.`id` = `id`
    self.`title` = `title`
    self.`summary` = `summary`
    self.`promoted` = `promoted`
    self.`coverImageLocked` = `coverImageLocked`
    self.`itemCount` = `itemCount`
    self.`ownerUserName` = `ownerUserName`
    self.`isFromKavitaPlus` = `isFromKavitaPlus`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`id`) == textKey(rhs.`id`)
      && textKey(lhs.`title`) == textKey(rhs.`title`)
      && lhs.`summary`.map(textKey) == rhs.`summary`.map(textKey)
      && lhs.`promoted` == rhs.`promoted`
      && lhs.`coverImageLocked` == rhs.`coverImageLocked`
      && lhs.`itemCount` == rhs.`itemCount`
      && lhs.`ownerUserName`.map(textKey) == rhs.`ownerUserName`.map(textKey)
      && lhs.`isFromKavitaPlus` == rhs.`isFromKavitaPlus`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.`id`))
    hasher.combine(textKey(self.`title`))
    hasher.combine(self.`summary`.map(textKey))
    hasher.combine(self.`promoted`)
    hasher.combine(self.`coverImageLocked`)
    hasher.combine(self.`itemCount`)
    hasher.combine(self.`ownerUserName`.map(textKey))
    hasher.combine(self.`isFromKavitaPlus`)
  }
}

public struct KavitaCollectionSeries: Hashable, Sendable, ModelCopying {
  public var `seriesId`: String
  public var `libraryId`: String
  public init(seriesId: String, libraryId: String) {
    self.`seriesId` = `seriesId`
    self.`libraryId` = `libraryId`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`seriesId`) == textKey(rhs.`seriesId`)
      && textKey(lhs.`libraryId`) == textKey(rhs.`libraryId`)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.`seriesId`))
    hasher.combine(textKey(self.`libraryId`))
  }
}

public struct KavitaUserCollectionDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `id`: Int?
  public var `title`: String?
  public var `summary`: String?
  public var `promoted`: Bool?
  public var `coverImageLocked`: Bool?
  public var `itemCount`: Int?
  public var `owner`: String?
  public var `source`: KavitaJsonPrimitive?
  public init(
    id: Int? = nil, title: String? = nil, summary: String? = nil, promoted: Bool? = nil,
    coverImageLocked: Bool? = nil, itemCount: Int? = nil, owner: String? = nil,
    source: KavitaJsonPrimitive? = nil
  ) {
    self.`id` = `id`
    self.`title` = `title`
    self.`summary` = `summary`
    self.`promoted` = `promoted`
    self.`coverImageLocked` = `coverImageLocked`
    self.`itemCount` = `itemCount`
    self.`owner` = `owner`
    self.`source` = `source`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("id", try `id`.map { try $0.kavitaWireJSON() }),
      ("title", try `title`.map { try $0.kavitaWireJSON() }),
      ("summary", try `summary`.map { try $0.kavitaWireJSON() }),
      ("promoted", try `promoted`.map { try $0.kavitaWireJSON() }),
      ("coverImageLocked", try `coverImageLocked`.map { try $0.kavitaWireJSON() }),
      ("itemCount", try `itemCount`.map { try $0.kavitaWireJSON() }),
      ("owner", try `owner`.map { try $0.kavitaWireJSON() }),
      ("source", try `source`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id`
      && lhs.`title`.map(textKey) == rhs.`title`.map(textKey)
      && lhs.`summary`.map(textKey) == rhs.`summary`.map(textKey)
      && lhs.`promoted` == rhs.`promoted`
      && lhs.`coverImageLocked` == rhs.`coverImageLocked`
      && lhs.`itemCount` == rhs.`itemCount`
      && lhs.`owner`.map(textKey) == rhs.`owner`.map(textKey)
      && lhs.`source` == rhs.`source`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`id`)
    hasher.combine(self.`title`.map(textKey))
    hasher.combine(self.`summary`.map(textKey))
    hasher.combine(self.`promoted`)
    hasher.combine(self.`coverImageLocked`)
    hasher.combine(self.`itemCount`)
    hasher.combine(self.`owner`.map(textKey))
    hasher.combine(self.`source`)
  }
}

public struct KavitaCollectionUpdateDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue
{
  public var `id`: Int
  public var `title`: String
  public var `summary`: String
  public var `coverImageLocked`: Bool
  public var `promoted`: Bool
  public init(id: Int, title: String, summary: String, coverImageLocked: Bool, promoted: Bool) {
    self.`id` = `id`
    self.`title` = `title`
    self.`summary` = `summary`
    self.`coverImageLocked` = `coverImageLocked`
    self.`promoted` = `promoted`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("id", try `id`.kavitaWireJSON()),
      ("title", try `title`.kavitaWireJSON()),
      ("summary", try `summary`.kavitaWireJSON()),
      ("coverImageLocked", try `coverImageLocked`.kavitaWireJSON()),
      ("promoted", try `promoted`.kavitaWireJSON()),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id`
      && textKey(lhs.`title`) == textKey(rhs.`title`)
      && textKey(lhs.`summary`) == textKey(rhs.`summary`)
      && lhs.`coverImageLocked` == rhs.`coverImageLocked`
      && lhs.`promoted` == rhs.`promoted`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`id`)
    hasher.combine(textKey(self.`title`))
    hasher.combine(textKey(self.`summary`))
    hasher.combine(self.`coverImageLocked`)
    hasher.combine(self.`promoted`)
  }
}

public struct KavitaCollectionSeriesUpdateDto: Hashable, Sendable, ModelCopying, Codable,
  KavitaWireValue
{
  public var `tag`: KavitaCollectionUpdateDto
  public var `seriesIdsToRemove`: [Int]
  public init(tag: KavitaCollectionUpdateDto, seriesIdsToRemove: [Int]) {
    self.`tag` = `tag`
    self.`seriesIdsToRemove` = `seriesIdsToRemove`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("tag", try `tag`.kavitaWireJSON()),
      ("seriesIdsToRemove", try `seriesIdsToRemove`.kavitaWireJSON()),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`tag` == rhs.`tag`
      && lhs.`seriesIdsToRemove` == rhs.`seriesIdsToRemove`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`tag`)
    hasher.combine(self.`seriesIdsToRemove`)
  }
}

public protocol KavitaCollectionsApi: Sendable {
  func getCollections(accessToken: String) async throws -> [KavitaCollection]
  func getCollectionSeries(accessToken: String, collectionId: String) async throws
    -> [KavitaCollectionSeries]
  func renameCollection(accessToken: String, collection: KavitaCollection, title: String)
    async throws
  func removeSeriesFromCollection(
    accessToken: String, collection: KavitaCollection, seriesIds: [String]) async throws
  func deleteCollection(accessToken: String, collectionId: String) async throws
}
public struct KtorKavitaCollectionsApi: KavitaCollectionsApi {
  private let transport: KavitaTransport
  public init(httpClient: URLSession, baseUrl: String) {
    transport = KavitaTransport(session: httpClient, baseUrl: kavitaBaseURL(baseUrl))
  }
  public func getCollections(accessToken: String) async throws -> [KavitaCollection] {
    let dtos: [KavitaUserCollectionDto] = try await transport.json(
      "/api/Collection", token: accessToken, query: [("ownedOnly", "false")])
    return dtos.compactMap { $0.toCollection() }
  }
  public func getCollectionSeries(accessToken: String, collectionId: String) async throws
    -> [KavitaCollectionSeries]
  {
    let dtos: [KavitaSeriesDto] = try await transport.json(
      "/api/Series/series-by-collection", token: accessToken,
      query: [("collectionId", collectionId)])
    return dtos.compactMap { dto in
      guard let id = dto.id, let library = dto.libraryId else { return nil }
      return KavitaCollectionSeries(seriesId: String(id), libraryId: String(library))
    }
  }
  public func renameCollection(accessToken: String, collection: KavitaCollection, title: String)
    async throws
  {
    try await transport.send(
      "/api/Collection/update", method: "POST", token: accessToken,
      body: collection.toUpdateDto(title: title))
  }
  public func removeSeriesFromCollection(
    accessToken: String, collection: KavitaCollection, seriesIds: [String]
  ) async throws {
    let ids = distinctBy(seriesIds.compactMap(kotlinIntOrNull)) { $0 }
    if ids.isEmpty { return }
    try await transport.send(
      "/api/Collection/update-series", method: "POST", token: accessToken,
      body: KavitaCollectionSeriesUpdateDto(
        tag: collection.toUpdateDto(title: collection.title), seriesIdsToRemove: ids))
  }
  public func deleteCollection(accessToken: String, collectionId: String) async throws {
    try await transport.send(
      "/api/Collection", method: "DELETE", token: accessToken, query: [("tagId", collectionId)])
  }
}
extension KavitaUserCollectionDto {
  public func toCollection() -> KavitaCollection? {
    guard let id else { return nil }
    let own =
      source?.content.map { s in
        kotlinIntOrNull(s).map { $0 == 0 } ?? (caseInsensitiveCompare(s, "Kavita") == 0)
      } ?? true
    return KavitaCollection(
      id: String(id), title: nonblank(title) ?? "Collection \(id)", summary: summary,
      promoted: promoted == true, coverImageLocked: coverImageLocked == true,
      itemCount: max(itemCount ?? 0, 0),
      ownerUserName: nonblank(owner), isFromKavitaPlus: !own)
  }
}
extension KavitaCollection {
  func toUpdateDto(title: String) throws -> KavitaCollectionUpdateDto {
    KavitaCollectionUpdateDto(
      id: try kavitaRequiredInt(id), title: title, summary: summary ?? "",
      coverImageLocked: coverImageLocked, promoted: promoted)
  }
}
func kavitaRequiredInt(_ text: String) throws -> Int {
  guard let value = kotlinIntOrNull(text) else { throw KavitaError("Invalid integer: \(text)") }
  return value
}
