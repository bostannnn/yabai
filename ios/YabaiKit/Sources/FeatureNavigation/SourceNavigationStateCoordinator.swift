import CoreModel

public struct SourceNavigationState: Hashable, Sendable {
  public var sourceOrder: [SourceType]
  public var lastConnectedSources: ModelOrderedSet<SourceType>?
  public init(
    sourceOrder: [SourceType] = SourceType.allCases,
    lastConnectedSources: ModelOrderedSet<SourceType>? = nil
  ) {
    self.sourceOrder = sourceOrder
    self.lastConnectedSources = lastConnectedSources
  }
  public var startupSource: SourceType {
    navigationSources(
      sourceOrder: sourceOrder,
      connectedServers: lastConnectedSources ?? ModelOrderedSet(NavigationServerSources)
    ).first ?? .LOCAL
  }
}

public enum SourceOrderMoveDirection: Hashable, Sendable {
  case up, down
  internal var step: Int { self == .up ? -1 : 1 }
}

public struct SourceOrderSelection: Hashable, Sendable {
  public var state: SourceNavigationState
  public var sourceOrder: [SourceType]
  public init(state: SourceNavigationState, sourceOrder: [SourceType]) {
    self.state = state
    self.sourceOrder = sourceOrder
  }
}

public final class SourceNavigationStateCoordinator: Sendable {
  private let preferencesStore: any SourceNavigationPreferencesStore
  public init(preferencesStore: any SourceNavigationPreferencesStore) {
    self.preferencesStore = preferencesStore
  }
  public func restoreState() -> SourceNavigationState {
    SourceNavigationState(
      sourceOrder: preferencesStore.preferencesFlow.value.sourceOrder,
      lastConnectedSources: preferencesStore.lastConnectedSources())
  }
  public func persistConnectedSources(sources: ModelOrderedSet<SourceType>) {
    preferencesStore.setLastConnectedSources(sources: sources)
  }
  public func moveSource(
    currentState: SourceNavigationState, sourceType: SourceType, direction: SourceOrderMoveDirection
  ) -> SourceOrderSelection? {
    guard
      let order = currentState.sourceOrder.moveSource(sourceType: sourceType, direction: direction)
    else { return nil }
    var state = currentState
    state.sourceOrder = order
    return SourceOrderSelection(state: state, sourceOrder: order)
  }
  public func reorderSources(currentState: SourceNavigationState, sourceOrder: [SourceType])
    -> SourceOrderSelection?
  {
    let order = normalizeSourceOrder(sourceOrder)
    guard order != currentState.sourceOrder else { return nil }
    var state = currentState
    state.sourceOrder = order
    return SourceOrderSelection(state: state, sourceOrder: order)
  }
  public func persistSourceOrder(sourceOrder: [SourceType]) async throws {
    try await preferencesStore.setSourceOrder(sourceOrder: sourceOrder)
  }
}

extension Array where Element == SourceType {
  internal func moveSource(sourceType: SourceType, direction: SourceOrderMoveDirection)
    -> [SourceType]?
  {
    var order = normalizeSourceOrder(self)
    guard let current = order.firstIndex(of: sourceType) else { return nil }
    let target = current + direction.step
    guard order.indices.contains(target) else { return nil }
    let item = order.remove(at: current)
    order.insert(item, at: target)
    return order
  }
}
