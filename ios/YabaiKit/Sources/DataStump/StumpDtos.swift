import CoreModel
import CoreNetwork
import Foundation

// Port of StumpDtos.kt. Nullable DTO fields default to nil and encode only when present.

public struct StumpLoginRequestDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `username`: String
  public var `password`: String
  public init(username: String, password: String) {
    self.`username` = username
    self.`password` = password
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`username`) == textKey(rhs.`username`)
      && textKey(lhs.`password`) == textKey(rhs.`password`)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(`username`))
    hasher.combine(textKey(`password`))
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("username", try `username`.stumpWireJSON()),
      ("password", try `password`.stumpWireJSON()),
    ])
  }
}

public struct StumpLoginResponseDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `accessToken`: String?
  public var `refreshToken`: String?
  public init(accessToken: String? = nil, refreshToken: String? = nil) {
    self.`accessToken` = accessToken
    self.`refreshToken` = refreshToken
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`accessToken`.map(textKey) == rhs.`accessToken`.map(textKey)
      && lhs.`refreshToken`.map(textKey) == rhs.`refreshToken`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`accessToken`.map(textKey))
    hasher.combine(`refreshToken`.map(textKey))
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("accessToken", try `accessToken`?.stumpWireJSON()),
      ("refreshToken", try `refreshToken`?.stumpWireJSON()),
    ])
  }
}

public struct StumpRefreshTokenResponseDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `accessToken`: String?
  public var `refreshToken`: String?
  public init(accessToken: String? = nil, refreshToken: String? = nil) {
    self.`accessToken` = accessToken
    self.`refreshToken` = refreshToken
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`accessToken`.map(textKey) == rhs.`accessToken`.map(textKey)
      && lhs.`refreshToken`.map(textKey) == rhs.`refreshToken`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`accessToken`.map(textKey))
    hasher.combine(`refreshToken`.map(textKey))
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("accessToken", try `accessToken`?.stumpWireJSON()),
      ("refreshToken", try `refreshToken`?.stumpWireJSON()),
    ])
  }
}

public struct StumpGraphQlRequestDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `query`: String
  public var `variables`: StumpJSON
  public init(query: String, variables: StumpJSON) {
    self.`query` = query
    self.`variables` = variables
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`query` = try c.decode(String.self, forKey: .query)
    self.`variables` = try c.decode(StumpJSON.self, forKey: .variables)
    if variables.fields == nil {
      throw DecodingError.typeMismatch(
        StumpJSON.self,
        .init(
          codingPath: decoder.codingPath + [CodingKeys.variables],
          debugDescription: "Expected JSON object"))
    }
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`query`) == textKey(rhs.`query`) && lhs.`variables` == rhs.`variables`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(`query`))
    hasher.combine(`variables`)
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("query", try `query`.stumpWireJSON()),
      ("variables", try `variables`.stumpWireJSON()),
    ])
  }
}

public struct StumpGraphQlResponseDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `data`: StumpJSON?
  public var `errors`: [StumpGraphQlErrorDto]?
  public init(data: StumpJSON? = nil, errors: [StumpGraphQlErrorDto]? = nil) {
    self.`data` = data
    self.`errors` = errors
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`data` = try c.decodeIfPresent(StumpJSON.self, forKey: .data)
    self.`errors` = try c.decodeIfPresent([StumpGraphQlErrorDto].self, forKey: .errors)
    if let value = `data`, value.fields == nil {
      throw DecodingError.typeMismatch(
        StumpJSON.self,
        .init(
          codingPath: decoder.codingPath + [CodingKeys.data],
          debugDescription: "Expected JSON object"))
    }
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`data` == rhs.`data` && lhs.`errors` == rhs.`errors`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`data`)
    hasher.combine(`errors`)
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("data", try `data`?.stumpWireJSON()),
      ("errors", try `errors`?.stumpWireJSON()),
    ])
  }
}

