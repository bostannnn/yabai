// Port of SuspendCatching.kt. Keep behavior aligned with Android.
import Foundation

/// A URLSession request can be cancelled while its enclosing Swift task is still active.
public func isCancellation(_ error: any Error) -> Bool {
  error is CancellationError || (error as? URLError)?.code == .cancelled
}

/// Cancellation stays on the throwing path; other failures are values.
public func runSuspendCatching<T>(_ block: () async throws -> T) async throws -> Result<
  T, any Error
> {
  do {
    return .success(try await block())
  } catch {
    if isCancellation(error) { throw CancellationError() }
    return .failure(error)
  }
}
