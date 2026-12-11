import CoreModel

public protocol RemoteSourceHealthCheck: Sendable {
  var sourceType: SourceType { get }
  func consumeStartupProbeBudget() -> Bool
  func check() async throws -> RemoteSourceHealthCheckResult
}
extension RemoteSourceHealthCheck {
  public func consumeStartupProbeBudget() -> Bool { false }
}
public enum RemoteSourceHealthCheckResult: Hashable, Sendable {
  case notConfigured, online
}
public enum RemoteSourceConnectivityProbeResult: Sendable {
  case noHealthCheck, notConfigured, online
  case offline(any Error)
  case failed(any Error)
}
