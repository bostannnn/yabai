import CoreModel
import DataRepository
import FeatureReaderCore
import Synchronization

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
      // Reader exit, catalog refresh and the automatic observer can all select the
      // same position. Serialize through settlement, then discard obsolete plans.
      let key = UploadKey(
        store: ObjectIdentifier(readerSessionStore.progressByItemIdFlow), item: textKey(progress.itemId))
      let lock = key.retainLock()
      defer { key.releaseLock() }
      try await lock.lock()
      defer { lock.unlock() }
      guard readerSessionStore.progressByItemIdFlow.value[progress.itemId] == progress else { continue }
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

/// The flow is shared even when the store is wrapped for journal recording.
/// Keep only active keys, including queued callers that can be cancelled.
private struct UploadKey: Hashable {
  let store: ObjectIdentifier
  let item: [UInt16]
  private struct Entry {
    let lock = AsyncMutex()
    var users = 0
  }
  private static let uploads = Mutex<[UploadKey: Entry]>([:])

  func retainLock() -> AsyncMutex {
    Self.uploads.withLock { active in
      var entry = active[self] ?? Entry()
      entry.users += 1
      active[self] = entry
      return entry.lock
    }
  }

  func releaseLock() {
    Self.uploads.withLock { active in
      guard var entry = active[self] else { return }
      entry.users -= 1
      active[self] = entry.users == 0 ? nil : entry
    }
  }
}
