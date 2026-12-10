import CoreModel
import FeatureReaderCore

public enum ImportedItemDeletionOutcome: Hashable, Sendable {
  case Removed, NotImportedItem, NotFound
}
public protocol ImportedItemDeletionService: Sendable {
  func delete(item: ReadableItem) async throws -> ImportedItemDeletionOutcome
}
public final class DefaultImportedItemDeletionService: ImportedItemDeletionService {
  private let localDocumentDataSource: any LocalDocumentDataSource
  private let readerSessionStore: any ReaderSessionStore
  public init(localDocumentDataSource: any LocalDocumentDataSource, readerSessionStore: any ReaderSessionStore) {
    self.localDocumentDataSource = localDocumentDataSource; self.readerSessionStore = readerSessionStore
  }
  public func delete(item: ReadableItem) async throws -> ImportedItemDeletionOutcome {
    guard item.isLocalImport else { return .NotImportedItem }
    guard try await localDocumentDataSource.removeById(itemId: item.id) else { return .NotFound }
    readerSessionStore.clearItem(itemId: item.id)
    return .Removed
  }
}