public struct StumpGraphQlErrorDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `message`: String?
  public var `path`: [StumpJSON]?
  public var `extensions`: StumpJSON?
  public init(message: String? = nil, path: [StumpJSON]? = nil, extensions: StumpJSON? = nil) {
    self.`message` = message
    self.`path` = path
    self.`extensions` = extensions
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`message` = try c.decodeIfPresent(String.self, forKey: .message)
    self.`path` = try c.decodeIfPresent([StumpJSON].self, forKey: .path)
    self.`extensions` = try c.decodeIfPresent(StumpJSON.self, forKey: .extensions)
    if let value = `extensions`, value.fields == nil {
      throw DecodingError.typeMismatch(
        StumpJSON.self,
        .init(
          codingPath: decoder.codingPath + [CodingKeys.extensions],
          debugDescription: "Expected JSON object"))
    }
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`message`.map(textKey) == rhs.`message`.map(textKey) && lhs.`path` == rhs.`path`
      && lhs.`extensions` == rhs.`extensions`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`message`.map(textKey))
    hasher.combine(`path`)
    hasher.combine(`extensions`)
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("message", try `message`?.stumpWireJSON()),
      ("path", try `path`?.stumpWireJSON()),
      ("extensions", try `extensions`?.stumpWireJSON()),
    ])
  }
}

public struct StumpLibrariesQueryData: Hashable, Sendable, Codable, StumpWireValue {
  public var `libraries`: StumpLibraryConnectionDto?
  public init(libraries: StumpLibraryConnectionDto? = nil) {
    self.`libraries` = libraries
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`libraries` == rhs.`libraries`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`libraries`)
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("libraries", try `libraries`?.stumpWireJSON())
    ])
  }
}

public struct StumpLibraryConnectionDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `nodes`: [StumpLibraryNodeDto]?
  public init(nodes: [StumpLibraryNodeDto]? = nil) {
    self.`nodes` = nodes
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`nodes` == rhs.`nodes`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`nodes`)
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("nodes", try `nodes`?.stumpWireJSON())
    ])
  }
}

public struct StumpLibraryNodeDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `id`: String?
  public var `name`: String?
  public init(id: String? = nil, name: String? = nil) {
    self.`id` = id
    self.`name` = name
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id`.map(textKey) == rhs.`id`.map(textKey)
      && lhs.`name`.map(textKey) == rhs.`name`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`id`.map(textKey))
    hasher.combine(`name`.map(textKey))
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("id", try `id`?.stumpWireJSON()),
      ("name", try `name`?.stumpWireJSON()),
    ])
  }
}

public struct StumpSeriesQueryData: Hashable, Sendable, Codable, StumpWireValue {
  public var `series`: StumpSeriesConnectionDto?
  public init(series: StumpSeriesConnectionDto? = nil) {
    self.`series` = series
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`series` == rhs.`series`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`series`)
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("series", try `series`?.stumpWireJSON())
    ])
  }
}

public struct StumpSeriesConnectionDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `nodes`: [StumpSeriesNodeDto]?
  public init(nodes: [StumpSeriesNodeDto]? = nil) {
    self.`nodes` = nodes
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`nodes` == rhs.`nodes`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`nodes`)
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("nodes", try `nodes`?.stumpWireJSON())
    ])
  }
}

public struct StumpSeriesNodeDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `id`: String?
  public var `resolvedName`: String?
  public var `thumbnail`: StumpImageRefDto?
  public init(id: String? = nil, resolvedName: String? = nil, thumbnail: StumpImageRefDto? = nil) {
    self.`id` = id
    self.`resolvedName` = resolvedName
    self.`thumbnail` = thumbnail
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id`.map(textKey) == rhs.`id`.map(textKey)
      && lhs.`resolvedName`.map(textKey) == rhs.`resolvedName`.map(textKey)
      && lhs.`thumbnail` == rhs.`thumbnail`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`id`.map(textKey))
    hasher.combine(`resolvedName`.map(textKey))
    hasher.combine(`thumbnail`)
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("id", try `id`?.stumpWireJSON()),
      ("resolvedName", try `resolvedName`?.stumpWireJSON()),
      ("thumbnail", try `thumbnail`?.stumpWireJSON()),
    ])
  }
}

public struct StumpSeriesDetailQueryData: Hashable, Sendable, Codable, StumpWireValue {
  public var `seriesById`: StumpSeriesDetailDto?
  public init(seriesById: StumpSeriesDetailDto? = nil) {
    self.`seriesById` = seriesById
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`seriesById` == rhs.`seriesById`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`seriesById`)
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("seriesById", try `seriesById`?.stumpWireJSON())
    ])
  }
}

