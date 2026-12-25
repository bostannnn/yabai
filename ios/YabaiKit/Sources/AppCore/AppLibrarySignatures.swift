import CoreModel
import FeatureLibrary

final class CatalogListIdentity: Hashable, Sendable {
  static func == (a: CatalogListIdentity, b: CatalogListIdentity) -> Bool { a === b }
  func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

// Compare only while both buffers are alive. Never store an address as the identity of a list.
func sharesCatalogStorage<T>(_ a: [T], _ b: [T]) -> Bool {
  a.count == b.count
    && a.withUnsafeBufferPointer { left in
      b.withUnsafeBufferPointer { right in left.baseAddress == right.baseAddress }
    }
}

struct LibraryPresentationViewKey: Hashable, Sendable {
  let selectedSource: SourceType
  let selectedSeriesKeys: ModelOrderedMap<SourceType, [UInt16]>
  let filters: LibraryFilterState
  let searchQuery: [UInt16]
  let sortMode: LibrarySortMode
  let sortReversed: Bool
}
struct AppLibraryDerivedStateSignature: Hashable, Sendable {
  let view: LibraryPresentationViewKey
  let libraries: CatalogListIdentity
  let items: CatalogListIdentity
  let progressByItemId: ModelStringMap<ItemProgressSummary>
  let journalEntryByItemId: ModelStringMap<ItemJournalEntry>
  let downloadedRemoteItemIds: ModelStringSet
  let locallyAvailableRemoteItemIds: ModelStringSet
  let downloadingRemoteItemIds: ModelStringSet
}
struct AppLibraryShelvesStateSignature: Hashable, Sendable {
  let selectedSource: SourceType
  let items: CatalogListIdentity
  let progressByItemId: ModelStringMap<ItemProgressSummary>
}
extension AppUiState {
  var seriesKeysForPresentation: ModelOrderedMap<SourceType, [UInt16]> {
    ModelOrderedMap(selectedSeriesKeys.map { ($0.key, textKey($0.value)) })
  }
  var libraryPresentationViewKey: LibraryPresentationViewKey {
    .init(
      selectedSource: selectedSource, selectedSeriesKeys: seriesKeysForPresentation,
      filters: selectedLibraryFilters,
      searchQuery: textKey(selectedLibrarySearchQuery), sortMode: selectedLibrarySortMode,
      sortReversed: selectedLibrarySortReversed)
  }
  var libraryDerivedStateSignature: AppLibraryDerivedStateSignature {
    .init(
      view: libraryPresentationViewKey, libraries: librariesIdentity, items: itemsIdentity,
      progressByItemId: progressByItemId,
      journalEntryByItemId: journalSnapshot.entryByItemId,
      downloadedRemoteItemIds: downloadedRemoteItemIds,
      locallyAvailableRemoteItemIds: locallyAvailableRemoteItemIds,
      downloadingRemoteItemIds: downloadingRemoteItemIds)
  }
  var libraryShelvesStateSignature: AppLibraryShelvesStateSignature {
    .init(selectedSource: selectedSource, items: itemsIdentity, progressByItemId: progressByItemId)
  }
  var shouldShowLibraryShelvesLoading: Bool {
    shouldReserveLibraryShelvesSlot && !isSelectedSourceHydrated && !libraryShelvesState.hasContent
  }
}
