import CoreModel
import CoreNetwork
import Foundation

public struct RemoteServerAddressResult<Value: Sendable>: Sendable {
  public let value: Value
  public let activeBaseUrl: String
  public init(value: Value, activeBaseUrl: String) { self.value = value; self.activeBaseUrl = activeBaseUrl }
}
extension RemoteServerAddressResult: Equatable where Value: Equatable {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.value == rhs.value && textEquals(lhs.activeBaseUrl, rhs.activeBaseUrl)
  }
}
extension RemoteServerAddressResult: Hashable where Value: Hashable {
  public func hash(into hasher: inout Hasher) { hasher.combine(value); hasher.combine(textKey(activeBaseUrl)) }
}

public func runWithServerAddressFailover<T: Sendable>(
  baseUrl: String, backupBaseUrl: String?, activeBaseUrl: String?,
  block: (String) async throws -> T
) async throws -> RemoteServerAddressResult<T> {
  let candidates = Array(ModelStringSet(
    [nonblank(activeBaseUrl)].compactMap { $0 } + [baseUrl] + [nonblank(backupBaseUrl)].compactMap { $0 }))
  var lastFailure: (any Error)?
  for (index, candidate) in candidates.enumerated() {
    do { return try await RemoteServerAddressResult(value: block(candidate), activeBaseUrl: candidate) }
    catch {
      if isCancellation(error) { throw CancellationError() }
      try Task.checkCancellation()
      guard isRemoteServerAddressRetryableFailure(error), index < candidates.count - 1 else { throw error }
      lastFailure = error
    }
  }
  throw lastFailure ?? SessionAddressError()
}
private struct SessionAddressError: Error, LocalizedError {
  var errorDescription: String? { "Unable to reach any configured server address." }
}
public func isRemoteServerAddressRetryableFailure(_ error: any Error) -> Bool { isRetryableNetworkFailure(error) }
public func rethrowIfServerAddressUnreachable(_ error: any Error) throws {
  try Task.checkCancellation()
  if isRemoteServerAddressRetryableFailure(error) { throw error }
}
// Failover passes a copy with the candidate address to the request. Compare against
// the original stored value, including its original active address, when saving.
private struct AddressAttempt<Session: StoredSourceSession>: Sendable {
  let original: Session
  let candidate: Session
}
private let addressAttempt = TaskLocal<(any Sendable)?>(wrappedValue: nil)

package func storedSnapshot<Session: StoredSourceSession>(for session: Session) -> Session {
  guard let attempt = addressAttempt.get() as? AddressAttempt<Session>,
        attempt.candidate == session else { return session }
  return attempt.original
}

public func runWithStoredSessionAddressFailover<Session: AddressedSession, Api, T: Sendable>(
  sessionStore: any SourceSessionStore<Session>, session: Session,
  createApi: (String) -> Api, block: (Api, Session) async throws -> T
) async throws -> T {
  let result = try await runWithServerAddressFailover(
    baseUrl: session.baseUrl, backupBaseUrl: session.backupBaseUrl, activeBaseUrl: session.activeBaseUrl
  ) { selected in
    let attempt = AddressAttempt(original: session, candidate: session.withActiveBaseUrl(selected))
    return try await addressAttempt.withValue(attempt) {
      try await block(createApi(selected), attempt.candidate)
    }
  }
  guard let stored = sessionStore.sessionFlow.value,
        stored.activeBaseUrl.map({ textEquals($0, result.activeBaseUrl) }) != true,
        stored.configuredBaseUrlCandidates().contains(where: { textEquals($0, result.activeBaseUrl) })
  else { return result.value }
  try await sessionStore.update(for: session, rotating: false) { current in
    guard current.configuredBaseUrlCandidates().contains(where: { textEquals($0, result.activeBaseUrl) }),
          current.activeBaseUrl.map({ textEquals($0, result.activeBaseUrl) }) != true else { return nil }
    return current.withActiveBaseUrl(result.activeBaseUrl)
  }
  return result.value
}
public func rewriteRemoteAssetUrlForActiveServer(url: String?, session: (any StoredSourceSession)?) -> String? {
  rewriteRemoteAssetUrlForServerAddress(url: url, session: session, targetBaseUrl: session?.activeBaseUrl)
}
public func rewriteRemoteAssetUrlForServerAddress(
  url: String?, session: (any StoredSourceSession)?, targetBaseUrl: String?
) -> String? {
  guard let value = nonblank(url), let session, let active = nonblank(targetBaseUrl),
        let asset = RemoteURI(value), let scheme = asset.scheme,
        ["http", "https"].contains(rootLower(scheme)) else { return url }
  let configured = [session.baseUrl, session.backupBaseUrl].compactMap { $0 }.compactMap(RemoteURI.init)
  let allowed = configured.compactMap(\.origin)
  guard asset.origin.map({ origin in allowed.contains { textEquals($0, origin) } }) == true ||
          isKnownServerAssetPath(asset.path, sourceType: session.sourceType),
        var target = RemoteURI(active) else { return url }
  let activeBasePath = normalizedBasePath(target.path)
  let matched = configured.first {
    $0.origin == asset.origin && hasBasePathPrefix(asset.path, normalizedBasePath($0.path))
  }.map { normalizedBasePath($0.path) }
  var relative = asset.path
  if let matched, matched != "/", hasBasePathPrefix(relative, matched) {
    relative = String(decoding: relative.utf16.dropFirst(matched.utf16.count), as: UTF16.self)
    if !relative.hasPrefix("/") { relative = "/" + relative }
  }
  if activeBasePath != "/" && !hasBasePathPrefix(relative, activeBasePath) {
    relative = relative == "/" ? activeBasePath : activeBasePath + (relative.hasPrefix("/") ? relative : "/" + relative)
  }
  target.path = relative; target.userInfo = asset.userInfo
  target.query = asset.query; target.fragment = asset.fragment
  return target.rendered() ?? url
}
private func normalizedBasePath(_ path: String) -> String {
  let result = String(path.reversed().drop(while: { $0 == "/" }).reversed())
  return nonblank(result) ?? "/"
}
private func hasBasePathPrefix(_ path: String, _ base: String) -> Bool {
  if base == "/" { return path.utf16.starts(with: [47]) }
  return textEquals(path, base) || path.utf16.starts(with: (base + "/").utf16)
}
private func isKnownServerAssetPath(_ path: String, sourceType: SourceType) -> Bool {
  let profile = sourceType.profile
  if profile.serverAssetPathFragments.contains(where: { path.range(of: $0, options: .literal) != nil }) {
    return true
  }
  guard let pattern = profile.serverAssetPathPattern else { return false }
  return regexGroups(pattern, path) != nil
}
