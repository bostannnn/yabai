import CoreModel
import FeatureLibrary
import FeatureLibraryShelves

// Four entries, ordered least to most recently used, including replacement writes.
private struct RetainedViews<Key: Equatable, Value> {
  private var entries: [(Key, Value)] = []
  mutating func get(_ key: Key) -> Value? {
    guard let index = entries.firstIndex(where: { $0.0 == key }) else { return nil }
    let entry = entries.remove(at: index)
    entries.append(entry)
    return entry.1
  }
  mutating func put(_ key: Key, _ value: Value) {
    entries.removeAll { $0.0 == key }
    entries.append((key, value))
    if entries.count > 4 { entries.removeFirst() }
  }
}

struct LibraryPresentation: Hashable, Sendable {
  let derived: LibraryDerivedState
  let libraryShelvesState: LibraryShelvesState
}
private struct RetainedLibraryPresentation {
  weak var items: CatalogListIdentity?
  let presentation: LibraryPresentation
}

extension AppUiState {
  var libraryPresentation: LibraryPresentation {
    LibraryPresentation(
      derived: .init(
        sourceItems: sourceItems, selectedLibraryFilterFacets: selectedLibraryFilterFacets,
        selectedSourceLibraryTitlesById: selectedSourceLibraryTitlesById,
        displayProgressByItemId: displayProgressByItemId,
        displayRatingByItemId: displayRatingByItemId, pageCountByItemId: displayPageCountByItemId,
        readingStatusByItemId: displayReadingStatusByItemId,
        remoteDownloadActionAvailability: remoteDownloadActionAvailability,
        visibleItems: visibleItems,
        libraryBrowseContextKey: libraryBrowseContextKey, hasAllBadges: libraryHasAllBadges),
      libraryShelvesState: libraryShelvesState)
  }
  func withLibraryPresentation(_ presentation: LibraryPresentation) -> Self {
    withLibraryDerivedState(presentation.derived).withLibraryShelvesState(
      presentation.libraryShelvesState)
  }
  var isLibraryPresentationActive: Bool { topLevel == .Library && activeReader == nil }
  func opensLibraryViewFrom(_ previous: Self) -> Bool {
    isLibraryPresentationActive
      && (!previous.isLibraryPresentationActive || selectedSource != previous.selectedSource
        || seriesKeysForPresentation != previous.seriesKeysForPresentation)
  }
}

extension LibraryShelvesState {
  fileprivate func hasOnlyCurrentItems(_ state: AppUiState) -> Bool {
    let books = allItems()
    if books.isEmpty { return true }
    let current = ModelStringSet(state.items.lazy.map(\.id))
    return books.allSatisfy { current.contains($0.id) }
  }
}

@MainActor final class AppLibraryRetainedPresentations {
  private var presentations = RetainedViews<
    LibraryPresentationViewKey, RetainedLibraryPresentation
  >()
  private var rootShelves = RetainedViews<SourceType, LibraryShelvesState>()

  func retain(_ state: AppUiState) {
    if state.shouldReserveLibraryShelvesSlot, state.libraryShelvesState.hasContent {
      rootShelves.put(state.selectedSource, state.libraryShelvesState.ready())
    }
    guard state.isLibraryPresentationActive, !state.libraryShelvesState.isLoading else { return }
    presentations.put(
      state.libraryPresentationViewKey,
      .init(items: state.itemsIdentity, presentation: state.libraryPresentation))
  }
  func presentationFor(_ state: AppUiState) -> LibraryPresentation? {
    guard let retained = presentations.get(state.libraryPresentationViewKey),
      retained.items === state.itemsIdentity
        || retained.presentation.libraryShelvesState.hasOnlyCurrentItems(state)
    else { return nil }
    return retained.presentation
  }
  func loadingRootShelvesFor(_ state: AppUiState) -> LibraryShelvesState? {
    guard let shelves = rootShelves.get(state.selectedSource), shelves.hasOnlyCurrentItems(state)
    else { return nil }
    return shelves.asLoading()
  }
}
