// Port of SuspendCatching.kt. Keep behavior aligned with Android.
import Foundation

/// Cancellation stays on the throwing path; other failures are values.
public func runSuspendCatching<T>(_ block: () async throws -> T) async throws -> Result<
  T, any Error
> {
  do { return .success(try await block()) } catch is CancellationError {
    throw CancellationError()
  } catch { return .failure(error) }
}
