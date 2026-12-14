import CoreModel
import CoreNetwork
// Port of KavitaSessionRenewal.kt.
import Foundation
import Synchronization

extension KavitaApi {
  public func renewSession(accessToken: String, refreshToken: String?, apiKey: String?) async throws
    -> KavitaSession
  {
    let failure: KavitaUnauthorizedException
    if let refresh = nonblank(refreshToken) {
      do {
        var session = try await refreshSession(
          refreshToken: refresh, accessToken: accessToken, apiKey: apiKey)
        session.refreshToken = session.refreshToken ?? refresh
        session.apiKey = session.apiKey ?? apiKey
        return session
      } catch let rejected as KavitaUnauthorizedException { failure = rejected }
    } else {
      failure = KavitaUnauthorizedException(KAVITA_REFRESH_TOKEN_MISSING_MESSAGE)
    }
    guard let key = nonblank(apiKey) else { throw failure }
    do { return try await loginWithApiKey(apiKey: key) } catch is KavitaUnauthorizedException {
      throw failure
    }
  }
}
private struct KavitaTokenLifetime: Sendable {
  let accessToken: String
  let issuedAt: Int64?
  let expiresAt: Int64
}
private let lastTokenLifetime = Mutex<KavitaTokenLifetime?>(nil)
public func kavitaAccessTokenWantsRenewal(accessToken: String, nowEpochMillis: Int64) -> Bool {
  let cached = lastTokenLifetime.withLock { $0 }
  let lifetime: KavitaTokenLifetime
  if let cached, textEquals(cached.accessToken, accessToken) {
    lifetime = cached
  } else {
    guard let read = readKavitaTokenLifetime(accessToken) else { return false }
    lifetime = read
    lastTokenLifetime.withLock { $0 = read }
  }
  let renewAt: Int64
  if let issued = lifetime.issuedAt, issued < lifetime.expiresAt {
    renewAt = issued &+ ((lifetime.expiresAt &- issued) / 2)
  } else {
    renewAt = lifetime.expiresAt &- 86_400
  }
  return nowEpochMillis / 1000 >= renewAt
}
private func readKavitaTokenLifetime(_ token: String) -> KavitaTokenLifetime? {
  let parts = token.components(separatedBy: ".")
  guard let payload = parts.dropFirst().first else { return nil }
  var base64 = payload.replacingOccurrences(of: "-", with: "+", options: .literal)
    .replacingOccurrences(of: "_", with: "/", options: .literal)
  if base64.range(of: "=", options: .literal) == nil {
    base64 += String(repeating: "=", count: (4 - base64.utf8.count % 4) % 4)
  }
  guard let data = Data(base64Encoded: base64),
    let claims = try? LenientJson.decoder().decode([String: KavitaJSON].self, from: data),
    let expires = claims["exp"]?.primitiveContent.flatMap(Int64.init)
  else { return nil }
  return KavitaTokenLifetime(
    accessToken: token,
    issuedAt: (claims["iat"] ?? claims["nbf"])?.primitiveContent.flatMap(Int64.init),
    expiresAt: expires)
}
