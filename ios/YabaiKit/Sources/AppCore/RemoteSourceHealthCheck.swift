import CoreModel

public protocol RemoteSourceHealthCheck: Sendable {
  var sourceType: SourceType { get }
  func consumeStartupProbeBudget() -> Bool
  /// Inspect the current session inline and capture it for any network work.
  func beginCheck() -> RemoteSourceProbe<RemoteSourceHealthCheckResult>
}
extension RemoteSourceHealthCheck {
  public func check() async throws -> RemoteSourceHealthCheckResult {
    try await beginCheck().result()
  }
}

public enum RemoteSourceProbe<Output: Sendable>: Sendable {
  case immediate(Output)
  case pending(@Sendable () async throws -> Output)

  func result() async throws -> Output {
    switch self {
    case .immediate(let value): return value
    case .pending(let run): return try await run()
    }
  }
}
public enum RemoteSourceHealthCheckResult: Hashable, Sendable {
  case notConfigured, online
}
public enum RemoteSourceConnectivityProbeResult: Sendable {
  case noHealthCheck, notConfigured, online
  case offline(any Error)
  case failed(any Error)
}
