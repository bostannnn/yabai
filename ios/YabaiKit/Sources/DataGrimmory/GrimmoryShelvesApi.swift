import CoreModel
import CoreNetwork
import Foundation

// Port of GrimmoryShelvesApi.kt.

public struct GrimmoryShelf: Hashable, Sendable, ModelCopying {
  public var `id`: String
  public var `name`: String
  public var `icon`: String?
  public var `iconType`: String?
  public var `sortField`: String?
  public var `ownerUserId`: String?
  public var `isPublic`: Bool
  public var `bookCount`: Int
  public init(
    id: String, name: String, icon: String? = nil, iconType: String? = nil,
    sortField: String? = nil, ownerUserId: String? = nil, isPublic: Bool = false, bookCount: Int = 0
  ) {
    self.`id` = `id`
    self.`name` = `name`
    self.`icon` = `icon`
    self.`iconType` = `iconType`
    self.`sortField` = `sortField`
    self.`ownerUserId` = `ownerUserId`
    self.`isPublic` = `isPublic`
    self.`bookCount` = `bookCount`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`id`) == textKey(rhs.`id`) && textKey(lhs.`name`) == textKey(rhs.`name`)
      && lhs.`icon`.map(textKey) == rhs.`icon`.map(textKey)
      && lhs.`iconType`.map(textKey) == rhs.`iconType`.map(textKey)
      && lhs.`sortField`.map(textKey) == rhs.`sortField`.map(textKey)
      && lhs.`ownerUserId`.map(textKey) == rhs.`ownerUserId`.map(textKey)
      && lhs.`isPublic` == rhs.`isPublic` && lhs.`bookCount` == rhs.`bookCount`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(`id`))
    hasher.combine(textKey(`name`))
    hasher.combine(`icon`.map(textKey))
    hasher.combine(`iconType`.map(textKey))
    hasher.combine(`sortField`.map(textKey))
    hasher.combine(`ownerUserId`.map(textKey))
    hasher.combine(`isPublic`)
    hasher.combine(`bookCount`)
  }
}

