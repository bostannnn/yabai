import FeatureLibraryShelves

extension AppUiState {
  public func toLibraryShelvesInput() -> LibraryShelvesInput {
    .init(selectedSource: selectedSource, items: items, progressByItemId: progressByItemId)
  }
  public func withLibraryShelvesState(_ shelves: LibraryShelvesState) -> Self {
    var result = self
    result.libraryShelvesState = shelves
    return result
  }
}
