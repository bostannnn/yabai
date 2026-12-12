import CoreModel
import FeatureDownloads
import YabaiUI

public enum AppToasts {
  public static func imported(_ item: ReadableItem) -> AppToastMessage {
    AppToastMessage(text: "Added to \(item.sourceType.displayName())", icon: .added)
  }

  public static func unreadableFile() -> AppToastMessage {
    AppToastMessage(
      text: "That file isn't a book yabai can open", icon: .error, supportingText: "EPUB, PDF, CBZ or CBR")
  }

  public static func readStatus(markedAsRead: Bool, count: Int = 1) -> AppToastMessage {
    let status = markedAsRead ? "finished" : "unread"
    let text = count == 1 ? "Marked as \(status)" : "\(count) books marked as \(status)"
    return AppToastMessage(text: text, icon: markedAsRead ? .done : .unread)
  }

  public static func removedFromLibrary(_ item: ReadableItem) -> AppToastMessage {
    AppToastMessage(text: "Removed \(item.libraryDisplayLabel()) from your library", icon: .removed)
  }

  public static func removedDownload(
    _ item: ReadableItem, onUndo: @escaping @MainActor @Sendable () -> Void,
    onGone: @escaping @MainActor @Sendable () -> Void
  ) -> AppToastMessage {
    AppToastMessage(
      text: "Removed the download of \(item.libraryDisplayLabel())", icon: .removed,
      actionLabel: "Undo", onAction: onUndo, onDismissed: onGone)
  }

  public static func download(
    _ result: DownloadQueueActionResult, onView: @escaping @MainActor @Sendable () -> Void
  ) -> AppToastMessage {
    switch result.outcome {
    case .Queued, .AlreadyQueued:
      AppToastMessage(text: result.message, icon: .download, actionLabel: "View", onAction: onView)
    case .AlreadyAvailable:
      AppToastMessage(text: result.message, icon: .done)
    case .MixedSources, .NothingSelected:
      AppToastMessage(text: result.message, icon: .error)
    }
  }

  public static func syncFailure(
    _ notice: AppProgressSyncNotice, onRetry: @escaping @MainActor @Sendable () -> Void
  ) -> AppToastMessage {
    AppToastMessage(
      text: notice.message, icon: .error, supportingText: notice.reason,
      actionLabel: notice.canRetry ? "Retry" : nil, onAction: notice.canRetry ? onRetry : nil)
  }
}
