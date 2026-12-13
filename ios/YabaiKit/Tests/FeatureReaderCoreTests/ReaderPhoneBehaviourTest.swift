import Testing
@testable import FeatureReaderCore

@MainActor struct ReaderPhoneBehaviourTest {
  @Test(arguments: [false, true], [false, true])
  func statusBarAndHomeIndicatorFollowReaderBars(immersive: Bool, visible: Bool) {
    let effect = ReaderWindowEffect(isImmersive: immersive, barsVisible: visible)
    #expect(effect.systemBarsHidden == !visible)
  }

  @Test func defaultSiblingCannotOverrideHiddenChrome() {
    var visible = ReaderBarsVisiblePreference.defaultValue
    ReaderBarsVisiblePreference.reduce(value: &visible) { false }
    ReaderBarsVisiblePreference.reduce(value: &visible) { ReaderBarsVisiblePreference.defaultValue }
    #expect(!visible)
  }

  @Test func edgeReleaseAndBackUseTheSameDistanceThreshold() throws {
    let start = ReaderOffset(x: 12, y: 340)
    let edge = try #require(ReaderLeftEdge(start: start))
    for (delta, leaves) in [(ReaderOffset(x: 6, y: 4), false), (.init(x: 8, y: 0), false),
                            (.init(x: 7, y: 4), true), (.init(x: 8, y: 6), true)] {
      var cancelled = false
      var receivedRelease = false
      let input = ReaderTouchSource(onSamples: { samples in
        receivedRelease = samples.first?.pressed == false
        return false
      }, onCancel: { cancelled = true })
      _ = input.route([.init(id: 1, position: start, pressed: true, timeMillis: 0)],
        edge: edge, windowPoint: start)
      let end = start + delta
      let result = input.route([.init(id: 1, position: end, pressed: false, timeMillis: 50)],
        edge: edge, windowPoint: end)
      #expect(edge.leavesBook(translation: delta) == leaves)
      #expect(result == (leaves ? .yieldToBack : .observe))
      #expect(cancelled == leaves)
      #expect(receivedRelease == !leaves)
    }
    #expect(!edge.leavesBook(translation: .init(x: 6, y: 8)))
    #expect(!edge.leavesBook(translation: .init(x: 6, y: 6)))
  }

  @Test func edgeUsesWindowStartAndReservesDragsOnly() throws {
    for x: Float in [0, 10, 20] {
      let start = ReaderOffset(x: x, y: 400)
      let edge = try #require(ReaderLeftEdge(start: start))
      let jitter = ReaderOffset(x: 4, y: 3)
      #expect(!edge.yieldsPageGesture(at: start + jitter))
      #expect(!edge.leavesBook(translation: jitter))
      let swipe = ReaderOffset(x: 180, y: 12)
      #expect(edge.yieldsPageGesture(at: start + swipe))
      #expect(edge.leavesBook(translation: swipe))
      #expect(!edge.leavesBook(translation: .init(x: 10, y: 180)))
      #expect(!edge.leavesBook(translation: .init(x: -12, y: 0)))
    }
    #expect(ReaderLeftEdge(start: .init(x: 21, y: 400)) == nil)
    #expect(ReaderLeftEdge(start: .init(x: 401, y: 400)) == nil)
  }
}
