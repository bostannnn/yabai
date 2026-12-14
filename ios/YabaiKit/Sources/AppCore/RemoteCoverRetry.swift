import Foundation

/// One entry per failed item, cover identity and variant. Keep the nonce after a
/// successful retry so a later visibility pass still sees its last signaled key.
struct RemoteCoverRetry {
  let nonce: Int64
  let eligibleAt: ContinuousClock.Instant
}

@MainActor struct RemoteCoverRetryPolicy {
  var now: @MainActor () -> ContinuousClock.Instant = { .now }
  var wait: @Sendable () async throws -> Void = { try await Task.sleep(for: .milliseconds(750)) }

  // The caller acquires a permit per attempt. Nothing is held during the delay.
  func load(_ attempt: @MainActor () async throws -> String?) async throws -> String? {
    do {
      return try await attempt()
    } catch {
      try Task.checkCancellation()
      guard isTransient(error) else { throw error }
      try await wait()
      try Task.checkCancellation()
      return try await attempt()
    }
  }

  private func isTransient(_ error: any Error) -> Bool {
    guard let error = error as? URLError else { return false }
    switch error.code {
    case .timedOut, .networkConnectionLost, .cannotConnectToHost, .cannotFindHost,
      .dnsLookupFailed, .notConnectedToInternet: return true
    default: return false
    }
  }
}
