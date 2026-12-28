import CoreModel
import FeatureReaderCore
import Foundation
import Testing
@testable import AppCore
@testable import CoreCommon
@testable import YabaiUI

@MainActor struct AppOwnerRecoveryAddedTest {
  @Test(arguments: [true, false])
  func openFromLibraryDuringRemoval(online: Bool) async throws {
    let book = libraryBook()
    let h = try AppOwnerHarness(sampleItems: [book])
    defer { h.stop() }
    let files = h.kavitaDownloads
    files.stored.withLock { $0 = [book.id] }
    files.downloads.set([])
    if online { h.policy.markReachable(.KAVITA) } else { h.policy.markUnavailable(.KAVITA) }

    // Both taps happen before the deletion task can run on the main actor.
    h.owner.onDeleteRemoteLocalFile(book)
    h.owner.onItemSelected(book)
    #expect(h.owner.uiState.activeReader == nil)
    try await drainReaderScope(h.scope)
    #expect(files.deleted.withLock { $0 } == [book.id])
    if online {
      #expect(files.downloads.value == [book.id])
      #expect(files.storedDocumentUri(item: book) != nil)
      #expect(h.owner.uiState.selectedItemId == book.id)
      #expect(h.owner.uiState.activeReader == book.format)
    } else {
      #expect(files.downloads.value == [])
      #expect(h.owner.uiState.activeReader == nil)
      #expect(h.owner.remoteReaderIssue?.failure == .ServerUnreachable(.KAVITA))
    }
  }

  @Test func removingAnotherBookKeepsLibraryOpenSynchronous() throws {
    let book = libraryBook(), other = libraryBook("book-2")
    let h = try AppOwnerHarness(sampleItems: [book, other])
    defer { h.stop() }
    h.kavitaDownloads.stored.withLock { $0 = [book.id, other.id] }
    h.owner.onDeleteRemoteLocalFile(other)
    h.owner.onItemSelected(book)
    #expect(h.owner.uiState.selectedItemId == book.id)
    #expect(h.owner.uiState.activeReader == book.format)
  }

  @Test func refusedRemovalLeavesBookReadableOffline() async throws {
    let book = libraryBook()
    let h = try AppOwnerHarness(sampleItems: [book])
    defer { h.stop() }
    h.policy.markUnavailable(.KAVITA)
    h.kavitaDownloads.stored.withLock { $0 = [book.id] }
    h.kavitaDownloads.refuseRemoval.withLock { $0 = true }
    h.owner.onDeleteRemoteLocalFile(book)
    h.owner.onItemSelected(book)
    try await drainReaderScope(h.scope)
    #expect(h.owner.uiState.selectedItemId == book.id)
    #expect(h.owner.uiState.activeReader == book.format)
    #expect(h.owner.remoteReaderIssue == nil)
  }

  @Test func bulkUnreadPreservesNewPageDuringJournalWrite() async throws {
    let h = try AppOwnerHarness()
    defer { h.journal.releaseSave.open(); h.stop() }
    let books = (1...20).map(akiraIssue)
    let last = try #require(books.last)
    for book in books {
      h.sessions.saveProgress(item: book, locator: .init(locatorType: .PERCENT, percent: 1), isFinished: true)
    }
    h.journal.pauseUnread.set(true)
    h.owner.onSetReadStatus(books, markAsRead: false)
    try await libraryWait { h.journal.firstSave.opened.value }
    h.sessions.saveProgress(item: last, locator: .init(locatorType: .PAGE, page: 7), syncState: .DIRTY)
    let fresh = h.sessions.getProgress(item: last)
    h.journal.releaseSave.open()
    try await drainReaderScope(h.scope)
    #expect(h.sessions.getProgress(item: last) == fresh)
    #expect(books.dropLast().allSatisfy { h.sessions.getProgress(item: $0)?.isExplicitUnreadReset == true })
  }

