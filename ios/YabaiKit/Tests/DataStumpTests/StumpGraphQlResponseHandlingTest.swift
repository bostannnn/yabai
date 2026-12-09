import Testing

@testable import DataStump

struct StumpGraphQlResponseHandlingTest {
  @Test("strict response handling rejects graphql errors")
  func strictResponseHandlingRejectsGraphqlErrors() throws {
    let response = StumpGraphQlResponseDto(
      data: .object([("seriesById", .null)]),
      errors: [
        StumpGraphQlErrorDto(
          message: "thumbnail resolver failed",
          path: [.string("seriesById"), .string("media"), .number("0"), .string("thumbnail")])
      ])
    do {
      _ = try response.requireGraphQlData()
      Issue.record("Expected StumpGraphQlException")
    } catch let error as StumpGraphQlException {
      #expect(error.message == "seriesById.media.0.thumbnail: thumbnail resolver failed")
    }
  }
  @Test("partial response handling preserves data and reports graphql errors")
  func partialResponseHandlingPreservesDataAndReportsGraphqlErrors() throws {
    let data = StumpJSON.object([("seriesById", .null)])
    let response = StumpGraphQlResponseDto(
      data: data,
      errors: [
        StumpGraphQlErrorDto(
          message: "read history resolver failed",
          path: [.string("seriesById"), .string("media"), .number("1"), .string("readHistory")])
      ])
    let result = try response.requireGraphQlData(allowPartialData: true)
    #expect(result.data == data)  // Swift JSON is a value; Kotlin's assertSame becomes equality.
    #expect(result.errors.count == 1)
    #expect(
      result.errors.first?.displayMessage
        == "seriesById.media.1.readHistory: read history resolver failed")
  }
  @Test("partial response handling still treats auth errors as unauthorized")
  func partialResponseHandlingStillTreatsAuthErrorsAsUnauthorized() throws {
    let response = StumpGraphQlResponseDto(
      data: .object([("seriesById", .null)]),
      errors: [StumpGraphQlErrorDto(message: "not authenticated")])
    #expect(throws: StumpUnauthorizedException.self) {
      try response.requireGraphQlData(allowPartialData: true)
    }
  }
  @Test("partial response handling treats auth extension codes as unauthorized")
  func partialResponseHandlingTreatsAuthExtensionCodesAsUnauthorized() throws {
    let response = StumpGraphQlResponseDto(
      data: .object([("seriesById", .null)]),
      errors: [
        StumpGraphQlErrorDto(
          message: "resolver failed",
          extensions: .object([("code", .string("UNAUTHENTICATED"))]))
      ])
    #expect(throws: StumpUnauthorizedException.self) {
      try response.requireGraphQlData(allowPartialData: true)
    }
  }
}
