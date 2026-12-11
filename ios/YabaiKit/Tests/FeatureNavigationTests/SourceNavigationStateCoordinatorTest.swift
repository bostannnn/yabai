import CoreCommon
import CoreModel
import Testing

@testable import FeatureNavigation

struct SourceNavigationStateCoordinatorTest {
  @Test("restore state uses current preferences")
  func restore() {
    let coordinator = SourceNavigationStateCoordinator(
      preferencesStore: FakeSourceNavigationPreferencesStore(
        initialPreferences: SourceNavigationPreferences(sourceOrder: [
          .LOCAL, .KAVITA, .GRIMMORY,
        ])))
    #expect(
      coordinator.restoreState()
        == SourceNavigationState(sourceOrder: [.LOCAL, .KAVITA, .GRIMMORY]))
  }
  @Test("move source returns null when source is already first")
  func firstSource() {
    let coordinator = SourceNavigationStateCoordinator(
      preferencesStore: FakeSourceNavigationPreferencesStore())
    #expect(
      coordinator.moveSource(
        currentState: SourceNavigationState(), sourceType: .KAVITA, direction: .up) == nil)
  }
  @Test("move source swaps positions when movement is valid")
  func move() {
    let coordinator = SourceNavigationStateCoordinator(
      preferencesStore: FakeSourceNavigationPreferencesStore())
    let selection = coordinator.moveSource(
      currentState: SourceNavigationState(), sourceType: .GRIMMORY, direction: .up)
    #expect(selection?.sourceOrder == [.GRIMMORY, .KAVITA, .LOCAL])
    #expect(selection?.state.startupSource == .GRIMMORY)
  }
  @Test("persist source order delegates to preferences store")
  func persist() async throws {
    let store = FakeSourceNavigationPreferencesStore()
    let coordinator = SourceNavigationStateCoordinator(preferencesStore: store)
    try await coordinator.persistSourceOrder(sourceOrder: [.LOCAL, .KAVITA, .GRIMMORY])
    #expect(store.preferencesFlow.value.sourceOrder == [.LOCAL, .KAVITA, .GRIMMORY])
  }
  @Test("reordering normalizes sources, preserves connection state, and ignores unchanged order")
  func reorder() throws {
    let coordinator = SourceNavigationStateCoordinator(
      preferencesStore: FakeSourceNavigationPreferencesStore())
    // Only Kavita is connected, so startup skips Grimmory although it is moved first.
    let state = SourceNavigationState(lastConnectedSources: [.KAVITA])
    #expect(coordinator.reorderSources(currentState: state, sourceOrder: state.sourceOrder) == nil)
    let selection = try #require(
      coordinator.reorderSources(currentState: state, sourceOrder: [.GRIMMORY, .GRIMMORY]))
    #expect(selection.sourceOrder == [.GRIMMORY, .KAVITA, .LOCAL])
    #expect(selection.state.lastConnectedSources == [.KAVITA])
    #expect(selection.state.startupSource == .KAVITA)
    #expect(SourceNavigationState(lastConnectedSources: []).startupSource == .LOCAL)
  }
}

private final class FakeSourceNavigationPreferencesStore: SourceNavigationPreferencesStore {
  let preferencesFlow: CurrentValueFlow<SourceNavigationPreferences>
  init(initialPreferences: SourceNavigationPreferences = SourceNavigationPreferences()) {
    preferencesFlow = CurrentValueFlow(initialPreferences)
  }
  func setSourceOrder(sourceOrder: [SourceType]) async throws {
    preferencesFlow.set(SourceNavigationPreferences(sourceOrder: normalizeSourceOrder(sourceOrder)))
  }
}
