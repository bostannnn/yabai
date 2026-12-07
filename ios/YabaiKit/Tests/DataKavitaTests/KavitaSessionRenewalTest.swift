import CoreModel
import Foundation
import Testing

@testable import DataKavita

struct KavitaSessionRenewalTest {
  @Test("renewal uses the refresh token and keeps what the server left out") func refresh()
    async throws
  {
    let api = RenewalApi(
      refreshed: KavitaSession(accessToken: "fresh-access", refreshToken: nil, apiKey: nil))
    let renewed = try await api.renewSession(
      accessToken: "old-access", refreshToken: "old-refresh", apiKey: "api-key")
    #expect(
      renewed
        == KavitaSession(
          accessToken: "fresh-access", refreshToken: "old-refresh", apiKey: "api-key"))
    #expect(api.refreshTokens == ["old-refresh"])
    #expect(api.apiKeyLogins.isEmpty)
  }
  @Test("renewal signs in with the api key when the refresh token is turned down")
  func keyFallback() async throws {
    let api = RenewalApi(
      keySession: KavitaSession(
        accessToken: "key-access", refreshToken: "key-refresh", apiKey: "api-key"))
    let renewed = try await api.renewSession(
      accessToken: "expired-access", refreshToken: "stale-refresh", apiKey: "api-key")
    #expect(renewed.accessToken == "key-access")
    #expect(api.refreshTokens == ["stale-refresh"])
    #expect(api.apiKeyLogins == ["api-key"])
  }
  @Test("renewal without a refresh token goes straight to the api key") func keyOnly() async throws
  {
    let api = RenewalApi(
      keySession: KavitaSession(
        accessToken: "key-access", refreshToken: "key-refresh", apiKey: "api-key"))
    let renewed = try await api.renewSession(
      accessToken: "expired-access", refreshToken: nil, apiKey: "api-key")
    #expect(renewed.accessToken == "key-access")
    #expect(api.refreshTokens.isEmpty)
  }
  @Test("renewal asks to sign in again when the key is turned down too") func bothRejected()
    async throws
  {
    let api = RenewalApi()
    await #expect(throws: KavitaUnauthorizedException(KAVITA_REFRESH_TOKEN_REJECTED_MESSAGE)) {
      try await api.renewSession(
        accessToken: "expired-access", refreshToken: "stale-refresh", apiKey: "revoked-key")
    }
    #expect(api.apiKeyLogins == ["revoked-key"])
  }
  @Test("renewal without a key reports the refresh token") func missing() async throws {
    await #expect(throws: KavitaUnauthorizedException(KAVITA_REFRESH_TOKEN_MISSING_MESSAGE)) {
      try await RenewalApi().renewSession(
        accessToken: "expired-access", refreshToken: nil, apiKey: nil)
    }
  }
  @Test("token wants renewal once past half its life") func halfLife() {
    let issued: Int64 = 1_000_000
    let day: Int64 = 86_400
    let token = jwt(
      "{\"name\":\"reader\",\"iat\":\(issued),\"nbf\":\(issued),\"exp\":\(issued + 3 * day)}")
    #expect(
      !kavitaAccessTokenWantsRenewal(accessToken: token, nowEpochMillis: (issued + day) * 1000))
    #expect(
      kavitaAccessTokenWantsRenewal(accessToken: token, nowEpochMillis: (issued + 2 * day) * 1000))
    #expect(
      kavitaAccessTokenWantsRenewal(accessToken: token, nowEpochMillis: (issued + 4 * day) * 1000))
  }
  @Test("token without an issue time wants renewal in its last day") func lastDay() {
    let expires: Int64 = 5_000_000
    let day: Int64 = 86_400
    let token = jwt(#"{"exp":5000000}"#)
    #expect(
      !kavitaAccessTokenWantsRenewal(accessToken: token, nowEpochMillis: (expires - 2 * day) * 1000)
    )
    #expect(
      kavitaAccessTokenWantsRenewal(accessToken: token, nowEpochMillis: (expires - day / 2) * 1000))
  }
  @Test("token that can't be read never wants early renewal") func malformed() {
    for token in ["not-a-jwt", "a.%%%.c", jwt(#"{"name":"reader"}"#)] {
      #expect(!kavitaAccessTokenWantsRenewal(accessToken: token, nowEpochMillis: Int64.max))
    }
  }
}
private func jwt(_ claims: String) -> String {
  [#"{"alg":"HS512","typ":"JWT"}"#, claims].map {
    Data($0.utf8).base64EncodedString().replacingOccurrences(of: "+", with: "-")
      .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
  }.joined(separator: ".") + ".signature"
}
private final class RenewalApi: TestKavitaApi, @unchecked Sendable {
  let refreshed: KavitaSession?, keySession: KavitaSession?
  var refreshTokens: [String] = [], apiKeyLogins: [String] = []
  init(refreshed: KavitaSession? = nil, keySession: KavitaSession? = nil) {
    self.refreshed = refreshed
    self.keySession = keySession
  }
  override func refreshSession(refreshToken: String, accessToken: String?, apiKey: String?)
    async throws -> KavitaSession
  {
    refreshTokens.append(refreshToken)
    guard let refreshed else {
      throw KavitaUnauthorizedException(KAVITA_REFRESH_TOKEN_REJECTED_MESSAGE)
    }
    return refreshed
  }
  override func loginWithApiKey(apiKey: String) async throws -> KavitaSession {
    apiKeyLogins.append(apiKey)
    guard let keySession else { throw KavitaUnauthorizedException(KAVITA_API_KEY_REJECTED_MESSAGE) }
    return keySession
  }
}
