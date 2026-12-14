import Testing

@testable import FeatureReaderCore

@MainActor struct ReaderSessionLifecycleTest {
  @Test("Added: Back gives Close then onBack and disposal does not close again") func back() {
    var events: [String] = []
    let lifecycle = ReaderSessionLifecycle(
      onStart: { events.append("Start") }, onLeave: { events.append($0.rawValue) },
      onBack: { events.append("Back") })
    lifecycle.appear()
    lifecycle.close()
    lifecycle.disappear()
    #expect(events == ["Start", "Close", "Back", "Dispose"])
  }
  @Test("Added: system pop closes before disposal without onBack") func pop() {
    var events: [String] = []
    let lifecycle = ReaderSessionLifecycle(
      onStart: { events.append("Start") }, onLeave: { events.append($0.rawValue) },
      onBack: { events.append("Back") })
    lifecycle.appear()
    lifecycle.disappear()
    lifecycle.disappear()
    #expect(events == ["Start", "Close", "Dispose"])
  }
  @Test("Added: background then foreground gives Stop then Start") func foreground() {
    var events: [String] = []
    let lifecycle = ReaderSessionLifecycle(
      onStart: { events.append("Start") }, onLeave: { events.append($0.rawValue) }, onBack: {})
    lifecycle.appear()
    lifecycle.foreground()
    lifecycle.background()
    lifecycle.background()
    lifecycle.foreground()
    #expect(events == ["Start", "Stop", "Start"])
  }
}
