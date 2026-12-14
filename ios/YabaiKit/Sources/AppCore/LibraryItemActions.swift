import CoreModel
import DataLocal
import FeatureDownloads
import Foundation

public struct ImportDocumentResult: Hashable, Sendable {
  public let importedItem: ReadableItem?
  public init(importedItem: ReadableItem?) { self.importedItem = importedItem }
}
public struct ImportDocumentUseCase: Sendable {
  private let repository: any LocalDocumentDataSource
  public init(localDocumentRepository: any LocalDocumentDataSource) {
    repository = localDocumentRepository
  }
  public func callAsFunction(uri: URL) async throws -> ImportDocumentResult {
    try await .init(importedItem: repository.import(url: uri))
  }
}

public struct DeleteImportedItemResult: Hashable, Sendable {
  public let outcome: ImportedItemDeletionOutcome
  public var removed: Bool { outcome == .Removed }
  public init(outcome: ImportedItemDeletionOutcome) { self.outcome = outcome }
}
public struct DeleteImportedItemUseCase: Sendable {
  private let service: any ImportedItemDeletionService
  public init(importedItemDeletionService: any ImportedItemDeletionService) {
    service = importedItemDeletionService
  }
  public func callAsFunction(item: ReadableItem) async throws -> DeleteImportedItemResult {
    try await .init(outcome: service.delete(item: item))
  }
}

public struct DeleteRemoteLocalFileResult: Hashable, Sendable {
  public let downloadedRemoteItemIds: ModelStringSet
  public let locallyAvailableRemoteItemIds: ModelStringSet
  public init(
    downloadedRemoteItemIds: ModelStringSet, locallyAvailableRemoteItemIds: ModelStringSet
  ) {
    self.downloadedRemoteItemIds = downloadedRemoteItemIds
    self.locallyAvailableRemoteItemIds = locallyAvailableRemoteItemIds
  }
}
public struct DeleteRemoteLocalFileUseCase: Sendable {
  private let sources: [any RemoteItemDownloadDataSource]
  private let assembler: AppLibraryStateAssembler
  public init(
    remoteDownloadDataSources: [any RemoteItemDownloadDataSource],
    libraryStateAssembler: AppLibraryStateAssembler
  ) {
    sources = remoteDownloadDataSources
    assembler = libraryStateAssembler
  }
  public func callAsFunction(item: ReadableItem, items: [ReadableItem]) async throws
    -> DeleteRemoteLocalFileResult
  {
    for actionItem in resolveRemoteDownloadActionItems(selectedItem: item, items: items) {
      try Task.checkCancellation()
      _ = try await sources.downloadDataSourceFor(item: actionItem)?.deleteStoredDocument(
        item: actionItem)
    }
    let local = try await assembler.loadRemoteItemLocalState(items: items)
    return .init(
      downloadedRemoteItemIds: local.downloadedItemIds,
      locallyAvailableRemoteItemIds: local.locallyAvailableItemIds)
  }
}
