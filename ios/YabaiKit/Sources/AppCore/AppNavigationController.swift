import CoreCommon
import CoreModel
import FeatureNavigation

@MainActor
public final class AppNavigationController {
  private let coordinator: SourceNavigationStateCoordinator
  private let writer = SerialWriter()

  public init(sourceNavigationStateCoordinator: SourceNavigationStateCoordinator) {
    coordinator = sourceNavigationStateCoordinator
  }

  public func initialState() -> SourceNavigationState { coordinator.restoreState() }

  public func moveSource(
    currentState: AppUiState, updateState: AppUiStateUpdater, scope: TaskScope,
    sourceType: SourceType, direction: SourceOrderMoveDirection
  ) {
    let selection = coordinator.moveSource(
      currentState: currentState.toSourceNavigationState(), sourceType: sourceType, direction: direction)
    apply(selection, updateState: updateState, scope: scope)
  }

  public func reorderSources(
    currentState: AppUiState, updateState: AppUiStateUpdater, scope: TaskScope, sourceOrder: [SourceType]
  ) {
    let selection = coordinator.reorderSources(
      currentState: currentState.toSourceNavigationState(), sourceOrder: sourceOrder)
    apply(selection, updateState: updateState, scope: scope)
  }

  private func apply(_ selection: SourceOrderSelection?, updateState: AppUiStateUpdater, scope: TaskScope) {
    guard let selection else { return }
    updateState { $0.withSourceNavigationState(selection.state) }
    writer.enqueue(on: scope) { [coordinator] in
      try await coordinator.persistSourceOrder(sourceOrder: selection.sourceOrder)
    }
  }

  public func recordConnectedSources(
    currentState: AppUiState, updateState: AppUiStateUpdater, connectedSources: ModelOrderedSet<SourceType>
  ) {
    guard currentState.lastConnectedSources != connectedSources else { return }
    updateState {
      var state = $0
      state.lastConnectedSources = connectedSources
      return state
    }
    coordinator.persistConnectedSources(sources: connectedSources)
  }
}
