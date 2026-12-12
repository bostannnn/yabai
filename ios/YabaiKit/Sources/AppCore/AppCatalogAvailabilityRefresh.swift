import CoreCommon
import CoreModel

private struct RemoteItemLocalStateRefreshAnchor: Hashable, Sendable {
  let downloaded: ModelStringSet
  let available: ModelStringSet
  let ids: ModelStringSet
  let availability: ModelStringSet
  let known: ModelStringSet
  let isKnown: Bool
  let refreshing: Bool
  init(_ state: AppUiState) {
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
    items: [ReadableItem]
  ) {
    let ids = items.remoteItemLocalStateScopeItemIds()
    let available = items.remoteItemLocalAvailabilityScopeIds()
    request &+= 1
    let ticket = request
    // Capture inside the reducer. The last published state may lag behind a pending recompute.
    var captured: RemoteItemLocalStateRefreshAnchor?
    updateState {
      let pending = $0.withRemoteItemLocalStateRefreshPending(
        itemIds: ids, availabilityScopeIds: available)
      captured = RemoteItemLocalStateRefreshAnchor(pending)
      return pending
    }
    guard let anchor = captured else { return }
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
        updateState { state in
          guard RemoteItemLocalStateRefreshAnchor(state) == anchor else { return state }
          return state.withRemoteItemLocalState(
            downloadedRemoteItemIds: result?.downloadedItemIds ?? anchor.downloaded,
            locallyAvailableRemoteItemIds: result?.locallyAvailableItemIds ?? anchor.available,
            itemIds: ids, availabilityScopeIds: available, isKnown: result != nil || anchor.isKnown,
            knownSourceLibraryScopeIds: result?.knownSourceLibraryScopeIds ?? anchor.known,
            isRefreshing: false)
        }
      }
    }
  }
}
