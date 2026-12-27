import CoreCommon
import CoreModel

private struct RemoteItemLocalStateRefreshAnchor: Hashable, Sendable {
  let catalog: CatalogListIdentity
  let downloaded: ModelStringSet
  let available: ModelStringSet
  let ids: ModelStringSet
  let availability: ModelStringSet
  let known: ModelStringSet
  let isKnown: Bool
  let refreshing: Bool
  init(_ state: AppUiState) {
    catalog = state.itemsIdentity
    downloaded = state.downloadedRemoteItemIds
    available = state.locallyAvailableRemoteItemIds
    ids = state.remoteItemLocalStateItemIds
    availability = state.remoteItemLocalAvailabilityScopeIds
    known = state.remoteItemLocalStateKnownSourceLibraryScopeIds
    isKnown = state.isRemoteItemLocalStateKnown
    refreshing = state.isRemoteItemLocalStateRefreshing
  }
}

@MainActor final class AppCatalogAvailabilityRefresh {
  private var request: UInt64 = 0
  private var job: Task<Void, Error>?
  func start(
    scope: TaskScope, assembler: AppLibraryStateAssembler, updateState: @escaping AppUiStateUpdater,
    remote: RemoteItemScopeIds? = nil
  ) {
    request &+= 1
    let ticket = request
    // A download callback can still see the previous screen. Take both the
    // scan inputs and the anchor from the latest state inside the reducer.
    var captured: (RemoteItemLocalStateRefreshAnchor, [ReadableItem])?
    updateState { state in
      let current: RemoteItemScopeIds
      if let remote, sharesCatalogStorage(remote.items, state.items) { current = remote }
      else { current = RemoteItemScopeIds.of(state.items) }
      let pending = state.withRemoteItemLocalStateRefreshPending(
        itemIds: current.itemIds, availabilityScopeIds: current.availabilityScopeIds)
      captured = (RemoteItemLocalStateRefreshAnchor(pending), state.items)
      return pending
    }
    guard let (anchor, items) = captured, request == ticket else { return }
    job?.cancel()
    job = scope.launch { [self] in
      let result: RemoteItemLocalState?
      do {
        result = try await assembler.loadRemoteItemLocalState(items: items)
      } catch {
        try Task.checkCancellation()
        if isCancellation(error) { throw CancellationError() }
        result = nil
      }
      try await MainActor.run {
        try Task.checkCancellation()
        guard self.request == ticket else { return }
        self.job = nil
        var retry = false
        updateState { state in
          guard RemoteItemLocalStateRefreshAnchor(state) == anchor else {
            // A completed replacement (e.g. a deletion) has already settled its own marks.
            guard state.isRemoteItemLocalStateRefreshing else { return state }
            retry = true
            var next = state
            next.isRemoteItemLocalStateRefreshing = false
            return next
          }
          return state.withRemoteItemLocalState(
            downloadedRemoteItemIds: result?.downloadedItemIds ?? anchor.downloaded,
            locallyAvailableRemoteItemIds: result?.locallyAvailableItemIds ?? anchor.available,
            itemIds: anchor.ids, availabilityScopeIds: anchor.availability, isKnown: result != nil || anchor.isKnown,
            knownSourceLibraryScopeIds: result?.knownSourceLibraryScopeIds ?? anchor.known,
            isRefreshing: false)
        }
        if retry, self.request == ticket {
          self.start(scope: scope, assembler: assembler, updateState: updateState)
        }
      }
    }
  }
}
