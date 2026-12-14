import CoreModel
import DataRepository

@MainActor public final class AppProgressSyncNoticeController {
  private var nextNoticeId: Int64 = 1

  public init() {}

  public func reportFailures(failures: [SourceProgressSyncFailure], updateState: AppUiStateUpdater) {
    let reportable = failures.filter { !$0.isQueuedOfflineFailure && !isCancellation($0.throwable) }
    guard let notice = reportable.toProgressSyncNotice(id: nextNoticeId) else { return }
    nextNoticeId &+= 1
    updateState { state in
      var copy = state
      copy.progressSyncNotice = notice
      return copy
    }
  }

  public func dismissNotice(
    noticeId: Int64, stateProvider: AppUiStateProvider, updateState: AppUiStateUpdater
  ) {
    guard stateProvider().progressSyncNotice?.id == noticeId else { return }
    updateState { state in
      var copy = state
      copy.progressSyncNotice = nil
      return copy
    }
  }
}

extension SourceProgressSyncFailure {
  fileprivate var isQueuedOfflineFailure: Bool {
    artifact != nil && throwable is RemoteSourceUnavailableException
  }
}

extension Array where Element == SourceProgressSyncFailure {
  fileprivate func toProgressSyncNotice(id: Int64) -> AppProgressSyncNotice? {
    guard let failure = first else { return nil }
    let sources = ModelOrderedSet(lazy.map(\.sourceType))
    if sources.count == 1 {
      let reason = failure.throwable.userFacingMessage()
      if failure.throwable is RemoteSourceUnavailableException {
        return .init(id: id, message: reason, canRetry: false)
      }
      let label = failure.artifact.syncNoticeLabel
      return .init(
        id: id, message: "Couldn't send your \(label) to \(failure.sourceType.displayName())",
        reason: reason)
    }
    let names = sources.map { $0.displayName() }
    guard let last = names.last else { return nil }
    let preceding = names.dropLast().joined(separator: ", ")
    return .init(id: id, message: "Couldn't send your progress to \(preceding) and \(last)")
  }
}

extension Optional where Wrapped == RemoteSyncArtifact {
  fileprivate var syncNoticeLabel: String {
    switch self {
    case .JOURNAL_ENTRY: "journal"
    case .READING_SESSION: "reading sessions"
    case .PROGRESS, nil: "progress"
    }
  }
}
