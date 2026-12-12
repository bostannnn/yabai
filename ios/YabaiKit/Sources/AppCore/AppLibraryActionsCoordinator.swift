import CoreCommon
import CoreModel
import FeatureLibrary
import Foundation

@MainActor public final class AppLibraryActionsCoordinator {
  private let importer: ImportDocumentUseCase
  private let deleteImport: DeleteImportedItemUseCase
  private let deleteLocal: DeleteRemoteLocalFileUseCase
  private let covers: RemoteCoverController
  public init(
    importDocumentUseCase: ImportDocumentUseCase,
    deleteImportedItemUseCase: DeleteImportedItemUseCase,
    deleteRemoteLocalFileUseCase: DeleteRemoteLocalFileUseCase,
    remoteCoverController: RemoteCoverController
  ) {
    importer = importDocumentUseCase
    deleteImport = deleteImportedItemUseCase
    deleteLocal = deleteRemoteLocalFileUseCase
    covers = remoteCoverController
  }
  public func importDocument(uri: URL) async throws -> ImportDocumentResult {
    try await importer(uri: uri)
  }
  public func deleteImportedItem(item: ReadableItem) async throws -> DeleteImportedItemResult {
    try await deleteImport(item: item)
  }
  public func deleteRemoteLocalFile(item: ReadableItem, items: [ReadableItem]) async throws
    -> DeleteRemoteLocalFileResult
  {
    try await deleteLocal(item: item, items: items)
  }
  public func coverImageUrlFor(item: ReadableItem, variant: LibraryCoverImageVariant) -> String? {
    covers.coverImageUrlFor(item: item, variant: variant)
  }
  public func prepareCoverSource(sourceType: SourceType) {
    covers.prepareSource(sourceType: sourceType)
  }
  public func coverPrefetchKeyFor(item: ReadableItem, variant: LibraryCoverImageVariant) -> String?
  { covers.coverPrefetchKeyFor(item: item, variant: variant) }
  public var coverResetGeneration: CurrentValueFlow<Int64> { covers.coverResetGeneration }
  public func ensureCoverCached(
    item: ReadableItem, variant: LibraryCoverImageVariant, scope: TaskScope,
    onError: @escaping @MainActor @Sendable (String) -> Void
  ) {
    covers.ensureCoverCached(item: item, variant: variant, scope: scope, onError: onError)
  }
  public func onLibraryViewportScrollingChanged(isScrolling: Bool) {
    covers.onLibraryViewportScrollingChanged(isScrolling: isScrolling)
  }
}
