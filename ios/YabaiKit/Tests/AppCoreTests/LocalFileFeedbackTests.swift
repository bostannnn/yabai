import Foundation
import Testing
@testable import AppCore
@testable import YabaiUI

@MainActor struct LocalFileFeedbackTests {
  @Test func lateImportAddsBookWithoutReplacingNewReader() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let app = h.owner
    app.onDocumentImported(URL(fileURLWithPath: "/imports/akira.cbz"))
    // Both actions happen before the queued import gets its first MainActor turn.
    app.onItemSelected(akiraIssue(1))
    try #require(app.uiState.selectedItemId == akiraIssue(1).id)
    try await libraryWait { app.toasts.current?.message.icon == .added }
    #expect(app.uiState.items.contains(ownerCBZ))
    #expect(app.uiState.selectedItemId == akiraIssue(1).id)
    #expect(app.uiState.activeReader == .CBZ)
  }

  @Test func unreadableImportPreservesOpenReader() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let app = h.owner
    app.onItemSelected(akiraIssue(1))
    try #require(app.uiState.selectedItemId == akiraIssue(1).id)
    app.onDocumentImported(URL(fileURLWithPath: "/imports/bad.bin"))
    try await libraryWait { app.toasts.current?.message.text == AppToasts.unreadableFile().text }
    #expect(app.uiState.selectedItemId == akiraIssue(1).id)
    #expect(app.uiState.activeReader == .CBZ)
  }

  @Test func failedImportReportsStorageAndAllowsRetry() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let app = h.owner
    try app.start()
    let url = URL(fileURLWithPath: "/imports/akira.cbz")
    h.documents.failure.set(.fileWriteOutOfSpace)
    app.onDocumentImported(url)
    try await libraryWait { app.toasts.current?.message.isError == true }
    #expect(app.toasts.current?.message.text == "Not enough storage to import")
    #expect(app.uiState.activeReader == nil)
    h.documents.failure.set(nil)
    app.onDocumentImported(url)
    try await libraryWait { app.toasts.current?.message.icon == .added }
    #expect(app.uiState.selectedItem == ownerCBZ)
  }

  @Test func providerErrorsDoNotExposeFilenamesAndWrappedStorageErrorsAreRecognized() {
    let error = CocoaError(.fileReadNoPermission, userInfo: [NSFilePathErrorKey: "/private/book.pdf"])
    let message = AppToasts.importFailed(error)
    #expect(message.isError)
    #expect(message.text == "Couldn’t import the book")
    #expect(message.supportingText?.contains("book.pdf") == false)
    let wrapped = CocoaError(
      .fileWriteUnknown, userInfo: [NSUnderlyingErrorKey: POSIXError(.ENOSPC) as NSError])
    #expect(AppToasts.importFailed(wrapped).text == "Not enough storage to import")
  }

  @Test func failedDeletionKeepsTheLibraryItemAndShowsAnError() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let app = h.owner
    try app.start()
    app.onDocumentImported(URL(fileURLWithPath: "/imports/akira.cbz"))
    try await libraryWait { app.uiState.selectedItem == ownerCBZ }
    h.documents.failure.set(.fileWriteNoPermission)
    app.onDeleteImportedItem(ownerCBZ)
    try await libraryWait { app.toasts.current?.message.isError == true }
    #expect(app.toasts.current?.message.text == AppToasts.removalFailed().text)
    #expect(h.documents.getImportedItems() == [ownerCBZ])
  }
}
