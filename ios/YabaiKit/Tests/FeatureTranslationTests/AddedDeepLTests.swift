import CoreModel
import Foundation
import Testing

@testable import FeatureTranslation

struct AddedDeepLTests {
  @Test(arguments: [401, 403, 456, 429, 500, 502, 503, 504, 529, 400, 404, 301])
  func addedEveryHTTPStatusMapping(_ status: Int) async throws {
    let fixture = HTTPFixture { _ in StubReply("invalid JSON", status: status) }
    let expected: DeepLFailure =
      [401, 403].contains(status)
      ? .KeyRefused
      : status == 456
        ? .LimitReached : [429, 500, 502, 503, 504, 529].contains(status) ? .Unreachable : .Other
    try await assertFailure(expected) {
      _ = try await DeepLClient(httpClient: fixture.session).usage(key: "k")
    }
  }
  @Test func addedFailingBufferedErrorBodyIsUnreachable() async throws {
    let fixture = HTTPFixture { _ in
      var reply = StubReply("partial error body", status: 401)
      reply.bodyError = URLError(.networkConnectionLost)
      return reply
    }
    try await assertFailure(.Unreachable) {
      _ = try await DeepLClient(httpClient: fixture.session).usage(key: "k")
    }
  }
  @Test(arguments: ["abc", "abc:fx"])
  func addedRequestBodyFieldsNilContextHeadersAndURLs(_ key: String) async throws {
    let fixture = HTTPFixture { _ in StubReply(#"{"translations":[{"text":"translated"}]}"#) }
    _ = try await DeepLClient(httpClient: fixture.session).translate(
      key: key, texts: ["selected"], from: "no", to: "pt")
    let request = try #require(fixture.requests.first)
    let body = try #require(
      try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any])
    #expect(Set(body.keys) == ["text", "source_lang", "target_lang"])
    #expect(body["text"] as? [String] == ["selected"])
    #expect(body["source_lang"] as? String == "NB")
    #expect(body["target_lang"] as? String == "PT-BR")
    #expect(request.httpMethod == "POST")
    #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "DeepL-Auth-Key \(key)")
    #expect(
      request.url?.absoluteString
        == (key == "abc"
          ? "https://api.deepl.com/v2/translate" : "https://api-free.deepl.com/v2/translate"))
  }
  @Test func addedURLErrorMapsToUnreachable() async throws {
    let fixture = HTTPFixture { _ in throw URLError(.timedOut) }
    try await assertFailure(.Unreachable) {
      _ = try await DeepLClient(httpClient: fixture.session).usage(key: "k")
    }
  }
  @Test func addedCancelledURLRequestSurfacesCancellation() async throws {
    let fixture = HTTPFixture { _ in
      var reply = StubReply()
      reply.hang = true
      return reply
    }
    let task = Task { try await DeepLClient(httpClient: fixture.session).usage(key: "k") }
    try await eventually { fixture.requests.count == 1 }
    task.cancel()
    await #expect(throws: CancellationError.self) { _ = try await task.value }
  }
  @Test func addedURLCancellationWithoutTaskFlagIsAlsoCancellation() async throws {
    let fixture = HTTPFixture { _ in throw URLError(.cancelled) }
    await #expect(throws: CancellationError.self) {
      _ = try await DeepLClient(httpClient: fixture.session).usage(key: "k")
    }
  }
  @Test(arguments: ["not JSON", #"{"character_count":null}"#, #"{"character_count":"bad"}"#])
  func addedUndecodableUsageIsNotADeepLError(_ body: String) async throws {
    let fixture = HTTPFixture { _ in StubReply(body) }
    do {
      _ = try await DeepLClient(httpClient: fixture.session).usage(key: "k")
      Issue.record("Expected decoding error")
    } catch {
      #expect(error is DecodingError)
      #expect(!(error is DeepLException))
    }
  }
  @Test func addedDecodingFailureDoesNotFallBackToDevice() async throws {
    let fixture = HTTPFixture { _ in StubReply(#"{"translations":[{"text":null}]}"#) }
    let setup = TestSetup(
      engine: FakeEngine(["en", "ru"]),
      preferences: TranslationPreferences(targetLanguage: "ru", provider: .DeepL),
      client: DeepLClient(httpClient: fixture.session), keys: MemoryKeys("k"))
    defer { setup.scope.cancel() }
    setup.session.open(selection: word)
    try await waitPhase(setup.session, .Failed(.Translate))
    #expect(setup.engine.translated.isEmpty)
  }
  @Test func addedResponseDefaultsAndAnswerCount() async throws {
    let fixture = HTTPFixture { _ in StubReply(#"{"unknown":true}"#) }
    let client = DeepLClient(httpClient: fixture.session)
    #expect(try await client.usage(key: "k") == DeepLUsage(used: 0, limit: 0))
    #expect(try await client.translate(key: "k", texts: [], from: "en", to: "ru") == [])
    try await assertFailure(.Other) {
      _ = try await client.translate(key: "k", texts: ["word"], from: "en", to: "ru")
    }
  }
  @Test func addedKeyHintUsesUTF16AndFreeSuffixIsCaseSensitive() {
    #expect(DeepLAccount.keyHint("abcdef") == "••••cdef")
    #expect(DeepLAccount.keyHint("abcdef:fx") == "••••cdef:fx")
    #expect(DeepLAccount.keyHint("éxyza") == "••••xyza")
    #expect(DeepLClient.isFreeKey("  abc:fx\n"))
    #expect(!DeepLClient.isFreeKey("abc:FX"))
  }
}
