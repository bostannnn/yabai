import Foundation

/// Ktor's reader request timeout includes the body, independently of the socket idle timeout.
/// Tests can shorten only this deadline without changing the outgoing request's idle interval.
struct KavitaRequestDeadline: Sendable {
  var duration: @Sendable (TimeInterval) -> Duration = { .seconds($0) }

  func run<Value: Sendable>(
    timeout: TimeInterval?, operation: @escaping @Sendable () async throws -> Value
  ) async throws -> Value {
    guard let timeout else { return try await operation() }
    try Task.checkCancellation()
    let deadline = ContinuousClock.now.advanced(by: duration(timeout))
    do {
      let value = try await withThrowingTaskGroup(of: Value.self) { group in
        defer { group.cancelAll() }
        group.addTask { try await operation() }
        group.addTask {
          try await Task.sleep(until: deadline, clock: .continuous)
          // CoreNetwork classifies this as retryable, like Ktor's HttpRequestTimeoutException.
          throw URLError(.timedOut)
        }
        guard let value = try await group.next() else { throw CancellationError() }
        return value
      }
      try Task.checkCancellation()
      return value
    } catch {
      // A caller cancellation must never be reported as a retryable timeout.
      try Task.checkCancellation()
      throw error
    }
  }
}