public struct StumpSeriesDetailDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `id`: String?
  public var `resolvedName`: String?
  public var `metadata`: StumpSeriesMetadataDto?
  public var `tags`: [StumpTagDto]?
  public var `media`: [StumpMediaNodeDto]?
  public init(
    id: String? = nil, resolvedName: String? = nil, metadata: StumpSeriesMetadataDto? = nil,
    tags: [StumpTagDto]? = nil, media: [StumpMediaNodeDto]? = nil
  ) {
    self.`id` = id
    self.`resolvedName` = resolvedName
    self.`metadata` = metadata
    self.`tags` = tags
    self.`media` = media
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id`.map(textKey) == rhs.`id`.map(textKey)
      && lhs.`resolvedName`.map(textKey) == rhs.`resolvedName`.map(textKey)
      && lhs.`metadata` == rhs.`metadata` && lhs.`tags` == rhs.`tags` && lhs.`media` == rhs.`media`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`id`.map(textKey))
    hasher.combine(`resolvedName`.map(textKey))
    hasher.combine(`metadata`)
    hasher.combine(`tags`)
    hasher.combine(`media`)
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("id", try `id`?.stumpWireJSON()),
      ("resolvedName", try `resolvedName`?.stumpWireJSON()),
      ("metadata", try `metadata`?.stumpWireJSON()),
      ("tags", try `tags`?.stumpWireJSON()),
      ("media", try `media`?.stumpWireJSON()),
    ])
  }
}

public struct StumpMediaProgressQueryData: Hashable, Sendable, Codable, StumpWireValue {
  public var `mediaById`: StumpMediaProgressDto?
  public init(mediaById: StumpMediaProgressDto? = nil) {
    self.`mediaById` = mediaById
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`mediaById` == rhs.`mediaById`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`mediaById`)
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("mediaById", try `mediaById`?.stumpWireJSON())
    ])
  }
}

public struct StumpMediaProgressDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `id`: String?
  public var `pages`: Int?
  public var `readProgress`: StumpActiveReadingSessionDto?
  public var `readHistory`: [StumpFinishedReadingSessionDto]?
  public init(
    id: String? = nil, pages: Int? = nil, readProgress: StumpActiveReadingSessionDto? = nil,
    readHistory: [StumpFinishedReadingSessionDto]? = nil
  ) {
    self.`id` = id
    self.`pages` = pages
    self.`readProgress` = readProgress
    self.`readHistory` = readHistory
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id`.map(textKey) == rhs.`id`.map(textKey) && lhs.`pages` == rhs.`pages`
      && lhs.`readProgress` == rhs.`readProgress` && lhs.`readHistory` == rhs.`readHistory`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`id`.map(textKey))
    hasher.combine(`pages`)
    hasher.combine(`readProgress`)
    hasher.combine(`readHistory`)
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("id", try `id`?.stumpWireJSON()),
      ("pages", try `pages`?.stumpWireJSON()),
      ("readProgress", try `readProgress`?.stumpWireJSON()),
      ("readHistory", try `readHistory`?.stumpWireJSON()),
    ])
  }
}

