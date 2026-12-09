import Foundation

/// Shared client for LAN servers; internet callers supply a longer socket timeout.
/// URLSession's request timeout is the idle interval between received bytes. Its default
/// resource timeout remains in place (unlike Ktor's unbounded total request duration).
/// URLSession has no independent connect timeout: connectTimeoutMillis is intentionally
/// unused, rather than incorrectly imposing it on the whole request or its idle interval.
/// Address failover in AppCore must not rely on a 2 s connect limit.
/// Source DTOs use LenientJson explicitly; URLSession does not negotiate Codable bodies.
public func buildHttpClient(
  connectTimeoutMillis: Int64 = 2_000,
  socketTimeoutMillis: Int64 = 5_000
) -> URLSession {
  let configuration = URLSessionConfiguration.default
  configuration.timeoutIntervalForRequest = Double(socketTimeoutMillis) / 1_000
  configuration.httpCookieStorage = nil
  configuration.httpShouldSetCookies = false
  configuration.urlCache = nil
  configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
  configuration.httpAdditionalHeaders = ["Accept": "application/json"]
  return URLSession(configuration: configuration)
}
