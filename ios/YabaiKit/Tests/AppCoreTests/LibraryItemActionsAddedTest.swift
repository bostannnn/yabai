import AppCore
import CoreModel
import DataLocal
import FeatureReaderCore
import Foundation
import Testing

@MainActor struct LibraryItemActionsAddedTest {
  @Test func addedImportForwardsPickedURLAndReturnsDocument() async throws {
    let source = LibraryTestDocuments()
    let url = URL(fileURLWithPath: "/picked/The Salt Orchard.epub")
    let result = try await ImportDocumentUseCase(localDocumentRepository: source)(uri: url)
    #expect(source.importedURL.withLock { $0 } == url)
    #expect(result.importedItem == importedBook)
    #expect(source.getImportedItems() == [importedBook])
  }
  private func deletion(_ h: LibraryCatalogHarness) -> DeleteImportedItemUseCase {
    DeleteImportedItemUseCase(
      importedItemDeletionService: DefaultImportedItemDeletionService(
        localDocumentDataSource: h.documents, readerSessionStore: h.reader.store))
  }
  @Test func addedDeleteImportedItemRemovedAlsoClearsProgress() async throws {
    let h = try LibraryCatalogHarness([])
    h.documents.importedItemsFlow.set([importedBook])
    h.reader.store.progressByItemIdFlow.set([
      importedBook.id: .init(itemId: importedBook.id, locatorType: .CFI, page: 5)
    ])
    let result = try await deletion(h)(item: importedBook)
    #expect(result.outcome == .Removed)
    #expect(result.removed)
    #expect(h.documents.getImportedItems().isEmpty)
    #expect(h.reader.store.getProgress(item: importedBook) == nil)
    try await h.reader.drain()
  }
  @Test func addedDeleteImportedItemNotFound() async throws {
    let h = try LibraryCatalogHarness([])
    let result = try await deletion(h)(item: importedBook)
    #expect(result.outcome == .NotFound)
    #expect(!result.removed)
  }
  @Test func addedDeleteImportedItemNotImportedItem() async throws {
    let h = try LibraryCatalogHarness([grimmoryBook])
    let result = try await deletion(h)(item: grimmoryBook)
    #expect(result.outcome == .NotImportedItem)
    #expect(!result.removed)
  }
  @Test func addedRemoteSeriesDeleteScansWholeCatalogAndRefreshesCache() async throws {
    let issues = [akiraIssue(1), akiraIssue(2)]
    let items = issues + [grimmoryBook, importedBook]
    let roots = try deriveSeriesGrouping(sourceType: .KAVITA, items: issues).rootItems
    let series = try #require(roots.first { $0.isSeriesContainer() })
    let cache = InMemoryRemoteItemLocalStateCache()
    let comics = LibraryTestDownloads(ModelStringSet(issues.map(\.id)))
    let books = LibraryTestDownloads([grimmoryBook.id], source: .GRIMMORY)
    let assembler = AppLibraryStateAssembler(
      localDocumentRepository: LibraryTestDocuments(), remoteDownloadDataSources: [comics, books],
      remoteItemLocalStateCache: cache)
    let before = try await assembler.loadRemoteItemLocalState(items: items)
    #expect(before.locallyAvailableItemIds.contains(series.id))
    let useCase = DeleteRemoteLocalFileUseCase(
      remoteDownloadDataSources: [comics, books], libraryStateAssembler: assembler)
    let result = try await useCase(item: series, items: items)
    #expect(comics.deleted.withLock { $0 } == issues.map(\.id))
    #expect(books.deleted.withLock { $0 }.isEmpty)
    #expect(result.downloadedRemoteItemIds == [grimmoryBook.id])
    #expect(result.locallyAvailableRemoteItemIds == [grimmoryBook.id])
    #expect(cache.load(items: items)?.downloadedItemIds == [grimmoryBook.id])
    #expect(cache.load(items: items)?.locallyAvailableItemIds == [grimmoryBook.id])
  }
}
