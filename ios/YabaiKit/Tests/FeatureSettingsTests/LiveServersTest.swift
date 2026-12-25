import Observation
import Synchronization
import Testing
@testable import FeatureSettings

@Suite @MainActor struct LiveServersTest {
  private final class Flag: Sendable {
    let raised = Mutex(false)
  }

  @Test func aPageHearsOfARestoredServerByItself() {
    let live = LiveServers()
    let typed = screenServer(stored: false)
    #expect(live.entry(.KAVITA, handed: [typed])?.connection.hasStoredSession == false)
    live.follow([typed])
    let refreshed = Flag()
    withObservationTracking {
      _ = live.entry(.KAVITA, handed: [typed])
    } onChange: {
      refreshed.raised.withLock { $0 = true }
    }
    live.follow([screenServer(stored: true)])
    #expect(refreshed.raised.withLock { $0 })
    // The entry the closure was made with is the old one and no longer counts.
    #expect(live.entry(.KAVITA, handed: [typed])?.connection.hasStoredSession == true)
    #expect(live.entry(.GRIMMORY, handed: [typed]) == nil)
    #expect(live.entry(nil, handed: [typed]) == nil)
  }

  @Test func onlyWhatAPageShowsCounts() {
    #expect(screenServer(stored: true).shown == screenServer(stored: true).shown)
    #expect(screenServer(stored: true).shown != screenServer(stored: false).shown)
  }
}
