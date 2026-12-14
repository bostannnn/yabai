import CoreCommon
import CoreModel
import DataRepository
import Foundation
import Synchronization

public final class TaskDownloadWorkScheduler: DownloadWorkScheduler {
  private struct Work {
    let token: UUID
    var task: Task<Void, any Error>?
    var interrupted = false
    var directCancel = false
    var reschedule = false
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
      guard state[key] == nil else {
        // Connectivity can return, or Retry can be tapped, while the old task is settling.
        // Coalesce those requests without running two workers against the same row.
        state[key]?.reschedule = true
        return false
      }
      state[key] = Work(token: token)
      return true
    }
    guard reserved else { return }
    launch(entryId: entryId, token: token)
  }
  private func launch(entryId: String, token: UUID) {
    let key = textKey(entryId)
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
      if state.withLock({ $0[key]?.token == token && $0[key]?.directCancel == true }) {
        _ = try await Task {
          try await self.runner.finalizeCanceled(entryId: entryId, directCancel: true)
        }.value
      }
    }
    let cancel = state.withLock { state in
      guard state[key]?.token == token else { return false }  // Task already finished.
      state[key]?.task = task
      return state[key]?.interrupted == true
    }
    if cancel { task.cancel() }
  }
  public func cancelEntry(entryId: String) {
    _ = interrupt(entryId: entryId, directCancel: true)
  }
  @discardableResult public func interruptEntry(entryId: String, paused: Bool) -> Bool {
    interrupt(entryId: entryId, directCancel: false)
  }
  private func interrupt(entryId: String, directCancel: Bool) -> Bool {
    let work = state.withLock { state in
      let key = textKey(entryId)
      state[key]?.interrupted = true
      state[key]?.directCancel = directCancel
      state[key]?.reschedule = false
      return state[key]
    }
    work?.task?.cancel()
    return work != nil
  }
  internal func finish(entryId: String, token: UUID) {
    let next = state.withLock { state -> UUID? in
      let key = textKey(entryId)
      guard let work = state[key], work.token == token else { return nil }
      state[key] = work.reschedule ? Work(token: UUID()) : nil
      return state[key]?.token
    }
    if let next { launch(entryId: entryId, token: next) }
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
