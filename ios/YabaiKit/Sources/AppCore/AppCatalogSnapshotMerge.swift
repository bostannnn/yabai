import CoreModel

/// A cached snapshot may cover only some libraries. Replace those scopes and retain the other
/// known IDs only when both the document set and the container set still match.
struct AppCatalogSnapshotMerge: Sendable {
  let snapshot: AppCatalogSnapshot
  let activeItemIds: ModelStringSet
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
    ids = remote.itemIds
    availability = remote.availabilityScopeIds
    scopes = remote.sourceLibraryScopeIds
    let knownScopes = snapshot.remoteItemLocalStateKnownSourceLibraryScopeIds
    let known = knownScopes.isEmpty ? [] : snapshot.items.remoteItemLocalStateCacheScopes()
      .filter { knownScopes.contains($0.sourceLibraryScopeId) }
    knownItems = ModelStringSet(known.flatMap(\.itemIds))
    knownAvailability = ModelStringSet(known.flatMap(\.availabilityScopeIds))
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
    next.libraries = snapshot.libraries
    // The scope cache already verified every item. Share its equal array with the index
    // and publication, but still renew the scheduling token for every snapshot.
    next.replaceCatalogItems(remote.items)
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
    return next
  }
}