public struct GrimmoryShelfDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue {
  public var `id`: Int64?
  public var `name`: String?
  public var `icon`: String?
  public var `iconType`: String?
  public var `sort`: GrimmoryShelfSortDto?
  public var `userId`: Int64?
  public var `publicShelf`: Bool?
  public var `bookCount`: Int?
  public init(
    id: Int64? = nil, name: String? = nil, icon: String? = nil, iconType: String? = nil,
    sort: GrimmoryShelfSortDto? = nil, userId: Int64? = nil, publicShelf: Bool? = nil,
    bookCount: Int? = nil
  ) {
    self.`id` = `id`
    self.`name` = `name`
    self.`icon` = `icon`
    self.`iconType` = `iconType`
    self.`sort` = `sort`
    self.`userId` = `userId`
    self.`publicShelf` = `publicShelf`
    self.`bookCount` = `bookCount`
  }
  enum CodingKeys: String, CodingKey {
    case `id` = "id"
    case `name` = "name"
    case `icon` = "icon"
    case `iconType` = "iconType"
    case `sort` = "sort"
    case `userId` = "userId"
    case `publicShelf` = "publicShelf"
    case `bookCount` = "bookCount"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`id` = try c.decodeIfPresent(Int64.self, forKey: .`id`)
    self.`name` = try c.decodeIfPresent(String.self, forKey: .`name`)
    self.`icon` = try c.decodeIfPresent(String.self, forKey: .`icon`)
    self.`iconType` = try c.decodeIfPresent(String.self, forKey: .`iconType`)
    self.`sort` = try c.decodeIfPresent(GrimmoryShelfSortDto.self, forKey: .`sort`)
    self.`userId` = try c.decodeIfPresent(Int64.self, forKey: .`userId`)
    self.`publicShelf` = try c.decodeIfPresent(Bool.self, forKey: .`publicShelf`)
    self.`bookCount` = try c.decodeIfPresent(Int.self, forKey: .`bookCount`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`id`, forKey: .`id`)
    try c.encodeIfPresent(`name`, forKey: .`name`)
    try c.encodeIfPresent(`icon`, forKey: .`icon`)
    try c.encodeIfPresent(`iconType`, forKey: .`iconType`)
    try c.encodeIfPresent(`sort`, forKey: .`sort`)
    try c.encodeIfPresent(`userId`, forKey: .`userId`)
    try c.encodeIfPresent(`publicShelf`, forKey: .`publicShelf`)
    try c.encodeIfPresent(`bookCount`, forKey: .`bookCount`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("id", try `id`.map { try $0.grimmoryWireJSON() }),
      ("name", try `name`.map { try $0.grimmoryWireJSON() }),
      ("icon", try `icon`.map { try $0.grimmoryWireJSON() }),
      ("iconType", try `iconType`.map { try $0.grimmoryWireJSON() }),
      ("sort", try `sort`.map { try $0.grimmoryWireJSON() }),
      ("userId", try `userId`.map { try $0.grimmoryWireJSON() }),
      ("publicShelf", try `publicShelf`.map { try $0.grimmoryWireJSON() }),
      ("bookCount", try `bookCount`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id` && lhs.`name`.map(textKey) == rhs.`name`.map(textKey)
      && lhs.`icon`.map(textKey) == rhs.`icon`.map(textKey)
      && lhs.`iconType`.map(textKey) == rhs.`iconType`.map(textKey) && lhs.`sort` == rhs.`sort`
      && lhs.`userId` == rhs.`userId` && lhs.`publicShelf` == rhs.`publicShelf`
      && lhs.`bookCount` == rhs.`bookCount`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`id`)
    hasher.combine(`name`.map(textKey))
    hasher.combine(`icon`.map(textKey))
    hasher.combine(`iconType`.map(textKey))
    hasher.combine(`sort`)
    hasher.combine(`userId`)
    hasher.combine(`publicShelf`)
    hasher.combine(`bookCount`)
  }
}

public struct GrimmoryShelfSortDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue {
  public var `field`: String?
  public var `direction`: String?
  public init(field: String? = nil, direction: String? = nil) {
    self.`field` = `field`
    self.`direction` = `direction`
  }
  enum CodingKeys: String, CodingKey {
    case `field` = "field"
    case `direction` = "direction"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`field` = try c.decodeIfPresent(String.self, forKey: .`field`)
    self.`direction` = try c.decodeIfPresent(String.self, forKey: .`direction`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`field`, forKey: .`field`)
    try c.encodeIfPresent(`direction`, forKey: .`direction`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("field", try `field`.map { try $0.grimmoryWireJSON() }),
      ("direction", try `direction`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`field`.map(textKey) == rhs.`field`.map(textKey)
      && lhs.`direction`.map(textKey) == rhs.`direction`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`field`.map(textKey))
    hasher.combine(`direction`.map(textKey))
  }
}

public struct GrimmoryShelfRequestDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue
{
  public var `name`: String
  public var `icon`: String?
  public var `iconType`: String?
  public var `publicShelf`: Bool
  public init(name: String, icon: String? = nil, iconType: String? = nil, publicShelf: Bool = false)
  {
    self.`name` = `name`
    self.`icon` = `icon`
    self.`iconType` = `iconType`
    self.`publicShelf` = `publicShelf`
  }
  enum CodingKeys: String, CodingKey {
    case `name` = "name"
    case `icon` = "icon"
    case `iconType` = "iconType"
    case `publicShelf` = "publicShelf"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`name` = try c.decode(String.self, forKey: .`name`)
    self.`icon` = try c.decodeIfPresent(String.self, forKey: .`icon`)
    self.`iconType` = try c.decodeIfPresent(String.self, forKey: .`iconType`)
    self.`publicShelf` =
      try c.contains(.`publicShelf`) ? c.decode(Bool.self, forKey: .`publicShelf`) : false
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(`name`, forKey: .`name`)
    try c.encodeIfPresent(`icon`, forKey: .`icon`)
    try c.encodeIfPresent(`iconType`, forKey: .`iconType`)
    if `publicShelf` != false { try c.encode(`publicShelf`, forKey: .`publicShelf`) }
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("name", try `name`.grimmoryWireJSON()),
      ("icon", try `icon`.map { try $0.grimmoryWireJSON() }),
      ("iconType", try `iconType`.map { try $0.grimmoryWireJSON() }),
      ("publicShelf", `publicShelf` == false ? nil : try `publicShelf`.grimmoryWireJSON()),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`name`) == textKey(rhs.`name`) && lhs.`icon`.map(textKey) == rhs.`icon`.map(textKey)
      && lhs.`iconType`.map(textKey) == rhs.`iconType`.map(textKey)
      && lhs.`publicShelf` == rhs.`publicShelf`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(`name`))
    hasher.combine(`icon`.map(textKey))
    hasher.combine(`iconType`.map(textKey))
    hasher.combine(`publicShelf`)
  }
}

public struct GrimmoryShelvesAssignmentRequestDto: Hashable, Sendable, ModelCopying, Codable,
  GrimmoryWireValue
{
  public var `bookIds`: [Int64]
  public var `shelvesToAssign`: [Int64]
  public var `shelvesToUnassign`: [Int64]
  public init(bookIds: [Int64], shelvesToAssign: [Int64], shelvesToUnassign: [Int64]) {
    self.`bookIds` = `bookIds`
    self.`shelvesToAssign` = `shelvesToAssign`
    self.`shelvesToUnassign` = `shelvesToUnassign`
  }
  enum CodingKeys: String, CodingKey {
    case `bookIds` = "bookIds"
    case `shelvesToAssign` = "shelvesToAssign"
    case `shelvesToUnassign` = "shelvesToUnassign"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`bookIds` = try c.decode([Int64].self, forKey: .`bookIds`)
    self.`shelvesToAssign` = try c.decode([Int64].self, forKey: .`shelvesToAssign`)
    self.`shelvesToUnassign` = try c.decode([Int64].self, forKey: .`shelvesToUnassign`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(`bookIds`, forKey: .`bookIds`)
    try c.encode(`shelvesToAssign`, forKey: .`shelvesToAssign`)
    try c.encode(`shelvesToUnassign`, forKey: .`shelvesToUnassign`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("bookIds", try `bookIds`.grimmoryWireJSON()),
      ("shelvesToAssign", try `shelvesToAssign`.grimmoryWireJSON()),
      ("shelvesToUnassign", try `shelvesToUnassign`.grimmoryWireJSON()),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`bookIds` == rhs.`bookIds` && lhs.`shelvesToAssign` == rhs.`shelvesToAssign`
      && lhs.`shelvesToUnassign` == rhs.`shelvesToUnassign`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`bookIds`)
    hasher.combine(`shelvesToAssign`)
    hasher.combine(`shelvesToUnassign`)
  }
}

public struct GrimmoryIdDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue {
  public var `id`: Int64?
  public init(id: Int64? = nil) {
    self.`id` = `id`
  }
  enum CodingKeys: String, CodingKey {
    case `id` = "id"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`id` = try c.decodeIfPresent(Int64.self, forKey: .`id`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`id`, forKey: .`id`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("id", try `id`.map { try $0.grimmoryWireJSON() })
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`id`)
  }
}
public protocol GrimmoryShelvesApi: Sendable {
  func getShelves(accessToken: String) async throws -> [GrimmoryShelf]
  func getShelfBookIds(accessToken: String, shelfId: String) async throws -> [String]
  func getCurrentUserId(accessToken: String) async throws -> String?
  func createShelf(accessToken: String, name: String) async throws -> GrimmoryShelf
  func renameShelf(accessToken: String, shelf: GrimmoryShelf, name: String) async throws
    -> GrimmoryShelf
  func deleteShelf(accessToken: String, shelfId: String) async throws
  func setBookShelves(
    accessToken: String, bookIds: [String], assignShelfIds: [String], unassignShelfIds: [String])
    async throws
}
extension GrimmoryShelvesApi {
  public func setBookShelves(accessToken: String, bookIds: [String], assignShelfIds: [String])
    async throws
  {
    try await setBookShelves(
      accessToken: accessToken, bookIds: bookIds, assignShelfIds: assignShelfIds,
      unassignShelfIds: [])
  }
  public func setBookShelves(accessToken: String, bookIds: [String], unassignShelfIds: [String])
    async throws
  {
    try await setBookShelves(
      accessToken: accessToken, bookIds: bookIds, assignShelfIds: [],
      unassignShelfIds: unassignShelfIds)
  }
  public func setBookShelves(accessToken: String, bookIds: [String]) async throws {
    try await setBookShelves(
      accessToken: accessToken, bookIds: bookIds, assignShelfIds: [], unassignShelfIds: [])
  }
}
public struct KtorGrimmoryShelvesApi: GrimmoryShelvesApi {
  let transport: GrimmoryTransport
  public init(httpClient: URLSession, baseUrl: String) {
    transport = GrimmoryTransport(session: httpClient, baseUrl: grimmoryTrimSlashes(baseUrl))
  }
  public func getShelves(accessToken: String) async throws -> [GrimmoryShelf] {
    let values: [GrimmoryShelfDto] = try await transport.json("/api/v1/shelves", token: accessToken)
    return values.compactMap { $0.toShelf() }
  }
  public func getShelfBookIds(accessToken: String, shelfId: String) async throws -> [String] {
    let values: [GrimmoryIdDto] = try await transport.json(
      "/api/v1/shelves/\(shelfId)/books", token: accessToken)
    return values.compactMap { $0.id.map(String.init) }
  }
  public func getCurrentUserId(accessToken: String) async throws -> String? {
    let value: GrimmoryIdDto = try await transport.json("/api/v1/users/me", token: accessToken)
    return value.id.map(String.init)
  }
  public func createShelf(accessToken: String, name: String) async throws -> GrimmoryShelf {
    let value: GrimmoryShelfDto = try await transport.json(
      "/api/v1/shelves", method: "POST", token: accessToken,
      body: GrimmoryShelfRequestDto(name: name))
    guard let shelf = value.toShelf() else {
      throw GrimmoryError("Grimmory did not return the new shelf.")
    }
    return shelf
  }
  public func renameShelf(accessToken: String, shelf: GrimmoryShelf, name: String) async throws
    -> GrimmoryShelf
  {
    let value: GrimmoryShelfDto = try await transport.json(
      "/api/v1/shelves/\(shelf.id)", method: "PUT", token: accessToken,
      body: GrimmoryShelfRequestDto(
        name: name, icon: shelf.icon, iconType: shelf.iconType, publicShelf: shelf.isPublic))
    return value.toShelf() ?? shelf.copy { $0.name = name }
  }
  public func deleteShelf(accessToken: String, shelfId: String) async throws {
    try await transport.send("/api/v1/shelves/\(shelfId)", method: "DELETE", token: accessToken)
  }
  public func setBookShelves(
    accessToken: String, bookIds: [String], assignShelfIds: [String], unassignShelfIds: [String]
  ) async throws {
    try await transport.send(
      "/api/v1/books/shelves", method: "POST", token: accessToken,
      body: GrimmoryShelvesAssignmentRequestDto(
        bookIds: bookIds.compactMap(grimmoryLongOrNull),
        shelvesToAssign: assignShelfIds.compactMap(grimmoryLongOrNull),
        shelvesToUnassign: unassignShelfIds.compactMap(grimmoryLongOrNull)))
  }
}
extension GrimmoryShelfDto {
  public func toShelf() -> GrimmoryShelf? {
    guard let id else { return nil }
    return GrimmoryShelf(
      id: String(id), name: nonblank(name) ?? "Shelf \(id)", icon: icon, iconType: iconType,
      sortField: nonblank(sort?.field), ownerUserId: userId.map(String.init),
      isPublic: publicShelf == true, bookCount: bookCount ?? 0)
  }
}
