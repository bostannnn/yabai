import CoreCommon
import CoreModel
import FeatureLibrary
import FeatureReaderCore

@MainActor public final class AppLibraryProgressRefreshCoordinator {
  private let assembler: AppLibraryStateAssembler
  private let store: any ReaderSessionStore
  private var requestId: UInt64 = 0
  private var job: Task<Void, Error>?
  public init(
    libraryStateAssembler: AppLibraryStateAssembler, readerSessionStore: any ReaderSessionStore
  ) {
    assembler = libraryStateAssembler
    store = readerSessionStore
  }
  public func refresh(
    scope: TaskScope, stateProvider: @escaping AppUiStateProvider,
    updateState: @escaping AppUiStateUpdater,
    refreshDownloadedRemoteItemIds: @escaping @MainActor @Sendable ([ReadableItem]) -> Void
  ) {
    let state = stateProvider()
    let items = state.items
    let identity = state.itemsIdentity
    requestId &+= 1
    let ticket = requestId
    job?.cancel()
    job = scope.launch { [self, assembler, store] in
      let progress: ModelStringMap<ItemProgressSummary>
      do {
        try Task.checkCancellation()
        progress = try assembler.summaries(items, from: store)
      } catch {
        await MainActor.run { if ticket == self.requestId { self.job = nil } }
        throw error
      }
      try await self.finish(ticket, items, identity, stateProvider) { current in
        updateState {
          var result = $0
          result.progressByItemId = progress
          return result
        }
        refreshDownloadedRemoteItemIds(current)
      }
    }
  }
  private func finish(
    _ ticket: UInt64, _ items: [ReadableItem], _ identity: CatalogListIdentity,
    _ provider: AppUiStateProvider,
    _ apply: @MainActor @Sendable ([ReadableItem]) -> Void
  ) async throws {
    defer { if ticket == requestId { job = nil } }
    try Task.checkCancellation()
    guard ticket == requestId else { return }
    let current = provider()
    if current.itemsIdentity !== identity {
      guard await sameIDs(current.items, items) else { return }
    }
    try Task.checkCancellation()
    guard ticket == requestId, provider().itemsIdentity === current.itemsIdentity else { return }
    apply(current.items)
  }
  private nonisolated func sameIDs(_ a: [ReadableItem], _ b: [ReadableItem]) async -> Bool {
    ModelStringSet(a.lazy.map(\.id)) == ModelStringSet(b.lazy.map(\.id))
  }
}

/// The catalog can arrive before a sync has saved the last book's progress, or after it.
/// Compare only connection flags and the catalog token off the main actor.
func refreshAfterSyncs<States: AsyncSequence & Sendable>(
  states: States, refresh: @MainActor @Sendable () -> Void
) async throws where States.Element == AppUiState {
  var hasSynced = false
  var wasSyncing = false
  var previous: CatalogListIdentity?
  for try await state in states {
    try Task.checkCancellation()
    let syncing = state.connections.contains { $0.value.isConnecting }
    guard syncing != wasSyncing || previous !== state.itemsIdentity else { continue }
    previous = state.itemsIdentity
    wasSyncing = syncing
    if syncing { hasSynced = true }
    else if hasSynced { await refresh() }
  }
  try Task.checkCancellation()
}
