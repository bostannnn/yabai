import CoreModel
import Foundation

@testable import DataStump

extension StumpLoginRequestDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpLoginRequestDto")
    self.init(
      username: try fixture.value("username", String.self),
      password: try fixture.value("password", String.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpLoginRequestDto",
      [
        ("username", self.`username`.fixtureJSON),
        ("password", self.`password`.fixtureJSON),
      ])
  }
}
extension StumpLoginResponseDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpLoginResponseDto")
    self.init(
      accessToken: try fixture.value("accessToken", String?.self),
      refreshToken: try fixture.value("refreshToken", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpLoginResponseDto",
      [
        ("accessToken", self.`accessToken`.fixtureJSON),
        ("refreshToken", self.`refreshToken`.fixtureJSON),
      ])
  }
}
extension StumpRefreshTokenResponseDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpRefreshTokenResponseDto")
    self.init(
      accessToken: try fixture.value("accessToken", String?.self),
      refreshToken: try fixture.value("refreshToken", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpRefreshTokenResponseDto",
      [
        ("accessToken", self.`accessToken`.fixtureJSON),
        ("refreshToken", self.`refreshToken`.fixtureJSON),
      ])
  }
}
extension StumpGraphQlRequestDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpGraphQlRequestDto")
    self.init(
      query: try fixture.value("query", String.self),
      variables: try fixture.value("variables", StumpJSON.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpGraphQlRequestDto",
      [
        ("query", self.`query`.fixtureJSON),
        ("variables", self.`variables`.fixtureJSON),
      ])
  }
}
extension StumpGraphQlResponseDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpGraphQlResponseDto")
    self.init(
      data: try fixture.value("data", StumpJSON?.self),
      errors: try fixture.value("errors", [StumpGraphQlErrorDto]?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpGraphQlResponseDto",
      [
        ("data", self.`data`.fixtureJSON),
        ("errors", self.`errors`.fixtureJSON),
      ])
  }
}
extension StumpGraphQlErrorDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpGraphQlErrorDto")
    self.init(
      message: try fixture.value("message", String?.self),
      path: try fixture.value("path", [StumpJSON]?.self),
      extensions: try fixture.value("extensions", StumpJSON?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpGraphQlErrorDto",
      [
        ("message", self.`message`.fixtureJSON),
        ("path", self.`path`.fixtureJSON),
        ("extensions", self.`extensions`.fixtureJSON),
      ])
  }
}
extension StumpLibrariesQueryData: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpLibrariesQueryData")
    self.init(
      libraries: try fixture.value("libraries", StumpLibraryConnectionDto?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpLibrariesQueryData",
      [
        ("libraries", self.`libraries`.fixtureJSON)
      ])
  }
}
extension StumpLibraryConnectionDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpLibraryConnectionDto")
    self.init(
      nodes: try fixture.value("nodes", [StumpLibraryNodeDto]?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpLibraryConnectionDto",
      [
        ("nodes", self.`nodes`.fixtureJSON)
      ])
  }
}
extension StumpLibraryNodeDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpLibraryNodeDto")
    self.init(
      id: try fixture.value("id", String?.self),
      name: try fixture.value("name", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpLibraryNodeDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("name", self.`name`.fixtureJSON),
      ])
  }
}
extension StumpSeriesQueryData: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpSeriesQueryData")
    self.init(
      series: try fixture.value("series", StumpSeriesConnectionDto?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpSeriesQueryData",
      [
        ("series", self.`series`.fixtureJSON)
      ])
  }
}
extension StumpSeriesConnectionDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpSeriesConnectionDto")
    self.init(
      nodes: try fixture.value("nodes", [StumpSeriesNodeDto]?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpSeriesConnectionDto",
      [
        ("nodes", self.`nodes`.fixtureJSON)
      ])
  }
}
extension StumpSeriesNodeDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpSeriesNodeDto")
    self.init(
      id: try fixture.value("id", String?.self),
      resolvedName: try fixture.value("resolvedName", String?.self),
      thumbnail: try fixture.value("thumbnail", StumpImageRefDto?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpSeriesNodeDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("resolvedName", self.`resolvedName`.fixtureJSON),
        ("thumbnail", self.`thumbnail`.fixtureJSON),
      ])
  }
}
extension StumpSeriesDetailQueryData: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpSeriesDetailQueryData")
    self.init(
      seriesById: try fixture.value("seriesById", StumpSeriesDetailDto?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpSeriesDetailQueryData",
      [
        ("seriesById", self.`seriesById`.fixtureJSON)
      ])
  }
}
extension StumpSeriesDetailDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpSeriesDetailDto")
    self.init(
      id: try fixture.value("id", String?.self),
      resolvedName: try fixture.value("resolvedName", String?.self),
      metadata: try fixture.value("metadata", StumpSeriesMetadataDto?.self),
      tags: try fixture.value("tags", [StumpTagDto]?.self),
      media: try fixture.value("media", [StumpMediaNodeDto]?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpSeriesDetailDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("resolvedName", self.`resolvedName`.fixtureJSON),
        ("metadata", self.`metadata`.fixtureJSON),
        ("tags", self.`tags`.fixtureJSON),
        ("media", self.`media`.fixtureJSON),
      ])
  }
}
extension StumpMediaProgressQueryData: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpMediaProgressQueryData")
    self.init(
      mediaById: try fixture.value("mediaById", StumpMediaProgressDto?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpMediaProgressQueryData",
      [
        ("mediaById", self.`mediaById`.fixtureJSON)
      ])
  }
}
extension StumpMediaProgressDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpMediaProgressDto")
    self.init(
      id: try fixture.value("id", String?.self),
      pages: try fixture.value("pages", Int?.self),
      readProgress: try fixture.value("readProgress", StumpActiveReadingSessionDto?.self),
      readHistory: try fixture.value("readHistory", [StumpFinishedReadingSessionDto]?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpMediaProgressDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("pages", self.`pages`.fixtureJSON),
        ("readProgress", self.`readProgress`.fixtureJSON),
        ("readHistory", self.`readHistory`.fixtureJSON),
      ])
  }
}
extension StumpMediaNodeDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpMediaNodeDto")
    self.init(
      id: try fixture.value("id", String?.self),
      resolvedName: try fixture.value("resolvedName", String?.self),
      extension: try fixture.value("extension", String?.self),
      pages: try fixture.value("pages", Int?.self),
      thumbnail: try fixture.value("thumbnail", StumpImageRefDto?.self),
      metadata: try fixture.value("metadata", StumpMediaMetadataDto?.self),
      tags: try fixture.value("tags", [StumpTagDto]?.self),
      readProgress: try fixture.value("readProgress", StumpActiveReadingSessionDto?.self),
      readHistory: try fixture.value("readHistory", [StumpFinishedReadingSessionDto]?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpMediaNodeDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("resolvedName", self.`resolvedName`.fixtureJSON),
        ("extension", self.`extension`.fixtureJSON),
        ("pages", self.`pages`.fixtureJSON),
        ("thumbnail", self.`thumbnail`.fixtureJSON),
        ("metadata", self.`metadata`.fixtureJSON),
        ("tags", self.`tags`.fixtureJSON),
        ("readProgress", self.`readProgress`.fixtureJSON),
        ("readHistory", self.`readHistory`.fixtureJSON),
      ])
  }
}
extension StumpMediaMetadataDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpMediaMetadataDto")
    self.init(
      summary: try fixture.value("summary", String?.self),
      title: try fixture.value("title", String?.self),
      volume: try fixture.value("volume", StumpJSON?.self),
      number: try fixture.value("number", StumpJSON?.self),
      pageCount: try fixture.value("pageCount", Int?.self),
      publisher: try fixture.value("publisher", String?.self),
      genres: try fixture.value("genres", [String]?.self),
      language: try fixture.value("language", String?.self),
      year: try fixture.value("year", Int?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpMediaMetadataDto",
      [
        ("summary", self.`summary`.fixtureJSON),
        ("title", self.`title`.fixtureJSON),
        ("volume", self.`volume`.fixtureJSON),
        ("number", self.`number`.fixtureJSON),
        ("pageCount", self.`pageCount`.fixtureJSON),
        ("publisher", self.`publisher`.fixtureJSON),
        ("genres", self.`genres`.fixtureJSON),
        ("language", self.`language`.fixtureJSON),
        ("year", self.`year`.fixtureJSON),
      ])
  }
}
extension StumpSeriesMetadataDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpSeriesMetadataDto")
    self.init(
      publisher: try fixture.value("publisher", String?.self),
      genres: try fixture.value("genres", [String]?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpSeriesMetadataDto",
      [
        ("publisher", self.`publisher`.fixtureJSON),
        ("genres", self.`genres`.fixtureJSON),
      ])
  }
}
extension StumpTagDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpTagDto")
    self.init(
      name: try fixture.value("name", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpTagDto",
      [
        ("name", self.`name`.fixtureJSON)
      ])
  }
}
extension StumpImageRefDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpImageRefDto")
    self.init(
      url: try fixture.value("url", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpImageRefDto",
      [
        ("url", self.`url`.fixtureJSON)
      ])
  }
}
extension StumpActiveReadingSessionDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpActiveReadingSessionDto")
    self.init(
      page: try fixture.value("page", Int?.self),
      percentageCompleted: try fixture.value("percentageCompleted", StumpJSON?.self),
      updatedAt: try fixture.value("updatedAt", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpActiveReadingSessionDto",
      [
        ("page", self.`page`.fixtureJSON),
        ("percentageCompleted", self.`percentageCompleted`.fixtureJSON),
        ("updatedAt", self.`updatedAt`.fixtureJSON),
      ])
  }
}
extension StumpFinishedReadingSessionDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpFinishedReadingSessionDto")
    self.init(
      completedAt: try fixture.value("completedAt", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpFinishedReadingSessionDto",
      [
        ("completedAt", self.`completedAt`.fixtureJSON)
      ])
  }
}
extension StumpSession: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpSession")
    self.init(
      accessToken: try fixture.value("accessToken", String.self),
      refreshToken: try fixture.value("refreshToken", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpSession",
      [
        ("accessToken", self.`accessToken`.fixtureJSON),
        ("refreshToken", self.`refreshToken`.fixtureJSON),
      ])
  }
}
extension StumpSeriesEntry: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpSeriesEntry")
    self.init(
      id: try fixture.value("id", String.self),
      libraryId: try fixture.value("libraryId", String.self),
      title: try fixture.value("title", String.self),
      coverUrl: try fixture.value("coverUrl", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpSeriesEntry",
      [
        ("id", self.`id`.fixtureJSON),
        ("libraryId", self.`libraryId`.fixtureJSON),
        ("title", self.`title`.fixtureJSON),
        ("coverUrl", self.`coverUrl`.fixtureJSON),
      ])
  }
}
extension StumpMediaCatalogEntry: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpMediaCatalogEntry")
    self.init(
      item: try fixture.value("item", ReadableItem.self),
      progress: try fixture.value("progress", ReadingProgress?.self),
      isExplicitUnreadReset: try fixture.value("isExplicitUnreadReset", Bool.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpMediaCatalogEntry",
      [
        ("item", self.`item`.fixtureJSON),
        ("progress", self.`progress`.fixtureJSON),
        ("isExplicitUnreadReset", self.`isExplicitUnreadReset`.fixtureJSON),
      ])
  }
}
extension StumpSeriesDetailResult: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpSeriesDetailResult")
    self.init(
      entries: try fixture.value("entries", [StumpMediaCatalogEntry].self),
      errors: try fixture.value("errors", [StumpGraphQlErrorDetail].self),
      isIncomplete: try fixture.value("isIncomplete", Bool.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpSeriesDetailResult",
      [
        ("entries", self.`entries`.fixtureJSON),
        ("errors", self.`errors`.fixtureJSON),
        ("isIncomplete", self.`isIncomplete`.fixtureJSON),
      ])
  }
}
extension StumpGraphQlErrorDetail: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpGraphQlErrorDetail")
    self.init(
      message: try fixture.value("message", String.self),
      path: try fixture.value("path", [String].self),
      extensionCode: try fixture.value("extensionCode", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpGraphQlErrorDetail",
      [
        ("message", self.`message`.fixtureJSON),
        ("path", self.`path`.fixtureJSON),
        ("extensionCode", self.`extensionCode`.fixtureJSON),
      ])
  }
}
extension StumpGraphQlDecodedResponse: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("StumpGraphQlDecodedResponse")
    self.init(
      data: try fixture.value("data", StumpJSON.self),
      errors: try fixture.value("errors", [StumpGraphQlErrorDetail].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "StumpGraphQlDecodedResponse",
      [
        ("data", self.`data`.fixtureJSON),
        ("errors", self.`errors`.fixtureJSON),
      ])
  }
}
extension StumpJSON: FixtureValue {
  init(fixture: FixtureJSON) throws {
    if fixture == .object([("type", .string("JsonNull"))]) {
      self = .null
    } else {
      self = try Self.parse(Data(fixture.description.utf8))
    }
  }
  var fixtureJSON: FixtureJSON {
    switch self {
    case .null: .null
    case .bool(let v): .bool(v)
    case .string(let v): .string(v)
    case .number(let v): .number(v)
    case .array(let v): .array(v.map(\.fixtureJSON))
    case .object(let v): .object(v.map { ($0.0, $0.1.fixtureJSON) })
    }
  }
}
