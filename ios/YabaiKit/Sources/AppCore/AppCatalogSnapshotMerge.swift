import CoreModel
import FeatureLibrary

/// A cached snapshot may cover only some libraries. Replace those scopes and retain the other
/// known IDs only when both the document set and the container set still match.
struct AppCatalogSnapshotMerge: Sendable {
  private(set) var snapshot: AppCatalogSnapshot
  private(set) var activeItemIds: ModelStringSet
  let remote: RemoteItemScopeIds
  private let ids: ModelStringSet
  private let availability: ModelStringSet
  private let scopes: ModelStringSet
  private let knownItems: ModelStringSet
  private let knownAvailability: ModelStringSet

  init(_ snapshot: AppCatalogSnapshot) {
    self.snapshot = snapshot
    activeItemIds = ModelStringSet(snapshot.items.lazy.map(\.id))
    remote = RemoteItemScopeIds.of(snapshot.items)
    // The scope cache already verified every item. Share its equal array with the index and publication.
    self.snapshot.items = remote.items
    ids = remote.itemIds
    availability = remote.availabilityScopeIds
    scopes = remote.sourceLibraryScopeIds
    let knownScopes = snapshot.remoteItemLocalStateKnownSourceLibraryScopeIds
    let known = knownScopes.isEmpty ? [] : snapshot.items.remoteItemLocalStateCacheScopes()
      .filter { knownScopes.contains($0.sourceLibraryScopeId) }
    knownItems = ModelStringSet(known.flatMap(\.itemIds))
    knownAvailability = ModelStringSet(known.flatMap(\.availabilityScopeIds))
  }

  /// The same catalog with other imports. The remote scopes leave local books out, so they stay as they are.
  func withImports(
    _ imports: [ReadableItem], progress: ModelStringMap<ItemProgressSummary>
  ) -> Self {
    var next = self
    for item in snapshot.importedItems {
      next.activeItemIds.remove(item.id)
      next.snapshot.progressByItemId[item.id] = nil
    }
    for item in imports { next.activeItemIds.insert(item.id) }
    for (id, summary) in progress { next.snapshot.progressByItemId[id] = summary }
    next.snapshot.items = snapshot.catalogItems + imports
    return next
  }

  func apply(_ state: AppUiState) -> AppUiState {
    let compatible =
      state.remoteItemLocalStateItemIds == ids
      && state.remoteItemLocalAvailabilityScopeIds == availability
    func merge(
      _ old: ModelStringSet, _ scope: ModelStringSet, _ known: ModelStringSet,
      _ incoming: ModelStringSet
    ) -> ModelStringSet {
      var result = ModelStringSet()
      if compatible {
        for id in old
        where scope.contains(id) && (!snapshot.includesRemoteItemLocalState || !known.contains(id))
        { result.insert(id) }
      }
      if snapshot.includesRemoteItemLocalState { for id in incoming { result.insert(id) } }
      return result
    }
    var next = state
    if state.libraries != snapshot.libraries { next.libraries = snapshot.libraries }
    // With a saved startup window, hydration changes the effective list even when the
    // stored rows match. The ordered scope isn't otherwise in the scheduling signature.
    let windowChanged = state.isSelectedSourceHydrated != snapshot.hydratedSources.contains(state.selectedSource)
      && !state.isSeriesBrowseActive
      && state.coldStartOrderedItemIdsBySource[state.selectedSource]?.isEmpty == false
    if windowChanged || state.items != snapshot.items {
      next.replaceCatalogItems(snapshot.items)
    }
    next.progressByItemId = snapshot.progressByItemId
    next.downloadedRemoteItemIds = merge(
      state.downloadedRemoteItemIds, ids, knownItems, snapshot.downloadedRemoteItemIds)
    next.locallyAvailableRemoteItemIds = merge(
      state.locallyAvailableRemoteItemIds, availability, knownAvailability,
      snapshot.locallyAvailableRemoteItemIds)
    var known = compatible ? state.remoteItemLocalStateKnownSourceLibraryScopeIds : []
    if compatible, known.isEmpty, state.isRemoteItemLocalStateKnown { known = scopes }
    for id in snapshot.remoteItemLocalStateKnownSourceLibraryScopeIds { known.insert(id) }
    next.remoteItemLocalStateItemIds = ids
    next.remoteItemLocalAvailabilityScopeIds = availability
    next.remoteItemLocalStateKnownSourceLibraryScopeIds = known
    next.isRemoteItemLocalStateKnown = scopes.allSatisfy(known.contains)
    next.isRemoteItemLocalStateRefreshing = !scopes.isEmpty
    next.hydratedSources = snapshot.hydratedSources
    next.themeMode = snapshot.themeMode
    next.selectedSeriesKeys = retainedSeriesKeys(
      seriesKeys: state.selectedSeriesKeys, selectedSource: state.selectedSource,
      items: snapshot.items, hydratedSources: snapshot.hydratedSources)
    return next.withSeriesFiltersApart()
  }
}
