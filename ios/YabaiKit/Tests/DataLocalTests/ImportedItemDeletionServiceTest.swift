import CoreModel
import FeatureReaderCore
import Foundation
import Synchronization
import Testing
@testable import DataLocal

private final class DeletionSessionStore: ReaderSessionStore {
  let isHydratedFlow = CurrentValueFlow(true)
  let progressByItemIdFlow = CurrentValueFlow(ModelStringMap<ReaderProgressSnapshot>())
  let sessionByItemIdFlow = CurrentValueFlow(ModelStringMap<ReaderSessionSnapshot>())
  let cleared = Mutex<[String]>([])
  func getProgress(item: ReadableItem) -> ReaderProgressSnapshot? { nil }
  func saveProgress(item: ReadableItem, locator: ReaderLocator, isFinished: Bool, isExplicitUnreadReset: Bool,
    syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64) {}
  func replaceProgressIfCurrent(expected: ReaderProgressSnapshot, replacement: ReaderProgressSnapshot?) async throws -> Bool { false }
  func getSession(item: ReadableItem) -> ReaderSessionSnapshot? { nil }
  func updateSession(itemId: String, pageCount: Int?, preferences: ModelStringMap<String>) {}
  func clearProgress(itemId: String) {}
  func clearItem(itemId: String) { cleared.withLock { $0.append(itemId) } }
  func restoreItem(itemId: String) {}
}
struct ImportedItemDeletionServiceTest {
  @Test("added: deletion service returns all three outcomes and clears session only after removal") func outcomes() async throws {
    let folders = try LocalTestFolders(), repository = folders.repository(), sessions = DeletionSessionStore()
    let service = DefaultImportedItemDeletionService(localDocumentDataSource: repository, readerSessionStore: sessions)
    let imported = try #require(try await repository.import(url: folders.file("Delete.pdf")))
    var remote = imported; remote.isLocalImport = false
    #expect(try await service.delete(item: remote) == .NotImportedItem)
    #expect(repository.getImportedItems().count == 1); #expect(sessions.cleared.withLock { $0.isEmpty })
    #expect(try await service.delete(item: imported) == .Removed)
    #expect(repository.getImportedItems().isEmpty); #expect(sessions.cleared.withLock { $0 } == [imported.id])
    #expect(try await service.delete(item: imported) == .NotFound)
    #expect(sessions.cleared.withLock { $0 } == [imported.id])
    try await repository.awaitCoverWarmups()
  }
}
