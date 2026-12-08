import Foundation
import Testing

@testable import FeatureTranslation

struct DeepLClientTest {
  @Test("a free key goes to the free host with the word's sentence as context")
  func aFreeKeyGoesToTheFreeHostWithTheWordsSentenceAsContext() async throws {
    let fixture = HTTPFixture { _ in
      StubReply(
        #"{"translations":[{"detected_source_language":"EN","text":"неохотный"},{"text":"Ему не хотелось уходить."}]}"#
      )
    }
    let sentence = "He was reluctant to leave."
    let result = try await DeepLClient(httpClient: fixture.session).translate(
      key: "abc:fx", texts: ["reluctant", sentence], from: "en", to: "ru", context: sentence)
    #expect(result == ["неохотный", "Ему не хотелось уходить."])
    #expect(fixture.requests.count == 1)
    let request = try #require(fixture.requests.first)
    #expect(request.url?.absoluteString == "https://api-free.deepl.com/v2/translate")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "DeepL-Auth-Key abc:fx")
    #expect(request.bodyText.contains(#""source_lang":"EN""#))
    #expect(request.bodyText.contains(#""target_lang":"RU""#))
    #expect(request.bodyText.contains(#""context":"He was reluctant to leave.""#))
  }
  @Test("a pro key goes to the pro host, and English is written as American English")
  func aProKeyGoesToTheProHostAndEnglishIsWrittenAsAmericanEnglish() async throws {
    let fixture = HTTPFixture { _ in StubReply(#"{"translations":[{"text":"reluctant"}]}"#) }
    _ = try await DeepLClient(httpClient: fixture.session).translate(
      key: "abc", texts: ["неохотный"], from: "ru", to: "en")
    #expect(fixture.requests.count == 1)
    let request = try #require(fixture.requests.first)
    #expect(request.url?.absoluteString == "https://api.deepl.com/v2/translate")
    #expect(request.bodyText.contains(#""target_lang":"EN-US""#))
    #expect(!request.bodyText.contains("context"))
  }
  @Test("DeepL's answers become reasons") func deepLsAnswersBecomeReasons() async throws {
    let forbidden = HTTPFixture { _ in StubReply("{}", status: 403) }
    try await assertFailure(.KeyRefused) {
      _ = try await DeepLClient(httpClient: forbidden.session).usage(key: "k:fx")
    }
    let quota = HTTPFixture { _ in StubReply("{}", status: 456) }
    try await assertFailure(.LimitReached) {
      _ = try await DeepLClient(httpClient: quota.session).translate(
        key: "k", texts: ["a"], from: "en", to: "ru")
    }
    let offline = HTTPFixture { _ in throw URLError(.notConnectedToInternet) }
    try await assertFailure(.Unreachable) {
      _ = try await DeepLClient(httpClient: offline.session).usage(key: "k")
    }
    let unavailable = HTTPFixture { _ in StubReply("{}", status: 503) }
    try await assertFailure(.Unreachable) {
      _ = try await DeepLClient(httpClient: unavailable.session).usage(key: "k")
    }
  }
  @Test("a language DeepL lacks fails before asking") func aLanguageDeepLLacksFailsBeforeAsking()
    async throws
  {
    let fixture = HTTPFixture { _ in StubReply(#"{"translations":[{"text":"x"}]}"#) }
    try await assertFailure(.LanguageMissing) {
      _ = try await DeepLClient(httpClient: fixture.session).translate(
        key: "k", texts: ["שלום"], from: "he", to: "ru")
    }
    #expect(fixture.requests.isEmpty)
  }
  @Test("usage reads the month's characters") func usageReadsTheMonthsCharacters() async throws {
    let fixture = HTTPFixture { _ in
      StubReply(#"{"character_count":41200,"character_limit":500000}"#)
    }
    let usage = try await DeepLClient(httpClient: fixture.session).usage(key: "k:fx")
    #expect(usage == DeepLUsage(used: 41_200, limit: 500_000))
    #expect(fixture.requests.count == 1)
    #expect(fixture.requests.first?.url?.absoluteString == "https://api-free.deepl.com/v2/usage")
  }
  @Test("languages map to DeepL's codes") func languagesMapToDeepLsCodes() {
    #expect(DeepLLanguages.source("no") == "NB")
    #expect(DeepLLanguages.target("pt") == "PT-BR")
    #expect(DeepLLanguages.target("zh") == "ZH-HANS")
    #expect(DeepLLanguages.source("zh") == "ZH")
    #expect(!DeepLLanguages.supports("he"))
  }
}
