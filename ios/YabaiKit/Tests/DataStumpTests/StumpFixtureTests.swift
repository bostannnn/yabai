import CoreModel
import CoreNetwork
import Foundation
import Testing

@testable import DataStump

struct StumpFixtureTests {
  @Test func dtos() throws {
    try runFixtures(
      "dtos",
      handlers: [
        "StumpLoginResponseDto.toSession": {
          try decode(StumpLoginResponseDto.self, $0).toSession().fixtureJSON
        },
        "StumpRefreshTokenResponseDto.toSession": {
          try decode(StumpRefreshTokenResponseDto.self, $0).toSession().fixtureJSON
        },
        "StumpLibraryNodeDto.toDomain": {
          try decode(StumpLibraryNodeDto.self, $0).toDomain().fixtureJSON
        },
        "StumpSeriesNodeDto.toEntry": {
          try decode(StumpSeriesNodeDto.self, $0).toEntry(
            baseUrl: $0.value("baseUrl"), libraryId: $0.value("libraryId")
          ).fixtureJSON
        },
        "StumpMediaNodeDto.toCatalogEntry": mediaEntry,
        "StumpSeriesDetailDto.toCatalogEntries": {
          try decode(StumpSeriesDetailDto.self, $0).toCatalogEntries(
            baseUrl: $0.value("baseUrl"), series: $0.value("series")
          ).fixtureJSON
        },
        "StumpMediaMetadataDto.encode": {
          let value: StumpMediaMetadataDto = try $0.value("value")
          // The wire encoder retains declaration order and distinguishes nil from JsonNull.
          return try value.stumpWireJSON().fixtureJSON
        },
      ])
  }
  @Test func progress() throws {
    try runFixtures(
      "progress",
      handlers: [
        "StumpMediaProgressDto.toReadingProgress": {
          try decode(StumpMediaProgressDto.self, $0).toReadingProgress(
            itemId: $0.value("itemId"), pageCount: $0.value("pageCount")
          ).fixtureJSON
        },
        "StumpMediaNodeDto.toCatalogEntry": mediaEntry,
      ])
  }
  @Test func graphql() throws {
    try runFixtures(
      "graphql",
      handlers: [
        "StumpGraphQlResponseDto.requireGraphQlData": {
          try decode(StumpGraphQlResponseDto.self, $0).requireGraphQlData(
            allowPartialData: $0.value("allowPartialData")
          ).fixtureJSON
        },
        "String.isUnauthorizedGraphQlMessage": {
          try isUnauthorizedGraphQlMessage($0.value("receiver")).fixtureJSON
        },
        "String.isUnauthorizedGraphQlExtensionCode": {
          try isUnauthorizedGraphQlExtensionCode($0.value("receiver")).fixtureJSON
        },
        "StumpGraphQlErrorDetail.displayMessage": {
          try $0.value("receiver", StumpGraphQlErrorDetail.self).displayMessage.fixtureJSON
        },
        "StumpGraphQlException": { throw StumpGraphQlException(errors: try $0.value("errors")) },
      ])
  }
  @Test func requests() async throws {
    let file = try #require(fixtureURL("requests"))
    let functions = try FixtureJSON.parse(Data(contentsOf: file)).field("functions").fields
    for (function, cases) in functions {
      for testCase in try cases.elements {
        let input = try testCase.field("input")
        let response = try input.field("response")
        let body: String = try response.value("body")
        let status: Int = try response.value("status")
        let http = HTTPFixture { _ in StubReply(body, status: status) }
        let api = KtorStumpApi(httpClient: http.session, baseUrl: try input.value("baseUrl"))
        let actual: FixtureJSON
        do { actual = try await callApi(function, api: api, input: input) } catch {
          actual = try fixtureError(error, input: input)
        }
        let label = "\(function) / \(try testCase.field("name"))"
        #expect(actual == (try testCase.field("output")), "\(label): \(actual)")
        let captured = FixtureJSON.array(
          http.requests.map { request in
            .object([
              ("method", request.httpMethod.fixtureJSON),
              ("url", request.url?.absoluteString.fixtureJSON ?? .null),
              ("body", request.bodyText.fixtureJSON),
              (
                "headers",
                .object(
                  ["Authorization", "Content-Type", "Accept"].map { key in
                    (key, request.value(forHTTPHeaderField: key).fixtureJSON)
                  })
              ),
            ])
          })
        #expect(
          captured == (try testCase.field("requests")), "\(label)\nSwift requests: \(captured)")
      }
    }
  }
}
private func decode<T: Decodable>(_ type: T.Type, _ input: FixtureJSON) throws -> T {
  let body: String = try input.value("body")
  return try stumpDecode(type, from: Data(body.utf8))
}
private func mediaEntry(_ input: FixtureJSON) throws -> FixtureJSON {
  try decode(StumpMediaNodeDto.self, input).toCatalogEntry(
    baseUrl: input.value("baseUrl"), series: input.value("series"),
    seriesPublishers: input.value("seriesPublishers"), seriesGenres: input.value("seriesGenres"),
    seriesTags: input.value("seriesTags")
  ).fixtureJSON
}
func callApi(_ function: String, api: any StumpApi, input: FixtureJSON) async throws -> FixtureJSON
{
  let unit = FixtureJSON.object([("type", .string("Unit"))])
  func token() throws -> String { try input.value("accessToken") }
  func media() throws -> String { try input.value("mediaId") }
  switch function {
  case "KtorStumpApi.login":
    return try await api.login(username: input.value("username"), password: input.value("password"))
      .fixtureJSON
  case "KtorStumpApi.refreshSession":
    return try await api.refreshSession(refreshToken: input.value("refreshToken")).fixtureJSON
  case "KtorStumpApi.getLibraries":
    return try await api.getLibraries(accessToken: token()).fixtureJSON
  case "KtorStumpApi.getSeries":
    return try await api.getSeries(accessToken: token(), libraryId: input.value("libraryId"))
      .fixtureJSON
  case "KtorStumpApi.getSeriesDetail":
    return try await api.getSeriesDetail(accessToken: token(), series: input.value("series"))
      .fixtureJSON
  case "KtorStumpApi.getSeriesDetailResult":
    return try await api.getSeriesDetailResult(accessToken: token(), series: input.value("series"))
      .fixtureJSON
  case "KtorStumpApi.getProgress":
    return try await api.getProgress(
      accessToken: token(), mediaId: media(), itemId: input.value("itemId"),
      pageCount: input.value("pageCount")
    ).fixtureJSON
  case "KtorStumpApi.updatePagedProgress":
    try await api.updatePagedProgress(
      accessToken: token(), mediaId: media(), pageIndex: input.value("pageIndex"))
    return unit
  case "KtorStumpApi.markMediaComplete":
    try await api.markMediaComplete(
      accessToken: token(), mediaId: media(), isComplete: input.value("isComplete"),
      pageIndex: input.value("pageIndex"))
    return unit
  case "KtorStumpApi.downloadPageImage":
    return try await api.downloadPageImage(
      accessToken: token(), mediaId: media(), pageIndex: input.value("pageIndex")
    ).fixtureJSON
  case "KtorStumpApi.downloadThumbnail":
    return try await api.downloadThumbnail(accessToken: token(), mediaId: media()).fixtureJSON
  case "KtorStumpApi.downloadSeriesThumbnail":
    return try await api.downloadSeriesThumbnail(
      accessToken: token(), seriesId: input.value("seriesId")
    ).fixtureJSON
  case "KtorStumpApi.downloadUrl":
    return try await api.downloadUrl(accessToken: token(), url: input.value("url")).fixtureJSON
  case "KtorStumpApi.downloadMediaFile":
    let destination = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: destination) }
    try await api.downloadMediaFile(
      accessToken: token(), mediaId: media(), destination: destination)
    return try Data(contentsOf: destination).fixtureJSON
  default: throw FixtureFailure("Unknown fixture function: \(function)")
  }
}
extension Data {
  var fixtureJSON: FixtureJSON { .array(map { .number(String($0)) }) }
}
