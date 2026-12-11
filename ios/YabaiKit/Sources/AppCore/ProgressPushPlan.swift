import CoreModel
import DataRepository
import FeatureReaderCore

public enum ProgressPushPlan: Sendable {
  case leave
  case settleLocally(replacement: ReaderProgressSnapshot?)
  case push(
    push: @Sendable () async throws -> PendingProgressPush,
    onSent: @Sendable () -> Void = {},
    onFailed: @Sendable (any Error) -> Void = { _ in })
}

public func pushDirtyProgress(
  readerSessionStore: any ReaderSessionStore,
  planFor: (ReaderProgressSnapshot) async throws -> ProgressPushPlan
) async throws -> [any Error] {
  var failures: [any Error] = []
  let unsent = readerSessionStore.progressByItemIdFlow.value.values
    .filter { $0.syncState == .DIRTY || $0.syncState == .FAILED }
    .sorted { $0.updatedAtEpochMillis < $1.updatedAtEpochMillis }
  for progress in unsent {
    try Task.checkCancellation()
    switch try await planFor(progress) {
    case .leave: break
    case .settleLocally(let replacement):
      _ = try await readerSessionStore.replaceProgressIfCurrent(
        expected: progress, replacement: replacement)
    case .push(let push, let onSent, let onFailed):
      // Catch only the push, as Kotlin's Result.onSuccess does not catch settlement failures.
      let result = try await runSuspendCatching { try await push() }
      try Task.checkCancellation()
      switch result {
      case .success(let pushed):
        onSent()
        try await readerSessionStore.settlePendingProgress(progress: progress, push: pushed)
      case .failure(let error):
        onFailed(error)
        try rethrowIfServerAddressUnreachable(error)
        failures.append(error)
        var failed = progress
        failed.syncState = .FAILED
        _ = try await readerSessionStore.replaceProgressIfCurrent(
          expected: progress, replacement: failed)
      }
    }
  }
  try Task.checkCancellation()
  return failures
}
