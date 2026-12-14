import AppCore
import CoreModel
import FeatureDownloads
import Testing
import YabaiUI

@MainActor
struct AppToastsTest {
  @Test func unreadableImportReopensPickerOnlyOnRequest() {
    var attempts = 0
    let message = AppToasts.unreadableFile { attempts += 1 }
    #expect(message.actionLabel == "Choose file")
    #expect(attempts == 0)
    message.onAction?()
    #expect(attempts == 1)
    #expect(AppToasts.unreadableFile().actionLabel == nil)
  }

  @Test func aQueuedOrRunningDownloadOffersViewTheRestDoNot() {
    var viewed = 0
    let queued = AppToasts.download(.init(message: "Downloading 3 files")) { viewed += 1 }
    let running = AppToasts.download(
      .init(message: "Star Courier #2 is already downloading", isError: true, outcome: .AlreadyQueued)
    ) { viewed += 1 }
    let onDevice = AppToasts.download(
      .init(message: "Star Courier #2 is already on this device", outcome: .AlreadyAvailable)
    ) { viewed += 1 }
    let mixed = AppToasts.download(
      .init(
        message: "Pick books from one source to download them together", isError: true,
        outcome: .MixedSources)
    ) { viewed += 1 }

    #expect(queued.actionLabel == "View")
    #expect(running.icon == .download)
    #expect(running.actionLabel == "View")
    #expect(onDevice.actionLabel == nil)
    #expect(onDevice.icon == .done)
    #expect(mixed.icon == .error)
    #expect(mixed.actionLabel == nil)
    queued.onAction?()
    #expect(viewed == 1)
  }

  @Test func aSyncFailureOffersRetryUnlessTheSourceCantBeReached() {
    let failed = AppToasts.syncFailure(
      .init(id: 1, message: "Couldn't send your progress to Kavita", reason: "Progress rejected")
    ) {}
    let unreachable = AppToasts.syncFailure(.init(id: 2, message: "Kavita can't be reached", canRetry: false)) {}
    #expect(failed.actionLabel == "Retry")
    #expect(failed.supportingText == "Progress rejected")
    #expect(failed.isError)
    #expect(unreachable.actionLabel == nil)
  }

  @Test func anImportNamesTheSourceItWentTo() {
    #expect(AppToasts.imported(localBook()).text == "Added to Local")
    #expect(AppToasts.unreadableFile().isError)
  }

  @Test func aRemovedDownloadIsDeletedWhenItsToastLeavesAndUndoKeepsIt() {
    let toasts = AppToastState()
    var deleted = 0
    var undone = 0
    toasts.show(AppToasts.removedDownload(localBook(), onUndo: { undone += 1 }, onGone: { deleted += 1 }))
    toasts.show(AppToastMessage(text: "Marked as finished"))
    #expect(deleted == 1)
    #expect(undone == 0)
  }

  private func localBook() -> ReadableItem {
    ReadableItem(
      id: "local:item:1", sourceType: .LOCAL, libraryId: "local:library:1", remoteId: nil,
      title: "Glass Meridian", format: .EPUB, kind: .BOOK, pageCount: 73)
  }

  @Test func addedReadStatusAndRemovalLabels() {
    // AppToasts.kt uses the singular only for one and names the book in both removal messages.
    let read = AppToasts.readStatus(markedAsRead: true)
    #expect(read.text == "Marked as finished")
    #expect(read.icon == .done)
    let unread = AppToasts.readStatus(markedAsRead: false, count: 2)
    #expect(unread.text == "2 books marked as unread")
    #expect(unread.icon == .unread)
    #expect(AppToasts.readStatus(markedAsRead: true, count: 0).text == "0 books marked as finished")
    let removal = AppToasts.removedFromLibrary(localBook())
    #expect(removal.text == "Removed Glass Meridian from your library")
    #expect(removal.icon == .removed)
    var undone = false
    let download = AppToasts.removedDownload(localBook(), onUndo: { undone = true }, onGone: {})
    #expect(download.text == "Removed the download of Glass Meridian")
    #expect(download.actionLabel == "Undo")
    download.onAction?()
    #expect(undone)
  }

  @Test func addedErrorActionsAndSupportingText() {
    // AppToasts.kt gates the closures as well as the labels on the outcome and canRetry.
    let empty = AppToasts.download(.init(message: "Pick a book", outcome: .NothingSelected)) {}
    #expect(empty.text == "Pick a book")
    #expect(empty.icon == .error)
    #expect(empty.onAction == nil)
    #expect(empty.actionLabel == nil)
    #expect(AppToasts.unreadableFile().supportingText == "EPUB, PDF, CBZ or CBR")
    var retried = false
    var notice = AppProgressSyncNotice(id: 3, message: "Failed", isError: false)
    let failed = AppToasts.syncFailure(notice) { retried = true }
    #expect(failed.icon == .error)
    failed.onAction?()
    #expect(retried)
    notice.canRetry = false
    #expect(AppToasts.syncFailure(notice, onRetry: {}).onAction == nil)
  }
}
