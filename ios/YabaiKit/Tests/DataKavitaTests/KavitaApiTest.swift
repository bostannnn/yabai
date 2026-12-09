import CoreModel
import Foundation
import Testing

@testable import DataKavita

struct KavitaApiTest {
  @Test("login unauthorized reports login rejection") func loginRejected() async throws {
    let http = HTTPFixture { _ in StubReply(#"{"message":"invalid-login"}"#, status: 401) }
    await #expect(throws: KavitaUnauthorizedException(KAVITA_LOGIN_REJECTED_MESSAGE)) {
      try await http.api.login(username: "reader", password: "wrong")
    }
    expectRequest(
      http.requests.single(), "POST", "http://kavita.example/api/Account/login",
      body: #"{"username":"reader","password":"wrong"}"#, token: nil)
  }
  @Test("refresh session unauthorized reports refresh token rejection") func refreshRejected()
    async throws
  {
    let http = HTTPFixture { _ in StubReply(#"{"message":"invalid-token"}"#, status: 401) }
    await #expect(throws: KavitaUnauthorizedException(KAVITA_REFRESH_TOKEN_REJECTED_MESSAGE)) {
      try await http.api.refreshSession(
        refreshToken: "stale-refresh", accessToken: "still-valid-access", apiKey: "api-key")
    }
    expectRequest(
      http.requests.single(), "POST", "http://kavita.example/api/Account/refresh-token",
      body: #"{"token":"still-valid-access","refreshToken":"stale-refresh"}"#, token: nil)
  }
  @Test("api key sign-in posts the key and reads the new tokens") func keyLogin() async throws {
    let http = HTTPFixture { _ in
      StubReply(#"{"username":"reader","token":"key-access","refreshToken":"key-refresh"}"#)
    }
    let session = try await http.api.loginWithApiKey(apiKey: "api-key")
    expectRequest(
      http.requests.single(), "POST",
      "http://kavita.example/api/Plugin/authenticate?apiKey=api-key&pluginName=yabai", token: nil)
    #expect(
      session
        == KavitaSession(accessToken: "key-access", refreshToken: "key-refresh", apiKey: "api-key"))
  }
  @Test("api key sign-in unauthorized reports the key rejection") func keyRejected() async throws {
    let http = HTTPFixture { _ in StubReply(status: 401) }
    await #expect(throws: KavitaUnauthorizedException(KAVITA_API_KEY_REJECTED_MESSAGE)) {
      try await http.api.loginWithApiKey(apiKey: "revoked-key")
    }
  }
  @Test("cover download problem response is summarized for users") func problemDetails()
    async throws
  {
    let http = HTTPFixture { _ in
      StubReply(
        #"{"type":"https://tools.ietf.org/html/rfc9110#section-15.5.5","title":"Not Found","status":404,"traceId":"00-test"}"#,
        status: 404)
    }
    await #expect(throws: KavitaError("Kavita request failed (404 Not Found).")) {
      try await http.api.downloadCover(
        accessToken: "access",
        coverUrl: "http://kavita.example/api/Image/chapter-cover?chapterId=1", apiKey: "api-key")
    }
    expectRequest(
      http.requests.single(), "GET", "http://kavita.example/api/Image/chapter-cover?chapterId=1",
      token: "access")
    #expect(http.requests.single().value(forHTTPHeaderField: "x-api-key") == "api-key")
  }
  @Test(
    "series detail uses bounded supplemental chapter info for missing-title production format mapping"
  ) func supplemental() async throws {
    let http = HTTPFixture { request in
      switch request.url?.path {
      case "/api/Series/series-detail":
        #expect(request.query("seriesId") == "12")
        return StubReply(#"{"chapters":[{"id":21,"pages":22}]}"#)
      case "/api/Reader/chapter-info":
        #expect(request.query("chapterId") == "21")
        #expect(request.query("includeDimensions") == "true")
        return StubReply(#"{"pageDimensions":[{"fileName":"Invincible 001.cbr"}]}"#)
      default: throw KavitaError("Unexpected path")
      }
    }
    let entries = try await http.api.getSeriesDetail(accessToken: "token", series: sampleSeries())
    #expect(http.requests.filter { $0.url?.path == "/api/Reader/chapter-info" }.count == 1)
    #expect(entries.single().item.format == .CBR)
  }
  @Test("series detail caps supplemental chapter info requests for unresolved titles")
  func supplementalCap() async throws {
    let chapters = (1...60).map { "{\"id\":\($0),\"pages\":22}" }.joined(separator: ",")
    let http = HTTPFixture { request in
      switch request.url?.path {
      case "/api/Series/series-detail": return StubReply("{\"chapters\":[\(chapters)]}")
      case "/api/Reader/chapter-info":
        #expect(request.query("includeDimensions") == "true")
        return StubReply(
          "{\"pageDimensions\":[{\"fileName\":\"Invincible \(request.query("chapterId") ?? "").cbr\"}]}"
        )
      default: throw KavitaError("Unexpected path")
      }
    }
    let entries = try await http.api.getSeriesDetail(accessToken: "token", series: sampleSeries())
    #expect(http.requests.filter { $0.url?.path == "/api/Reader/chapter-info" }.count == 50)
    #expect(entries.count == 60)
    #expect(entries.first { $0.item.remoteId == "50" }?.item.format == .CBR)
    #expect(entries.first { $0.item.remoteId == "51" }?.item.format == .CBZ)
  }
  @Test(
    "series detail uses chapter files for titled production format mapping without supplemental request"
  ) func chapterFiles() async throws {
    let http = HTTPFixture { request in
      switch request.url?.path {
      case "/api/Series/series-detail":
        return StubReply(
          #"{"chapters":[{"id":21,"title":"Issue 1","pages":22,"files":[{"filePath":"/comics/Invincible 001.cbr","format":1}]}]}"#
        )
      case "/api/Reader/chapter-info": return StubReply("{}")
      default: throw KavitaError("Unexpected path")
      }
    }
    let entries = try await http.api.getSeriesDetail(accessToken: "token", series: sampleSeries())
    let infoRequests = http.requests.filter { $0.url?.path == "/api/Reader/chapter-info" }
    #expect(infoRequests.isEmpty)
    #expect(entries.single().item.format == .CBR)
  }
  @Test("chapter info no-content response maps to empty dto") func noContent() async throws {
    let http = HTTPFixture { request in
      expectRequest(
        request, "GET",
        "http://kavita.example/api/Reader/chapter-info?chapterId=42&includeDimensions=false")
      return StubReply(status: 204)
    }
    let info = try await http.api.getChapterInfo(accessToken: "token", chapterId: "42")
    #expect(info == KavitaChapterInfoDto())
  }
}
func sampleSeries(format: FormatType = .CBZ) -> KavitaSeriesEntry {
  KavitaSeriesEntry(
    id: "12", libraryId: "5", title: "Invincible", format: format, addedAtEpochMillis: nil,
    coverUrl: nil)
}
