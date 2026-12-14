import CoreModel
import CoreNetwork
import Foundation

// Port of GrimmoryMagicShelvesApi.kt.

public struct GrimmoryMagicShelfDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue {
  public var `id`: Int64?
  public var `name`: String
  public var `icon`: String?
  public var `iconType`: String?
  public var `filterJson`: String
  public var `isPublic`: Bool
  public init(
    id: Int64? = nil, name: String, icon: String? = nil, iconType: String? = nil,
    filterJson: String, isPublic: Bool = false
  ) {
    self.`id` = `id`
    self.`name` = `name`
    self.`icon` = `icon`
    self.`iconType` = `iconType`
    self.`filterJson` = `filterJson`
    self.`isPublic` = `isPublic`
  }
  enum CodingKeys: String, CodingKey {
    case `id` = "id"
    case `name` = "name"
    case `icon` = "icon"
    case `iconType` = "iconType"
    case `filterJson` = "filterJson"
    case `isPublic` = "isPublic"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`id` = try c.decodeIfPresent(Int64.self, forKey: .`id`)
    self.`name` = try c.decode(String.self, forKey: .`name`)
    self.`icon` = try c.decodeIfPresent(String.self, forKey: .`icon`)
    self.`iconType` = try c.decodeIfPresent(String.self, forKey: .`iconType`)
    self.`filterJson` = try c.decode(String.self, forKey: .`filterJson`)
    self.`isPublic` = try c.contains(.`isPublic`) ? c.decode(Bool.self, forKey: .`isPublic`) : false
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`id`, forKey: .`id`)
    try c.encode(`name`, forKey: .`name`)
    try c.encodeIfPresent(`icon`, forKey: .`icon`)
    try c.encodeIfPresent(`iconType`, forKey: .`iconType`)
    try c.encode(`filterJson`, forKey: .`filterJson`)
    try c.encode(`isPublic`, forKey: .`isPublic`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("id", try `id`.map { try $0.grimmoryWireJSON() }),
      ("name", try `name`.grimmoryWireJSON()),
      ("icon", try `icon`.map { try $0.grimmoryWireJSON() }),
      ("iconType", try `iconType`.map { try $0.grimmoryWireJSON() }),
      ("filterJson", try `filterJson`.grimmoryWireJSON()),
      ("isPublic", try `isPublic`.grimmoryWireJSON()),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id` && textKey(lhs.`name`) == textKey(rhs.`name`)
      && lhs.`icon`.map(textKey) == rhs.`icon`.map(textKey)
      && lhs.`iconType`.map(textKey) == rhs.`iconType`.map(textKey)
      && textKey(lhs.`filterJson`) == textKey(rhs.`filterJson`) && lhs.`isPublic` == rhs.`isPublic`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`id`)
    hasher.combine(textKey(`name`))
    hasher.combine(`icon`.map(textKey))
    hasher.combine(`iconType`.map(textKey))
    hasher.combine(textKey(`filterJson`))
    hasher.combine(`isPublic`)
  }
}

public struct GrimmoryMagicShelfResponseDto: Hashable, Sendable, ModelCopying, Codable,
  GrimmoryWireValue
{
  public var `id`: Int64?
  public var `name`: String?
  public var `icon`: String?
  public var `iconType`: String?
  public var `filterJson`: GrimmoryJSON?
  public var `isPublic`: Bool?
  public init(
    id: Int64? = nil, name: String? = nil, icon: String? = nil, iconType: String? = nil,
    filterJson: GrimmoryJSON? = nil, isPublic: Bool? = nil
  ) {
    self.`id` = `id`
    self.`name` = `name`
    self.`icon` = `icon`
    self.`iconType` = `iconType`
    self.`filterJson` = `filterJson`
    self.`isPublic` = `isPublic`
  }
  enum CodingKeys: String, CodingKey {
    case `id` = "id"
    case `name` = "name"
    case `icon` = "icon"
    case `iconType` = "iconType"
    case `filterJson` = "filterJson"
    case `isPublic` = "isPublic"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`id` = try c.decodeIfPresent(Int64.self, forKey: .`id`)
    self.`name` = try c.decodeIfPresent(String.self, forKey: .`name`)
    self.`icon` = try c.decodeIfPresent(String.self, forKey: .`icon`)
    self.`iconType` = try c.decodeIfPresent(String.self, forKey: .`iconType`)
    self.`filterJson` =
      try c.contains(.`filterJson`) ? c.decode(GrimmoryJSON.self, forKey: .`filterJson`) : nil
    self.`isPublic` = try c.decodeIfPresent(Bool.self, forKey: .`isPublic`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`id`, forKey: .`id`)
    try c.encodeIfPresent(`name`, forKey: .`name`)
    try c.encodeIfPresent(`icon`, forKey: .`icon`)
    try c.encodeIfPresent(`iconType`, forKey: .`iconType`)
    try c.encodeIfPresent(`filterJson`, forKey: .`filterJson`)
    try c.encodeIfPresent(`isPublic`, forKey: .`isPublic`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("id", try `id`.map { try $0.grimmoryWireJSON() }),
      ("name", try `name`.map { try $0.grimmoryWireJSON() }),
      ("icon", try `icon`.map { try $0.grimmoryWireJSON() }),
      ("iconType", try `iconType`.map { try $0.grimmoryWireJSON() }),
      ("filterJson", try `filterJson`.map { try $0.grimmoryWireJSON() }),
      ("isPublic", try `isPublic`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id` && lhs.`name`.map(textKey) == rhs.`name`.map(textKey)
      && lhs.`icon`.map(textKey) == rhs.`icon`.map(textKey)
      && lhs.`iconType`.map(textKey) == rhs.`iconType`.map(textKey)
      && lhs.`filterJson` == rhs.`filterJson` && lhs.`isPublic` == rhs.`isPublic`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`id`)
    hasher.combine(`name`.map(textKey))
    hasher.combine(`icon`.map(textKey))
    hasher.combine(`iconType`.map(textKey))
    hasher.combine(`filterJson`)
    hasher.combine(`isPublic`)
  }
}
public protocol GrimmoryMagicShelvesApi: Sendable {
  func getMagicShelves(accessToken: String) async throws -> [GrimmoryMagicShelfDto]
  func getMagicShelfBookIds(accessToken: String, shelfId: Int64) async throws -> [Int64]
  func saveMagicShelf(accessToken: String, shelf: GrimmoryMagicShelfDto) async throws
    -> GrimmoryMagicShelfDto
  func deleteMagicShelf(accessToken: String, shelfId: Int64) async throws
}
public struct KtorGrimmoryMagicShelvesApi: GrimmoryMagicShelvesApi {
  let transport: GrimmoryTransport
  public init(httpClient: URLSession, baseUrl: String) {
    transport = GrimmoryTransport(session: httpClient, baseUrl: grimmoryTrimSlashes(baseUrl))
  }
  public func getMagicShelves(accessToken: String) async throws -> [GrimmoryMagicShelfDto] {
    let values: [GrimmoryMagicShelfResponseDto] = try await transport.json(
      "/api/magic-shelves", token: accessToken)
    return try values.compactMap { try $0.toMagicShelf() }
  }
  public func getMagicShelfBookIds(accessToken: String, shelfId: Int64) async throws -> [Int64] {
    let values: [Int64?] = try await transport.json(
      "/api/v1/app/books/ids", token: accessToken, query: [("magicShelfId", String(shelfId))])
    return values.compactMap { $0 }
  }
  public func saveMagicShelf(accessToken: String, shelf: GrimmoryMagicShelfDto) async throws
    -> GrimmoryMagicShelfDto
  {
    let value: GrimmoryMagicShelfResponseDto = try await transport.json(
      "/api/magic-shelves", method: "POST", token: accessToken, body: shelf)
    guard let shelf = try value.toMagicShelf() else {
      throw GrimmoryError("Grimmory did not return the magic shelf.")
    }
    return shelf
  }
  public func deleteMagicShelf(accessToken: String, shelfId: Int64) async throws {
    try await transport.send("/api/magic-shelves/\(shelfId)", method: "DELETE", token: accessToken)
  }
}
extension GrimmoryMagicShelfResponseDto {
  public func toMagicShelf() throws -> GrimmoryMagicShelfDto? {
    guard let id else { return nil }
    let rules: String
    if let json = filterJson, json != .null {
      rules = try json.content ?? json.grimmoryWireJSON()
    } else {
      rules = ""
    }
    return GrimmoryMagicShelfDto(
      id: id, name: nonblank(name) ?? "Magic shelf \(id)", icon: icon, iconType: iconType,
      filterJson: rules, isPublic: isPublic == true)
  }
}