  @Test func bulkMarkContinuesAfterJournalFailures() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let books = (1...4).map(akiraIssue)
    h.journal.failedProgressIds.set([akiraIssue(2).id, akiraIssue(3).id])
    h.owner.onSetReadStatus(books, markAsRead: true)
    #expect(h.sessions.getProgress(item: akiraIssue(1))?.isFinished == true)
    try await drainReaderScope(h.scope)
    #expect(books.allSatisfy { h.sessions.getProgress(item: $0)?.isFinished == true })
    #expect(h.journal.attempts.value == 4)
    let shown = try #require(h.owner.toasts.current)
    #expect(shown.id == 1)
    #expect(shown.message.isError)
    #expect(shown.message.text == "4 books marked as finished")
    #expect(shown.message.supportingText == "Couldn’t update your journal for 2 books.")
  }

  @Test func networkChangesDuringProbeGetOneFollowUp() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let sync = try #require(Mirror(reflecting: h.owner).descendant("sync") as? AppOwnerSync)
    h.owner.retrySelectedSourceConnection()
    try await libraryWait { h.probe.calls.value == 1 }
    sync.onNewConnection()
    sync.onNewConnection()
    #expect(h.probe.calls.value == 1)
    h.probe.gate.open()
    try await drainReaderScope(h.scope)
    #expect(h.probe.calls.value == 2)
    #expect(h.policy.reachabilityFor(.KAVITA) == .Online)
  }

  @Test func networkReturnAlsoRetriesOtherPendingSource() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let sync = try #require(Mirror(reflecting: h.owner).descendant("sync") as? AppOwnerSync)
    h.policy.markUnavailable(.GRIMMORY)
    var ui = h.owner.uiState
    ui.pendingRemoteSyncSummary = .init(groups: [
      .init(sourceType: .KAVITA, connectivityState: .Unknown, items: [])
    ])
    sync.state.publish(ui)
    h.probe.gate.open()
    sync.onNewConnection()
    try await drainReaderScope(h.scope)
    #expect(h.probe.calls.value == 1)
  }

  @Test(arguments: [false, true])
  func delayedSaveCannotOvertakeSecondSaveOrDelete(delete: Bool) async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let item = akiraIssue(1).toJournalEntry(
      rating: nil, reviewText: "", reviewedAtEpochMillis: nil, updatedAtEpochMillis: 0).toItemRef()
    h.journal.savedText.set("original")
    h.owner.saveJournalEntry(item, rating: 1, reviewText: "first")
    try await h.journal.firstSave.wait()
    if delete { h.owner.deleteItemJournal(item.itemId) }
    else { h.owner.saveJournalEntry(item, rating: 2, reviewText: "second") }
    // Give an independently launched write a chance to finish while the first is suspended.
    for _ in 0..<100 where h.journal.savedText.value == "original" {
      try await Task.sleep(for: .milliseconds(1))
    }
    h.journal.releaseSave.open()
    try await drainReaderScope(h.scope)
    #expect(h.journal.savedText.value == (delete ? nil : "second"))
  }

  @Test func addedNetworkReturnImmediatelyAfterStartRetriesOfflineSource() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    h.probe.budget.set(false)
    h.policy.markUnavailable(.KAVITA)
    try h.owner.start()
    #expect(h.owner.uiState.selectedSourceConnectivity == .Offline)
    h.network.current.set(.init(isAvailable: true, defaultNetworkId: 7))
    try await libraryWait { h.probe.calls.value == 1 }
    h.probe.gate.open()
    try await libraryWait { h.owner.uiState.selectedSourceConnectivity == .Online }
    #expect(h.owner.uiState.progressSyncNotice == nil)
  }

  @Test func addedStartupErrorUsesSourceNameAndExplicitRetryRegistersImmediately() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    h.probe.failure.set(.userAuthenticationRequired)
    try h.owner.start()
    h.probe.gate.open()
    try await libraryWait { h.owner.uiState.connection(.KAVITA).isError }
    #expect(h.owner.uiState.connection(.KAVITA).message == "Unable to check Kavita: Probe interrupted")
    #expect(!h.owner.uiState.connection(.GRIMMORY).isError)
    h.probe.gate.opened.set(false)
    h.probe.failure.set(nil)
    h.owner.retrySelectedSourceConnection()
    #expect(h.policy.reachabilityFor(.KAVITA) == .Checking)
    h.probe.gate.open()
    try await libraryWait { h.probe.calls.value == 2 && h.owner.uiState.selectedSourceConnectivity == .Online }
  }

  @Test func addedCancelledProbeDoesNotPublishAnErrorOrToast() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    h.probe.failure.set(.cancelled)
    h.probe.gate.open()
    h.owner.retrySelectedSourceConnection()
    #expect(h.policy.reachabilityFor(.KAVITA) == .Checking)
    try await drainReaderScope(h.scope)
    #expect(h.probe.calls.value == 1)
    try h.owner.start()
    try await libraryWait { h.probe.calls.value == 2 }
    h.owner.onCleared()
    try await drainReaderScope(h.scope)
    #expect(h.owner.toasts.current == nil)
    #expect(!h.owner.uiState.connection(.KAVITA).isError)
    #expect(h.owner.uiState.progressSyncNotice == nil)
  }

  @Test func addedInvalidProgressDuringImportKeepsPublishedSelectionAndThrows() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    h.owner.onTopLevelSelected(.Settings)
    let before = h.owner.uiState
    let route = h.route.restore()
    h.sessions.progressByItemIdFlow.set([
      grimmoryBook.id: .init(itemId: grimmoryBook.id, locatorType: .PERCENT, percent: .nan)
    ])
    await #expect(throws: LibraryProgressError.invalidPercentage) {
      try await h.owner.importDocument(URL(fileURLWithPath: "/imports/akira.cbz"))
    }
    #expect(h.owner.uiState == before)
    #expect(h.route.restore() == route)
    #expect(h.owner.toasts.current == nil)
  }
}
