import CoreCommon
import CoreModel
import DataRepository
import Foundation
import Synchronization

public final class TaskDownloadWorkScheduler: DownloadWorkScheduler {
  private struct Work {
    let token: UUID
    var task: Task<Void, any Error>?
    var canceled = false
  }
  private let state = Mutex<[[UInt16]: Work]>([:])
  private let scope: TaskScope
  private let runner: RemoteDownloadWorkerRunner
  private let monitor: any AppNetworkConnectivityMonitor
  public init(
    scope: TaskScope, runner: RemoteDownloadWorkerRunner, monitor: any AppNetworkConnectivityMonitor
  ) {
    self.scope = scope
    self.runner = runner
    self.monitor = monitor
  }
  public func scheduleEntry(entryId: String) {
    let key = textKey(entryId)
    let token = UUID()
    let reserved = state.withLock { state in
      guard state[key] == nil else { return false }
      state[key] = Work(token: token)
      return true
    }
    guard reserved else { return }
    // Launch and cancellation stay outside our mutex: scope cancellation may run handlers inline.
    let task = scope.launch { [self] in
      defer { finish(entryId: entryId, token: token) }
      do {
        try Task.checkCancellation()
        for try await network in monitor.networkStateFlow {
          try Task.checkCancellation()
          if network.isAvailable {
            _ = try await runner.runEntry(entryId: entryId)
            break
          }
        }
        try Task.checkCancellation()
      } catch {
        if !Task.isCancelled && !(error is CancellationError) { throw error }
        _ = try await Task { try await self.runner.finalizeStopped(entryId: entryId) }.value
      }
      if state.withLock({ $0[key]?.token == token && $0[key]?.canceled == true }) {
        // A direct scheduler cancel is also a user cancel; normally the controller has already
        // persisted Canceling/Canceled before calling us. Await settlement even when cancelled.
        _ = try await Task { try await self.runner.finalizeCanceled(entryId: entryId) }.value
      }
    }
    let cancel = state.withLock { state in
      guard state[key]?.token == token else { return false }  // Task already finished.
      state[key]?.task = task
      return state[key]?.canceled == true
    }
    if cancel { task.cancel() }
  }
  public func cancelEntry(entryId: String) {
    let task = state.withLock { state in
      let key = textKey(entryId)
      state[key]?.canceled = true
      return state[key]?.task
    }
    task?.cancel()
  }
  // Generation checked cleanup also protects the registration/very-fast-completion race.
  internal func finish(entryId: String, token: UUID) {
    state.withLock { if $0[textKey(entryId)]?.token == token { $0[textKey(entryId)] = nil } }
  }
  internal func workToken(entryId: String) -> UUID? {
    state.withLock { $0[textKey(entryId)]?.token }
  }
}

public final class SourceProgressSyncDownloadCompletionSideEffect: DownloadCompletionSideEffect {
  private let sourceProgressSyncs: [any SourceProgressSync]
  public init(sourceProgressSyncs: [any SourceProgressSync]) {
    self.sourceProgressSyncs = sourceProgressSyncs
  }
  public func supports(item: ReadableItem) -> Bool {
    sourceProgressSyncs.contains { $0.supports(item: item) }
  }
  public func onDownloadCompleted(item: ReadableItem) async throws {
    try await sourceProgressSyncs.first { $0.supports(item: item) }?.syncItem(item: item)
  }
}
