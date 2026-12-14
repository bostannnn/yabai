import CoreModel

@MainActor public struct AppInitialUiStateFactory {
  let navigation: AppNavigationController
  let route: any AppActiveRouteStore
  let recompute: AppLibraryStateRecomputeCoordinator
  private let hydrator: AppStateHydrator
  private let snapshots: ObserveAppCatalogSnapshotsUseCase

  public init(
    navigationController: AppNavigationController, activeRouteStore: any AppActiveRouteStore,
    appStateHydrator: AppStateHydrator, catalogSnapshotsUseCase: ObserveAppCatalogSnapshotsUseCase,
    libraryStateRecomputeCoordinator: AppLibraryStateRecomputeCoordinator
  ) {
    navigation = navigationController
    route = activeRouteStore
    hydrator = appStateHydrator
    snapshots = catalogSnapshotsUseCase
    recompute = libraryStateRecomputeCoordinator
  }

  public func create() throws -> AppUiState {
    let nav = navigation.initialState()
    let saved = route.restore()
    let snapshot = try snapshots.initialSnapshot()
    let scopes = RemoteItemScopeIds.of(snapshot.items)
    let known = snapshot.remoteItemLocalStateKnownSourceLibraryScopeIds
    let covered = scopes.sourceLibraryScopeIds.allSatisfy(known.contains)
    let base = AppUiState(
      sourceOrder: nav.sourceOrder, lastConnectedSources: nav.lastConnectedSources,
      selectedSource: nav.startupSource, libraries: snapshot.libraries, items: snapshot.items,
      progressByItemId: snapshot.progressByItemId,
      downloadedRemoteItemIds: snapshot.downloadedRemoteItemIds,
      locallyAvailableRemoteItemIds: snapshot.locallyAvailableRemoteItemIds,
      remoteItemLocalStateItemIds: scopes.itemIds,
      remoteItemLocalAvailabilityScopeIds: scopes.availabilityScopeIds,
      remoteItemLocalStateKnownSourceLibraryScopeIds: known,
      isRemoteItemLocalStateKnown: covered, isRemoteItemLocalStateRefreshing: !covered,
      hydratedSources: snapshot.hydratedSources, themeMode: snapshot.themeMode)
    return try recompute.initialize(baseState: saved.map(base.withActiveRouteSnapshot) ?? base)
  }

  public func hydrateAfterInitialState() async throws { try await hydrator.hydrate() }
}
