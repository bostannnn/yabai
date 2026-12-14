import CoreModel
import DataRepository
import FeatureReaderCore

public enum PendingProgressPush: Hashable, Sendable {
  case pushed
  case serverNewer(serverCopy: ReaderProgressSnapshot)
  case skipped
}

extension ReaderProgressSnapshot {
  public func newerServerCopy(
    remote: ReadingProgress?,
    localRefinesRemote: (ProgressSyncSnapshot, ReadingProgress?) -> Bool = { _, _ in false }
  ) -> ReaderProgressSnapshot? {
    let local = ProgressSyncSnapshot(
      itemId: itemId, locatorType: locatorType, page: page, cfi: cfi, percent: percent,
      isFinished: isFinished, isExplicitUnreadReset: isExplicitUnreadReset,
      syncState: syncState, updatedAtEpochMillis: updatedAtEpochMillis)
    guard
      case .applyRemote(let locator, let finished, let updated) = decideRemoteProgressSync(
        local: local, remote: remote, nowEpochMillis: updatedAtEpochMillis,
        localRefinesRemote: localRefinesRemote)
    else { return nil }
    return ReaderProgressSnapshot(
      itemId: itemId, locatorType: locator.locatorType, page: locator.page, cfi: locator.cfi,
      percent: locator.percent, isFinished: finished, syncState: .CLEAN,
      updatedAtEpochMillis: updated)
  }
}

extension ReaderSessionStore {
  func settlePendingProgress(progress: ReaderProgressSnapshot, push: PendingProgressPush)
    async throws
  {
    let replacement: ReaderProgressSnapshot?
    switch push {
    case .pushed:
      var clean = progress
      clean.syncState = .CLEAN
      replacement = progress.isExplicitUnreadReset ? nil : clean
    case .serverNewer(let serverCopy): replacement = serverCopy
    case .skipped: return
    }
    _ = try await replaceProgressIfCurrent(expected: progress, replacement: replacement)
  }
}
