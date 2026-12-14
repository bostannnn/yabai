import CoreCommon
import CoreDatabase
import CoreModel
import FeatureReaderCore
import GRDB
import Testing

@testable import AppCore
@testable import YabaiUI

struct ReaderWriteRecoveryTests {
  private func reject(_ h: ReaderPersistenceHarness, _ operation: String = "INSERT ON reading_progress") async throws {
    try await h.progress.dao.database.write { db in
      try db.execute(sql: """
        CREATE TRIGGER reject_write BEFORE \(operation)
        BEGIN SELECT RAISE(ABORT, 'injected write failure'); END
        """)
    }
  }

  private func recover(_ h: ReaderPersistenceHarness) async throws {
    try await h.progress.dao.database.write { db in try db.execute(sql: "DROP TRIGGER reject_write") }
  }

  @Test func flushReportsFailureAndRetriesLatestProgress() async throws {
    let h = try ReaderPersistenceHarness()
    let item = persistenceItem()
    try await h.store.hydrate()
    try await reject(h)
    h.store.saveProgress(item: item, locator: .init(locatorType: .PAGE, page: 4), pageCount: 12)
    try await h.drain()
    #expect(h.store.writeFailure.value != nil)
    #expect(try await h.progress.getAll().isEmpty)
    await #expect(throws: DatabaseError.self) { try await h.store.flushPendingWrites() }
    h.store.saveProgress(item: item, locator: .init(locatorType: .PAGE, page: 7))
    try await h.drain()
    try await recover(h)
    try await h.store.flushPendingWrites()
    #expect(h.store.writeFailure.value == nil)
    let reopened = RoomReaderSessionStore(
      readingProgressDao: h.progress, readerSessionStateDao: h.sessions, writeScope: h.scope)
    try await reopened.hydrate()
    #expect(reopened.getProgress(item: item)?.page == 7)
    #expect(reopened.getSession(item: item)?.pageCount == 12)
  }

  @Test func retryMakesProgressEvenIfOneBookStillFails() async throws {
    let h = try ReaderPersistenceHarness()
    try await reject(h)
    for id in ["blocked", "healthy"] {
      h.store.saveProgress(item: persistenceItem(id), locator: .init(locatorType: .PAGE, page: 5))
    }
    try await h.drain()
    try await recover(h)
    try await reject(h, "INSERT ON reading_progress WHEN NEW.itemId = 'blocked'")
    await #expect(throws: DatabaseError.self) { try await h.store.flushPendingWrites() }
    #expect(try persistenceSingle(await h.progress.getAll()).itemId == "healthy")
    #expect(h.store.writeFailure.value != nil)
    try await recover(h)
    try await h.store.flushPendingWrites()
    #expect(try await h.progress.getAll().count == 2)
    #expect(h.store.writeFailure.value == nil)
  }

  @Test func deletionSupersedesFailedInsertAndRetriesFailedDelete() async throws {
    let h = try ReaderPersistenceHarness()
    let item = persistenceItem()
    try await reject(h)
    h.store.saveProgress(item: item, locator: .init(locatorType: .PAGE, page: 4))
    try await h.drain()
    h.store.clearItem(itemId: item.id)
    try await h.drain()
    try await recover(h)
    try await h.store.flushPendingWrites()
    #expect(try await h.progress.getAll().isEmpty)
    #expect(h.store.writeFailure.value == nil)

    h.store.restoreItem(itemId: item.id)
    h.store.saveProgress(item: item, locator: .init(locatorType: .PAGE, page: 6), pageCount: 12)
    try await h.store.flushPendingWrites()
    try await reject(h, "DELETE ON reading_progress")
    h.store.clearItem(itemId: item.id)
    await #expect(throws: DatabaseError.self) { try await h.store.flushPendingWrites() }
    #expect(try await h.sessions.getAll().isEmpty)
    #expect(try await h.progress.getAll().count == 1)
    try await recover(h)
    try await h.store.flushPendingWrites()
    #expect(try await h.progress.getAll().isEmpty)
  }

  @MainActor @Test func retryActionRestoresSessionAndDismissesError() async throws {
    let h = try ReaderPersistenceHarness()
    let toasts = AppToastState()
    let observer = Task { try await AppToasts.observeReaderWrites(h.store, toasts: toasts) }
    defer { observer.cancel() }
    try await reject(h, "INSERT ON reader_session_state")
    h.store.updateSession(item: persistenceItem(), preferences: ["epub.fontSize": "1.05"])
    try await h.drain()
    for _ in 0..<100 where toasts.current == nil { try await Task.sleep(for: .milliseconds(10)) }
    let shown = try #require(toasts.current)
    #expect(shown.message.isError && shown.message.actionLabel == "Retry")
    try await recover(h)
    toasts.performAction(shown)
    try await h.drain()
    let row = try persistenceSingle(await h.sessions.getAll())
    #expect(row.preferencesJson.toReaderPreferencesMap()["epub.fontSize"] == "1.05")
    #expect(h.store.writeFailure.value == nil)
    #expect(toasts.current == nil)
  }
}
