import CoreModel

public enum RemoteProgressSyncDecision: Hashable, Sendable {
  case keepLocal
  case clearLocal
  case applyRemote(locator: ProgressSyncLocator, isFinished: Bool, updatedAtEpochMillis: Int64)
}

public let PENDING_LOCAL_PROGRESS_CLOCK_TOLERANCE_MILLIS: Int64 = 2 * 60 * 1000

public func decideRemoteProgressSync(
  local: ProgressSyncSnapshot?, remote: ReadingProgress?, nowEpochMillis: Int64,
  missingRemoteClearsLocal: Bool = false, remoteClearOverridesLocal: Bool = true,
  localRefinesRemote: (ProgressSyncSnapshot, ReadingProgress?) -> Bool = { _, _ in false }
) -> RemoteProgressSyncDecision {
  if let local, localRefinesRemote(local, remote) { return .keepLocal }
  guard let remote else {
    guard missingRemoteClearsLocal, let local else { return .keepLocal }
    return local.syncState == .CLEAN || remoteClearOverridesLocal ? .clearLocal : .keepLocal
  }
  guard let local else {
    return remote.toApplyRemoteDecision(
      updatedAtEpochMillis: remote.updatedAtEpochMillis ?? nowEpochMillis)
  }
  guard let remoteTime = remote.updatedAtEpochMillis else { return .keepLocal }
  let tolerance = local.syncState == .CLEAN ? 0 : PENDING_LOCAL_PROGRESS_CLOCK_TOLERANCE_MILLIS
  return remoteTime > local.updatedAtEpochMillis &+ tolerance
    ? remote.toApplyRemoteDecision(updatedAtEpochMillis: remoteTime) : .keepLocal
}

public func applyRemoteProgressSyncDecision(
  store: any ProgressSyncStore, item: ReadableItem, pageCount: Int?,
  decision: RemoteProgressSyncDecision
) {
  switch decision {
  case .keepLocal: break
  case .clearLocal: store.clearProgress(itemId: item.id)
  case .applyRemote(let locator, let isFinished, let updatedAtEpochMillis):
    store.saveProgress(
      item: item, locator: locator, isFinished: isFinished, syncState: .CLEAN,
      pageCount: pageCount, updatedAtEpochMillis: updatedAtEpochMillis)
  }
}

extension ReadingProgress {
  public func toProgressSyncLocator() -> ProgressSyncLocator {
    ProgressSyncLocator(locatorType: locatorType, page: page, cfi: cfi, percent: percent)
  }
  fileprivate func toApplyRemoteDecision(updatedAtEpochMillis: Int64) -> RemoteProgressSyncDecision
  {
    .applyRemote(
      locator: toProgressSyncLocator(), isFinished: isFinished,
      updatedAtEpochMillis: updatedAtEpochMillis)
  }
}
