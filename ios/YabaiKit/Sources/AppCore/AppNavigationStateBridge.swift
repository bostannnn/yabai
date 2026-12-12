import CoreModel
import FeatureNavigation

extension AppUiState {
  func toSourceNavigationState() -> SourceNavigationState {
    SourceNavigationState(sourceOrder: sourceOrder, lastConnectedSources: lastConnectedSources)
  }

  func withSourceNavigationState(_ navigationState: SourceNavigationState) -> AppUiState {
    var state = self
    state.sourceOrder = navigationState.sourceOrder
    state.lastConnectedSources = navigationState.lastConnectedSources
    if !navigationState.sourceOrder.contains(selectedSource) {
      state.selectedSource = navigationState.startupSource
    }
    return state
  }

  public var serverSessions: ModelOrderedMap<SourceType, Bool?> {
    ModelOrderedMap(orderedRemoteConnections().map {
      ($0.source, $0.isSessionKnown ? $0.hasStoredSession : nil)
    })
  }

  public var navigationConnectedServers: ModelOrderedSet<SourceType> {
    FeatureNavigation.navigationConnectedServers(
      sessions: serverSessions, lastConnectedSources: lastConnectedSources)
  }
}
