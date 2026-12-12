import CoreModel

extension AppUiState {
  public func withRemoteItemLocalState(
    downloadedRemoteItemIds: ModelStringSet, locallyAvailableRemoteItemIds: ModelStringSet,
    itemIds: ModelStringSet? = nil, availabilityScopeIds: ModelStringSet? = nil,
    isKnown: Bool = true, knownSourceLibraryScopeIds: ModelStringSet? = nil,
    isRefreshing: Bool = false
  ) -> Self {
    var result = self
    result.downloadedRemoteItemIds = downloadedRemoteItemIds
    result.locallyAvailableRemoteItemIds = locallyAvailableRemoteItemIds
    result.remoteItemLocalStateItemIds = itemIds ?? items.remoteItemLocalStateScopeItemIds()
    result.remoteItemLocalAvailabilityScopeIds = availabilityScopeIds ?? items.remoteItemLocalAvailabilityScopeIds()
    let known = knownSourceLibraryScopeIds ?? (isKnown ? items.remoteItemLocalStateSourceLibraryScopeIds() : [])
    result.remoteItemLocalStateKnownSourceLibraryScopeIds = known
    result.isRemoteItemLocalStateKnown = isKnown
      && items.remoteItemLocalStateSourceLibraryScopeIds().allSatisfy(known.contains)
    result.isRemoteItemLocalStateRefreshing = isRefreshing
    return result
  }

  public func withRemoteItemLocalStateRefreshPending(
    itemIds: ModelStringSet? = nil, availabilityScopeIds: ModelStringSet? = nil
  ) -> Self {
    let ids = itemIds ?? items.remoteItemLocalStateScopeItemIds()
    let availability = availabilityScopeIds ?? items.remoteItemLocalAvailabilityScopeIds()
    let sameScope = remoteItemLocalStateItemIds == ids && remoteItemLocalAvailabilityScopeIds == availability
    let wasKnown = sameScope && isRemoteItemLocalStateKnown
    var known = sameScope ? remoteItemLocalStateKnownSourceLibraryScopeIds : []
    if known.isEmpty && wasKnown { known = items.remoteItemLocalStateSourceLibraryScopeIds() }

    return withRemoteItemLocalState(
      downloadedRemoteItemIds: downloadedRemoteItemIds,
      locallyAvailableRemoteItemIds: locallyAvailableRemoteItemIds,
      itemIds: ids, availabilityScopeIds: availability, isKnown: wasKnown,
      knownSourceLibraryScopeIds: known, isRefreshing: true)
  }
}
