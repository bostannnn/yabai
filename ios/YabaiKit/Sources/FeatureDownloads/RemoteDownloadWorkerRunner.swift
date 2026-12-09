import CoreModel
import Foundation
import os

public enum RemoteDownloadWorkerOutcome: Hashable, Sendable {
  case Success, Failure, Canceled, Stopped
}

public final class RemoteDownloadWorkerRunner: Sendable {
  private let store: any DownloadQueueStore
  private let remoteDownloadDataSources: [any RemoteItemDownloadDataSource]
  private let completionSideEffects: [any DownloadCompletionSideEffect]
  private let canRunSource: @Sendable (SourceType) -> Bool
  private let timeProvider: @Sendable () -> Int64
  private static let logger = Logger(
    subsystem: "com.example.unifiedreader", category: "RemoteDownloadWorker")
  public init(
    store: any DownloadQueueStore, remoteDownloadDataSources: [any RemoteItemDownloadDataSource],
    completionSideEffects: [any DownloadCompletionSideEffect],
    canRunSource: @escaping @Sendable (SourceType) -> Bool = { _ in true },
    timeProvider: @escaping @Sendable () -> Int64 = currentEpochMillis
  ) {
    self.store = store
    self.remoteDownloadDataSources = remoteDownloadDataSources
    self.completionSideEffects = completionSideEffects
    self.canRunSource = canRunSource
    self.timeProvider = timeProvider
  }
  public func runEntry(entryId: String) async throws -> RemoteDownloadWorkerOutcome {
    // Include the initial DAO read in the cancellation boundary: GRDB reads check cancellation.
    do { return try await runLoadedEntry(entryId: entryId) } catch {
      if Task.isCancelled || error is CancellationError {
        // Kotlin NonCancellable: GRDB reads/writes may reject a cancelled task. This task is
        // deliberately unstructured, always awaited, and only performs the final settlement.
        return try await Task { try await self.finalizeStopped(entryId: entryId) }.value
      }
      throw error
    }
  }
  private func runLoadedEntry(entryId: String) async throws -> RemoteDownloadWorkerOutcome {
    guard let entry = try await store.getEntry(entryId: entryId) else { return .Success }
    if entry.status == .Completed || entry.status == .Canceled { return .Success }
    if entry.status == .Canceling { return try await finalizeCanceled(entryId: entryId) }
    if !canRunSource(entry.sourceType) {
      try await store.updateStatusIfCurrentStatusIn(
        entryId: entryId, expectedStatuses: [.Queued, .PausedConnectivity, .Running],
        status: .PausedConnectivity, currentItemId: entry.currentItemId,
        currentItemTitle: entry.currentItemTitle)
      return .Success
    }
    do {
      try Task.checkCancellation()
      guard
        try await store.updateStatusIfCurrentStatusIn(
          entryId: entryId, expectedStatuses: [entry.status], status: .Running)
      else {
        return try await resolveStoppedOutcome(entryId: entryId)
      }
      var completed = entry.completedItemIds
      for actionItem in entry.actionItems {
        try Task.checkCancellation()
        let status = try await store.getEntry(entryId: entryId)?.status
        if status == .Canceled || status == .Canceling {
          return try await finalizeCanceled(entryId: entryId)
        }
        if completed.contains(actionItem.id) { continue }
        let item = try actionItem.toReadableItem()
        try await store.updateProgress(
          entryId: entryId, completedItemIds: completed, currentItemId: item.id,
          currentItemTitle: item.title)
        guard let source = remoteDownloadDataSources.downloadDataSourceFor(item: item) else {
          throw DownloadError("Offline download is not supported for \(item.title).")
        }
        guard try await source.downloadToLocalStorage(item: item) != nil else {
          throw DownloadError("Unable to download \(item.title).")
        }
        completed.insert(item.id)
        try await store.updateProgress(
          entryId: entryId, completedItemIds: completed, currentItemId: item.id,
          currentItemTitle: item.title)
        for effect in completionSideEffects where effect.supports(item: item) {
          do { try await effect.onDownloadCompleted(item: item) } catch {
            try Task.checkCancellation()
            if error is CancellationError { throw error }
            Self.logger.warning(
              "Post-download side effect failed for \(item.id). \(String(describing: error))")
          }
        }
      }
      try Task.checkCancellation()
      if try await store.updateStatusIfCurrentStatusIn(
        entryId: entryId, expectedStatuses: [.Running], status: .Completed,
        completedAtEpochMillis: timeProvider())
      {
        return .Success
      }
      return try await resolveStoppedOutcome(entryId: entryId)
    } catch {
      try Task.checkCancellation()
      if error is CancellationError { throw error }
      let description =
        (error as? any LocalizedError)?.errorDescription
        ?? ((error as NSError).userInfo[NSLocalizedDescriptionKey] as? String)
      try await store.updateStatus(
        entryId: entryId, status: .Failed, errorMessage: nonblank(description) ?? "Unknown error")
      return .Failure
    }
  }
  private func resolveStoppedOutcome(entryId: String) async throws -> RemoteDownloadWorkerOutcome {
    switch try await store.getEntry(entryId: entryId)?.status {
    case .Canceling: return try await finalizeCanceled(entryId: entryId)
    case .Canceled: return .Canceled
    case .Failed: return .Failure
    default: return .Success
    }
  }
  internal func finalizeStopped(entryId: String) async throws -> RemoteDownloadWorkerOutcome {
    switch try await store.getEntry(entryId: entryId)?.status {
    case .Canceling, .Canceled: return try await finalizeCanceled(entryId: entryId)
    default:
      try await store.updateStatusIfCurrentStatusIn(
        entryId: entryId, expectedStatuses: [.Running], status: .Queued)
      return .Stopped
    }
  }
  internal func finalizeCanceled(entryId: String) async throws -> RemoteDownloadWorkerOutcome {
    if try await store.getEntry(entryId: entryId)?.status != .Canceled {
      try await store.updateStatusIfCurrentStatusIn(
        entryId: entryId, expectedStatuses: [.Queued, .PausedConnectivity, .Running, .Canceling],
        status: .Canceled, completedAtEpochMillis: timeProvider())
    }
    return .Canceled
  }
}
