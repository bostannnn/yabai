import Foundation
import Testing
@testable import DataKavita

struct KavitaChapterSizeTest {
  @Test func chapterSizeUsesDownloadPathAndCredentials() async throws {
    let fixture = HTTPFixture { request in
      #expect(request.httpMethod == "GET")
      #expect(request.url?.path == "/books/api/Download/chapter-size")
      #expect(request.query("chapterId") == "42")
      #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer reader")
      #expect(request.value(forHTTPHeaderField: "x-api-key") == "test-key")
      #expect(request.query("apiKey") == "test-key")
      return StubReply(" 3000000000\n")
    }
    defer { withExtendedLifetime(fixture) {} }
    let api = KtorKavitaApi(httpClient: fixture.session, baseUrl: "https://kavita.example/books/")
    #expect(try await api.chapterSize(accessToken: "reader", chapterId: "42", apiKey: "test-key") == 3_000_000_000)
  }

  @Test func onlyPositiveBytesAndNoBlankKey() async throws {
    for reply in ["0", "-1", "unknown", "\"42\"", "null", "{}", "", "9223372036854775808"] {
      let fixture = HTTPFixture { request in
        #expect(request.query("apiKey") == nil)
        #expect(request.value(forHTTPHeaderField: "x-api-key") == nil)
        return StubReply(reply)
      }
      #expect(try await fixture.api.chapterSize(accessToken: "reader", chapterId: "42", apiKey: " ") == nil)
    }
  }

  @Test func rejectionReachesRenewal() async {
    let fixture = HTTPFixture { _ in StubReply("expired", status: 401) }
    await #expect(throws: KavitaUnauthorizedException.self) {
      try await fixture.api.chapterSize(accessToken: "reader", chapterId: "42", apiKey: nil)
    }
  }

  @Test func echoedBodyAndFailingURLCannotEscape() async {
    let key = UUID().uuidString
    for network in [true, false] {
      let fixture = HTTPFixture { request in
        if network {
          throw URLError(.cannotConnectToHost, userInfo: [NSURLErrorFailingURLErrorKey: request.url as Any])
        }
        return StubReply("{\"detail\":\"\(key)\"}", status: 500)
      }
      do {
        _ = try await fixture.api.chapterSize(accessToken: "reader", chapterId: "42", apiKey: key)
        Issue.record("Expected request failure")
      } catch {
        let diagnostic = String(reflecting: error) + error.localizedDescription + String(describing: (error as NSError).userInfo)
        let leaked = diagnostic.contains(key)
        #expect(!leaked)
        if network { #expect((error as? URLError)?.code == .cannotConnectToHost) }
      }
    }
  }
}