public struct StumpMediaNodeDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `id`: String?
  public var `resolvedName`: String?
  public var `extension`: String?
  public var `pages`: Int?
  public var `thumbnail`: StumpImageRefDto?
  public var `metadata`: StumpMediaMetadataDto?
  public var `tags`: [StumpTagDto]?
  public var `readProgress`: StumpActiveReadingSessionDto?
  public var `readHistory`: [StumpFinishedReadingSessionDto]?
  public init(
    id: String? = nil, resolvedName: String? = nil, extension: String? = nil, pages: Int? = nil,
    thumbnail: StumpImageRefDto? = nil, metadata: StumpMediaMetadataDto? = nil,
    tags: [StumpTagDto]? = nil, readProgress: StumpActiveReadingSessionDto? = nil,
    readHistory: [StumpFinishedReadingSessionDto]? = nil
  ) {
    self.`id` = id
    self.`resolvedName` = resolvedName
    self.`extension` = `extension`
    self.`pages` = pages
    self.`thumbnail` = thumbnail
    self.`metadata` = metadata
    self.`tags` = tags
    self.`readProgress` = readProgress
    self.`readHistory` = readHistory
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id`.map(textKey) == rhs.`id`.map(textKey)
      && lhs.`resolvedName`.map(textKey) == rhs.`resolvedName`.map(textKey)
      && lhs.`extension`.map(textKey) == rhs.`extension`.map(textKey) && lhs.`pages` == rhs.`pages`
      && lhs.`thumbnail` == rhs.`thumbnail` && lhs.`metadata` == rhs.`metadata`
      && lhs.`tags` == rhs.`tags` && lhs.`readProgress` == rhs.`readProgress`
      && lhs.`readHistory` == rhs.`readHistory`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`id`.map(textKey))
    hasher.combine(`resolvedName`.map(textKey))
    hasher.combine(`extension`.map(textKey))
    hasher.combine(`pages`)
    hasher.combine(`thumbnail`)
    hasher.combine(`metadata`)
    hasher.combine(`tags`)
    hasher.combine(`readProgress`)
    hasher.combine(`readHistory`)
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("id", try `id`?.stumpWireJSON()),
      ("resolvedName", try `resolvedName`?.stumpWireJSON()),
      ("extension", try `extension`?.stumpWireJSON()),
      ("pages", try `pages`?.stumpWireJSON()),
      ("thumbnail", try `thumbnail`?.stumpWireJSON()),
      ("metadata", try `metadata`?.stumpWireJSON()),
      ("tags", try `tags`?.stumpWireJSON()),
      ("readProgress", try `readProgress`?.stumpWireJSON()),
      ("readHistory", try `readHistory`?.stumpWireJSON()),
    ])
  }
}

public struct StumpMediaMetadataDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `summary`: String?
  public var `title`: String?
  public var `volume`: StumpJSON?
  public var `number`: StumpJSON?
  public var `pageCount`: Int?
  public var `publisher`: String?
  public var `genres`: [String]?
  public var `language`: String?
  public var `year`: Int?
  public init(
    summary: String? = nil, title: String? = nil, volume: StumpJSON? = nil,
    number: StumpJSON? = nil, pageCount: Int? = nil, publisher: String? = nil,
    genres: [String]? = nil, language: String? = nil, year: Int? = nil
  ) {
    self.`summary` = summary
    self.`title` = title
    self.`volume` = volume
    self.`number` = number
    self.`pageCount` = pageCount
    self.`publisher` = publisher
    self.`genres` = genres
    self.`language` = language
    self.`year` = year
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`summary`.map(textKey) == rhs.`summary`.map(textKey)
      && lhs.`title`.map(textKey) == rhs.`title`.map(textKey) && lhs.`volume` == rhs.`volume`
      && lhs.`number` == rhs.`number` && lhs.`pageCount` == rhs.`pageCount`
      && lhs.`publisher`.map(textKey) == rhs.`publisher`.map(textKey)
      && lhs.`genres`?.map(textKey) == rhs.`genres`?.map(textKey)
      && lhs.`language`.map(textKey) == rhs.`language`.map(textKey) && lhs.`year` == rhs.`year`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`summary`.map(textKey))
    hasher.combine(`title`.map(textKey))
    hasher.combine(`volume`)
    hasher.combine(`number`)
    hasher.combine(`pageCount`)
    hasher.combine(`publisher`.map(textKey))
    hasher.combine(`genres`?.map(textKey))
    hasher.combine(`language`.map(textKey))
    hasher.combine(`year`)
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("summary", try `summary`?.stumpWireJSON()),
      ("title", try `title`?.stumpWireJSON()),
      ("volume", try `volume`?.stumpWireJSON()),
      ("number", try `number`?.stumpWireJSON()),
      ("pageCount", try `pageCount`?.stumpWireJSON()),
      ("publisher", try `publisher`?.stumpWireJSON()),
      ("genres", try `genres`?.stumpWireJSON()),
      ("language", try `language`?.stumpWireJSON()),
      ("year", try `year`?.stumpWireJSON()),
    ])
  }
}

public struct StumpSeriesMetadataDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `publisher`: String?
  public var `genres`: [String]?
  public init(publisher: String? = nil, genres: [String]? = nil) {
    self.`publisher` = publisher
    self.`genres` = genres
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`publisher`.map(textKey) == rhs.`publisher`.map(textKey)
      && lhs.`genres`?.map(textKey) == rhs.`genres`?.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`publisher`.map(textKey))
    hasher.combine(`genres`?.map(textKey))
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("publisher", try `publisher`?.stumpWireJSON()),
      ("genres", try `genres`?.stumpWireJSON()),
    ])
  }
}

public struct StumpTagDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `name`: String?
  public init(name: String? = nil) {
    self.`name` = name
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`name`.map(textKey) == rhs.`name`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`name`.map(textKey))
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("name", try `name`?.stumpWireJSON())
    ])
  }
}

public struct StumpImageRefDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `url`: String?
  public init(url: String? = nil) {
    self.`url` = url
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`url`.map(textKey) == rhs.`url`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`url`.map(textKey))
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("url", try `url`?.stumpWireJSON())
    ])
  }
}

public struct StumpActiveReadingSessionDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `page`: Int?
  public var `percentageCompleted`: StumpJSON?
  public var `updatedAt`: String?
  public init(page: Int? = nil, percentageCompleted: StumpJSON? = nil, updatedAt: String? = nil) {
    self.`page` = page
    self.`percentageCompleted` = percentageCompleted
    self.`updatedAt` = updatedAt
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`page` == rhs.`page` && lhs.`percentageCompleted` == rhs.`percentageCompleted`
      && lhs.`updatedAt`.map(textKey) == rhs.`updatedAt`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`page`)
    hasher.combine(`percentageCompleted`)
    hasher.combine(`updatedAt`.map(textKey))
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("page", try `page`?.stumpWireJSON()),
      ("percentageCompleted", try `percentageCompleted`?.stumpWireJSON()),
      ("updatedAt", try `updatedAt`?.stumpWireJSON()),
    ])
  }
}

public struct StumpFinishedReadingSessionDto: Hashable, Sendable, Codable, StumpWireValue {
  public var `completedAt`: String?
  public init(completedAt: String? = nil) {
    self.`completedAt` = completedAt
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`completedAt`.map(textKey) == rhs.`completedAt`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`completedAt`.map(textKey))
  }
  func stumpWireJSON() throws -> String {
    try stumpObject([
      ("completedAt", try `completedAt`?.stumpWireJSON())
    ])
  }
}

// JSONEncoder discards object order. Keep the tree's order and numeric lexemes, and
// encode DTO fields in Kotlin declaration order; scalars use CoreNetwork's coders.
protocol StumpWireValue: Sendable { func stumpWireJSON() throws -> String }
func stumpObject(_ fields: [(String, String?)]) throws -> String {
  "{"
    + (try fields.compactMap { key, value in
      try value.map { try key.stumpWireJSON() + ":" + $0 }
    }).joined(separator: ",") + "}"
}
func stumpScalar<T: Encodable>(_ value: T) throws -> String {
  let encoder = LenientJson.encoder()
  encoder.outputFormatting = [.withoutEscapingSlashes]
  return String(decoding: try encoder.encode(value), as: UTF8.self)
}
extension String: StumpWireValue {
  func stumpWireJSON() throws -> String { try stumpScalar(self) }
}
extension Int: StumpWireValue { func stumpWireJSON() throws -> String { String(self) } }
extension Int64: StumpWireValue { func stumpWireJSON() throws -> String { String(self) } }
extension Bool: StumpWireValue { func stumpWireJSON() throws -> String { String(self) } }

extension Array: StumpWireValue where Element: StumpWireValue {
  func stumpWireJSON() throws -> String {
    "[" + (try map { try $0.stumpWireJSON() }).joined(separator: ",") + "]"
  }
}
struct StumpJSONError: Error {
  let message: String
  init(_ message: String) { self.message = message }
}
public indirect enum StumpJSON: Hashable, Sendable, Codable, StumpWireValue {
  case null
  case bool(Bool)
  case number(String)
  case string(String)
  case array([StumpJSON])
  case object([(String, StumpJSON)])
  public static func == (a: Self, b: Self) -> Bool {
    switch (a, b) {
    case (.null, .null): true
    case (.bool(let x), .bool(let y)): x == y
    case (.string(let x), .string(let y)), (.number(let x), .number(let y)): textEquals(x, y)
    case (.array(let x), .array(let y)): x == y
    case (.object(let x), .object(let y)):
      x.count == y.count && x.allSatisfy { k, v in y.first { textEquals($0.0, k) }?.1 == v }
    default: false
    }
  }
  public func hash(into hasher: inout Hasher) {
    switch self {
    case .null: hasher.combine(0)
    case .bool(let v):
      hasher.combine(1)
      hasher.combine(v)
    case .number(let v):
      hasher.combine(2)
      hasher.combine(textKey(v))
    case .string(let v):
      hasher.combine(3)
      hasher.combine(textKey(v))
    case .array(let v):
      hasher.combine(4)
      hasher.combine(v)
    case .object(let fields):
      hasher.combine(5)
      for (k, v) in fields.sorted(by: { $0.0.utf16.lexicographicallyPrecedes($1.0.utf16) }) {
        hasher.combine(textKey(k))
        hasher.combine(v)
      }
    }
  }
  var text: String? { if case .string(let s) = self { s } else { nil } }
  var content: String? {
    switch self {
    case .null: "null"
    case .string(let s), .number(let s): s
    case .bool(let b): String(b)
    default: nil
    }
  }
  var elements: [Self]? { if case .array(let a) = self { a } else { nil } }
  var fields: [(String, Self)]? { if case .object(let o) = self { o } else { nil } }
  subscript(_ key: String) -> Self? { fields?.first { textEquals($0.0, key) }?.1 }
  func stumpWireJSON() throws -> String {
    switch self {
    case .null: return "null"
    case .bool(let b): return String(b)
    case .number(let s): return s
    case .string(let s): return try s.stumpWireJSON()
    case .array(let a): return try a.stumpWireJSON()
    case .object(let o): return try stumpObject(o.map { ($0.0, try $0.1.stumpWireJSON()) })
    }
  }
  static func parse(_ data: Data) throws -> Self {
    var parser = OrderedJSONParser(bytes: Array(data))
    let result = try parser.value()
    parser.whitespace()
    guard parser.index == parser.bytes.count else { throw StumpJSONError("Trailing JSON data") }
    return result
  }
  public init(from decoder: any Decoder) throws {
    // JSONDecoder has no ordered-key API. stumpDecode supplies the original tree,
    // addressed using codingPath, including indexes inside server response arrays.
    if let key = CodingUserInfoKey(rawValue: "stump.tree"),
      var tree = decoder.userInfo[key] as? StumpJSON
    {
      for part in decoder.codingPath {
        if let a = tree.elements, let i = part.intValue, a.indices.contains(i) {
          tree = a[i]
        } else if let next = tree[part.stringValue] {
          tree = next
        } else {
          throw StumpJSONError("Missing JSON tree path")
        }
      }
      self = tree
      return
    }
    let c = try decoder.singleValueContainer()
    if c.decodeNil() {
      self = .null
    } else if let s = try? c.decode(String.self) {
      self = .string(s)
    } else if let b = try? c.decode(Bool.self) {
      self = .bool(b)
    } else if let i = try? c.decode(Int64.self) {
      self = .number(String(i))
    } else if let d = try? c.decode(Double.self) {
      self = .number(String(d))
    } else if let a = try? c.decode([Self].self) {
      self = .array(a)
    } else {
      throw StumpJSONError("Ordered objects must be decoded with stumpDecode")
    }
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.singleValueContainer()
    switch self {
    case .null: try c.encodeNil()
    case .string(let s): try c.encode(s)
    case .bool(let b): try c.encode(b)
    case .number(let n):
      if let i = Int64(n) {
        try c.encode(i)
      } else if let d = Double(n), d.isFinite {
        try c.encode(d)
      } else {
        throw StumpJSONError("Invalid JSON number")
      }
    case .array(let a): try c.encode(a)
    case .object(let fields):
      var container = encoder.container(keyedBy: StumpCodingKey.self)
      for (key, value) in fields { try container.encode(value, forKey: StumpCodingKey(key)) }
    }
  }
}
private struct StumpCodingKey: CodingKey {
  let stringValue: String
  var intValue: Int? { nil }
  init(_ value: String) { stringValue = value }
  init?(stringValue: String) { self.init(stringValue) }
  init?(intValue: Int) { return nil }
}
func stumpDecode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
  let decoder = LenientJson.decoder()
  if let key = CodingUserInfoKey(rawValue: "stump.tree") {
    decoder.userInfo[key] = try StumpJSON.parse(data)
  }
  return try decoder.decode(type, from: data)
}
private struct OrderedJSONParser {
  let bytes: [UInt8]
  var index = 0
  mutating func whitespace() {
    while index < bytes.count && [9, 10, 13, 32].contains(bytes[index]) { index += 1 }
  }
  mutating func consume(_ byte: UInt8) -> Bool {
    whitespace()
    guard index < bytes.count, bytes[index] == byte else { return false }
    index += 1
    return true
  }
  mutating func value() throws -> StumpJSON {
    whitespace()
    guard index < bytes.count else { throw StumpJSONError("Unexpected end of JSON") }
    if consume(123) {
      var fields: [(String, StumpJSON)] = []
      if consume(125) { return .object(fields) }
      repeat {
        guard case .string(let key) = try value(), consume(58) else {
          throw StumpJSONError("Expected object key and colon")
        }
        let next = try value()
        if let position = fields.firstIndex(where: { textEquals($0.0, key) }) {
          fields[position].1 = next
        } else {
          fields.append((key, next))
        }
      } while consume(44)
      guard consume(125) else { throw StumpJSONError("Expected closing brace") }
      return .object(fields)
    }
    if consume(91) {
      var values: [StumpJSON] = []
      if consume(93) { return .array(values) }
      repeat { values.append(try value()) } while consume(44)
      guard consume(93) else { throw StumpJSONError("Expected closing bracket") }
      return .array(values)
    }
    let start = index
    if bytes[index] == 34 {
      index += 1
      while index < bytes.count {
        let byte = bytes[index]
        index += 1
        if byte == 34 {
          return .string(
            try LenientJson.decoder().decode(String.self, from: Data(bytes[start..<index])))
        }
        if byte == 92 { index += 1 }
      }
      throw StumpJSONError("Unterminated JSON string")
    }
    while index < bytes.count && ![9, 10, 13, 32, 44, 93, 125].contains(bytes[index]) { index += 1 }
    let token = Data(bytes[start..<index])
    let text = String(decoding: token, as: UTF8.self)
    if text == "null" { return .null }
    if text == "true" { return .bool(true) }
    if text == "false" { return .bool(false) }
    _ = try LenientJson.decoder().decode(Decimal.self, from: token)
    return .number(text)
  }
}

extension StumpLoginResponseDto {
  public func toSession() throws -> StumpSession {
    guard let token = nonblank(accessToken) else {
      throw StumpError("Stump login response did not include an access token.")
    }
    return StumpSession(accessToken: token, refreshToken: nonblank(refreshToken))
  }
}
extension StumpRefreshTokenResponseDto {
  public func toSession() throws -> StumpSession {
    guard let token = nonblank(accessToken) else {
      throw StumpError("Stump refresh response did not include an access token.")
    }
    return StumpSession(accessToken: token, refreshToken: nonblank(refreshToken))
  }
}
extension StumpLibraryNodeDto {
  public func toDomain() -> Library? {
    guard let id = nonblank(id) else { return nil }
    return Library(
      id: SourceType.STUMP.remoteLibraryId(id), sourceType: .STUMP,
      title: nonblank(name) ?? "Library \(id)", remoteId: id, contentType: .COMICS)
  }
}
extension StumpSeriesNodeDto {
  public func toEntry(baseUrl: String, libraryId: String) -> StumpSeriesEntry? {
    guard let id = nonblank(id) else { return nil }
    return StumpSeriesEntry(
      id: id, libraryId: libraryId,
      title: nonblank(resolvedName) ?? "Series \(id)",
      coverUrl: absoluteStumpUrl(thumbnail?.url, baseUrl: baseUrl))
  }
}
extension StumpSeriesDetailDto {
  public func toCatalogEntries(baseUrl: String, series: StumpSeriesEntry)
    -> [StumpMediaCatalogEntry]
  {
    (media ?? []).compactMap {
      $0.toCatalogEntry(
        baseUrl: baseUrl, series: series,
        seriesPublishers: stumpFacetNames(metadata?.publisher),
        seriesGenres: stumpFacetNames(metadata?.genres),
        seriesTags: stumpTagFacetNames(tags))
    }
  }
}
extension StumpMediaProgressDto {
  public func toReadingProgress(itemId: String, pageCount: Int?) -> ReadingProgress? {
    let completed = (readHistory ?? []).compactMap { toServerEpochMillisOrNull($0.completedAt) }
      .max()
    if let active = readProgress {
      let updated = toServerEpochMillisOrNull(active.updatedAt)
      if let completed, !(updated.map { $0 > completed } ?? false) {
        return finishedStumpProgress(itemId: itemId, pageCount: pageCount, updated: completed)
      }
      let page = active.page.map { max(stumpPreviousPage($0), 0) }
      let fraction = active.percentageCompleted?.content.flatMap(Double.init).map { percent in
        let finalPage = pageCount.map { $0 > 0 && (active.page ?? 0) >= $0 } ?? false
        let value = percent > 1 || (percent == 1 && !finalPage) ? percent / 100 : percent
        // Kotlin coerceIn leaves NaN alone.
        return value < 0 ? 0 : (value > 1 ? 1 : value)
      }
      let finished =
        (fraction.map { $0 >= 0.999 } ?? false)
        || (pageCount.map { $0 > 0 && (active.page ?? 0) >= $0 } ?? false)
      return ReadingProgress(
        itemId: itemId, locatorType: .PAGE,
        page: finished ? (pageCount.map { max(stumpPreviousPage($0), 0) } ?? page) : page,
        percent: finished ? 1 : fraction, isFinished: finished, updatedAtEpochMillis: updated)
    }
    return completed.map {
      finishedStumpProgress(itemId: itemId, pageCount: pageCount, updated: $0)
    }
  }
}
private func finishedStumpProgress(itemId: String, pageCount: Int?, updated: Int64)
  -> ReadingProgress
{
  ReadingProgress(
    itemId: itemId, locatorType: .PAGE,
    page: pageCount.map { max(stumpPreviousPage($0), 0) }, percent: 1,
    isFinished: true, updatedAtEpochMillis: updated)
}
// Kotlin Int arithmetic wraps at 32 bits.
func stumpPreviousPage(_ value: Int) -> Int { Int(Int32(truncatingIfNeeded: value) &- 1) }
func stumpNextPage(_ value: Int) -> Int { Int(Int32(truncatingIfNeeded: value) &+ 1) }
extension StumpMediaNodeDto {
  public func toCatalogEntry(
    baseUrl: String, series: StumpSeriesEntry,
    seriesPublishers: [String], seriesGenres: [String],
    seriesTags: [String]
  ) -> StumpMediaCatalogEntry? {
    guard let id = nonblank(id), let format = toReadableFormatTypeOrNull(`extension`),
      format.isComicReaderFormat()
    else { return nil }
    let title = nonblank(metadata?.title) ?? nonblank(resolvedName) ?? series.title
    let count = metadata?.pageCount ?? pages
    let publishers = stumpFacetNames(metadata?.publisher)
    let genres = stumpFacetNames(metadata?.genres)
    let tags = stumpTagFacetNames(tags)
    let item = ReadableItem(
      id: SourceType.STUMP.remoteItemId(id), sourceType: .STUMP,
      libraryId: SourceType.STUMP.remoteLibraryId(series.libraryId), remoteId: id,
      remoteFileType: series.id, title: title, format: format, kind: .COMIC,
      pageCount: count.flatMap { $0 > 0 ? $0 : nil },
      coverUrl: absoluteStumpUrl(thumbnail?.url, baseUrl: baseUrl), seriesCoverUrl: series.coverUrl,
      description: nonblank(metadata?.summary),
      publishedYear: metadata?.year.flatMap { isPlausiblePublishedYear($0) ? $0 : nil },
      comicMetadata: ComicMetadata(
        series: series.title,
        issueTitle: textEquals(title, series.title) ? nil : title,
        volume: metadata?.volume?.displayString, issueNumber: metadata?.number?.displayString,
        publishers: publishers.isEmpty ? seriesPublishers : publishers,
        genres: genres.isEmpty ? seriesGenres : genres,
        tags: tags.isEmpty ? seriesTags : tags, languages: stumpFacetNames(metadata?.language)))
    let progress = StumpMediaProgressDto(
      id: id, pages: pages, readProgress: readProgress,
      readHistory: readHistory
    )
    .toReadingProgress(itemId: item.id, pageCount: item.pageCount)
    return StumpMediaCatalogEntry(
      item: item, progress: progress, isExplicitUnreadReset: progress == nil)
  }
}
func stumpTrimSlashes(_ value: String) -> String {
  String(value.reversed().drop(while: { $0 == "/" }).reversed())
}
private func absoluteStumpUrl(_ value: String?, baseUrl: String) -> String? {
  guard let value = nonblank(value) else { return nil }
  let lower = rootLower(value)
  if literalPrefix(lower, "http://") || literalPrefix(lower, "https://") { return value }
  return stumpTrimSlashes(baseUrl) + (literalPrefix(value, "/") ? "" : "/") + value
}
private func stumpFacetNames(_ value: String?) -> [String] {
  nonblank(value.map(trimmed)).map { [$0] } ?? []
}
private func stumpFacetNames(_ values: [String]?) -> [String] {
  distinctBy((values ?? []).compactMap { nonblank(trimmed($0)) }) { textKey(rootLower($0)) }
}
private func stumpTagFacetNames(_ values: [StumpTagDto]?) -> [String] {
  stumpFacetNames((values ?? []).compactMap(\.name))
}
extension StumpJSON {
  var displayString: String? { nonblank(content ?? (try? stumpWireJSON())) }
}
