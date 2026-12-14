import DataRepository
import FeatureLibraryShelves
import FeatureReaderCore

public protocol LibraryShelvesInputResolver: Sendable {
  func resolve(state: AppUiState) async throws -> LibraryShelvesInput?
}

public struct AppLibraryShelvesInputResolver: LibraryShelvesInputResolver {
  private let source: any LibraryShelvesInputSource
  private let assembler: AppLibraryStateAssembler
  private let store: any ReaderSessionStore
  public init(
    shelvesInputSource: any LibraryShelvesInputSource,
    libraryStateAssembler: AppLibraryStateAssembler, readerSessionStore: any ReaderSessionStore
  ) {
    source = shelvesInputSource
    assembler = libraryStateAssembler
    store = readerSessionStore
  }
  public func resolve(state: AppUiState) async throws -> LibraryShelvesInput? {
    guard state.selectedSource.profile.libraryShelvesFromDatabase else { return nil }
    let items = try await source.shelvesInputItems(source: state.selectedSource)
    return .init(
      selectedSource: state.selectedSource, items: items,
      progressByItemId: try assembler.summaries(items, from: store))
  }
}
