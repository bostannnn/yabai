import CoreCommon
import CoreModel
import Testing

@testable import FeatureNavigation

struct SourceNavigationSourcesTest {
  private let order: [SourceType] = [.GRIMMORY, .KAVITA, .STUMP, .LOCAL]
  @Test("the rail lists connected servers and Local, in the source order")
  func visibleSources() {
    #expect(
      navigationSources(sourceOrder: order, connectedServers: [.KAVITA, .GRIMMORY]) == [
        .GRIMMORY, .KAVITA, .LOCAL,
      ])
    #expect(navigationSources(sourceOrder: order, connectedServers: []) == [.LOCAL])
  }
  @Test("add a server shows until all three are connected")
  func addServer() {
    #expect(canAddNavigationSource(connectedServers: [.KAVITA, .GRIMMORY]))
    #expect(!canAddNavigationSource(connectedServers: [.KAVITA, .GRIMMORY, .STUMP]))
  }
  @Test("a loaded session decides, an unknown one falls back to the recorded set")
  func loadedSession() {
    let sessions: ModelOrderedMap<SourceType, Bool?> = [
      .KAVITA: true, .STUMP: nil, .GRIMMORY: false,
    ]
    #expect(
      navigationConnectedServers(sessions: sessions, lastConnectedSources: [.GRIMMORY]) == [.KAVITA]
    )
    #expect(
      navigationConnectedServers(sessions: sessions, lastConnectedSources: [.STUMP]) == [
        .KAVITA, .STUMP,
      ])
  }
  @Test("with nothing recorded, a server still loading counts as connected")
  func unknownSession() {
    let sessions: ModelOrderedMap<SourceType, Bool?> = [
      .KAVITA: nil, .STUMP: nil, .GRIMMORY: false,
    ]
    #expect(
      navigationConnectedServers(sessions: sessions, lastConnectedSources: nil) == [
        .KAVITA, .STUMP,
      ])
  }
  @Test("the set to record waits for every session")
  func recordAfterLoading() {
    #expect(knownConnectedServers(sessions: [.KAVITA: true, .STUMP: nil, .GRIMMORY: false]) == nil)
    #expect(
      knownConnectedServers(sessions: [.KAVITA: true, .STUMP: false, .GRIMMORY: false]) == [.KAVITA]
    )
  }
}
