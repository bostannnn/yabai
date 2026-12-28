import CoreModel
import FeatureDownloads
import YabaiUI

public enum AppToasts {
  public static func imported(_ item: ReadableItem) -> AppToastMessage {
    AppToastMessage(text: "Added to \(item.sourceType.displayName())", icon: .added)
  }

  public static func unreadableFile(_ chooseAgain: (@MainActor @Sendable () -> Void)? = nil) -> AppToastMessage {
    AppToastMessage(
      text: "That file isn't a book yabai can open", icon: .error, supportingText: "EPUB, PDF, CBZ or CBR",
      actionLabel: chooseAgain == nil ? nil : "Choose file", onAction: chooseAgain)
  }

  package static func importFailed(_ error: any Error) -> AppToastMessage {
    if isStorageFull(error) {
      return AppToastMessage(
        text: "Not enough storage to import", icon: .error, supportingText: "Free up space and try again.")
    }
    return AppToastMessage(
      text: "Couldn’t import the book", icon: .error,
      supportingText: "Check that the file is available in Files and try again.")
  }

  public static func readStatus(markedAsRead: Bool, count: Int = 1) -> AppToastMessage {
    let status = markedAsRead ? "finished" : "unread"
    let text = count == 1 ? "Marked as \(status)" : "\(count) books marked as \(status)"
    return AppToastMessage(text: text, icon: markedAsRead ? .done : .unread)
  }

  static func removalFailed() -> AppToastMessage {
    AppToastMessage(
      text: "Couldn’t finish removing the book", icon: .error,
      supportingText: "Check your library and try again.")
  }

  public static func removedFromLibrary(_ item: ReadableItem) -> AppToastMessage {
    AppToastMessage(text: "Removed \(item.libraryDisplayLabel()) from your library", icon: .removed)
  }

  static func downloadRemovalFailed() -> AppToastMessage {
    AppToastMessage(
      text: "Couldn’t remove the download", icon: .error,
      supportingText: "Check the offline copy and try again.")
  }

  public static func removedDownload(
    _ item: ReadableItem, onUndo: @escaping @MainActor @Sendable () -> Void
  ) -> AppToastMessage {
    AppToastMessage(
      text: "Removed the download of \(item.libraryDisplayLabel())", icon: .removed,
      actionLabel: "Undo", onAction: onUndo)
  }

  static func undoDownloadFailed(_ item: ReadableItem) -> AppToastMessage {
    AppToastMessage(text: "Couldn’t download \(item.libraryDisplayLabel()) again", icon: .error)
  }

  public static func download(
    _ result: DownloadQueueActionResult, onView: @escaping @MainActor @Sendable () -> Void
  ) -> AppToastMessage {
    switch result.outcome {
    case .Queued, .AlreadyQueued:
      AppToastMessage(text: result.message, icon: .download, actionLabel: "View", onAction: onView)
    case .AlreadyAvailable:
      AppToastMessage(text: result.message, icon: result.isError ? .error : .done)
    case .MixedSources, .NothingSelected:
      AppToastMessage(text: result.message, icon: .error)
    }
  }

  @MainActor package static func observeReaderWrites(
    _ store: RoomReaderSessionStore, toasts: AppToastState
  ) async throws {
    var shown: AppToastMessage?
    for try await failure in store.writeFailure {
      try Task.checkCancellation()
      if let shown { toasts.dismiss(shown) }
      shown = nil
      if failure != nil {
        let message = AppToastMessage(
          text: "Couldn’t save reading changes", icon: .error, actionLabel: "Retry",
          onAction: { [weak store] in store?.requestFlushPendingWrites() })
        shown = message
        toasts.show(message)
      }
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
