import Foundation
import Testing

@testable import FeatureReaderCore

@MainActor struct ImmersiveReaderOverlayTest {
  @Test func overlaySavedFormAndTickSemantics() throws {
    let state = ReaderOverlayState(initialVisibility: false, initialInteractionTick: 10)
    state.show()
    state.show()
    #expect(state.isVisible)
    #expect(state.interactionTick == 12)
    state.hide()
    #expect(!state.isVisible)
    #expect(state.interactionTick == 12)
    state.toggle()
    #expect(state.isVisible)
    #expect(state.interactionTick == 13)
    let data = try JSONEncoder().encode(state.savedState)
    let saved = try JSONDecoder().decode(ReaderOverlaySavedState.self, from: data)
    let restored = ReaderOverlayState(restoring: saved)
    #expect(restored.savedState == state.savedState)
  }
  @Test func openingAndNavigationCallbacksUseMainActor() {
    let opening = ReaderOpeningState()
    #expect(opening.status == .Opening(.Opening))
    opening.retry = { opening.status = .Open }
    opening.retry?()
    #expect(opening.status == .Open)
    let navigation = ReaderNavigationActions(
      onRequestNextInSeries: { opening.status = .Opening(.Fetching) },
      onRequestCompletion: { opening.status = .Open })
    #expect(navigation.currentOpenMode == .Default)
    #expect(navigation.readerWorkCoordinator == nil)
    navigation.onRequestNextInSeries()
    #expect(opening.status == .Opening(.Fetching))
    navigation.onRequestCompletion()
    #expect(opening.status == .Open)
  }
}
