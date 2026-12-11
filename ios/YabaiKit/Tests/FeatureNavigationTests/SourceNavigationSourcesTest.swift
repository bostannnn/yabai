import CoreCommon
import CoreModel
import Testing

@testable import FeatureNavigation

struct SourceNavigationSourcesTest {
  private let order: [SourceType] = [.GRIMMORY, .KAVITA, .LOCAL]
  @Test("the rail lists connected servers and Local, in the source order")
  func visibleSources() {
    #expect(
      navigationSources(sourceOrder: order, connectedServers: [.KAVITA, .GRIMMORY]) == [
        .GRIMMORY, .KAVITA, .LOCAL,
      ])
    #expect(navigationSources(sourceOrder: order, connectedServers: []) == [.LOCAL])
  }
  @Test("add a server shows until both are connected")
  func addServer() {
    #expect(canAddNavigationSource(connectedServers: [.KAVITA]))
    #expect(!canAddNavigationSource(connectedServers: [.KAVITA, .GRIMMORY]))
  }
  @Test("a loaded session decides, an unknown one falls back to the recorded set")
  func loadedSession() {
    let sessions: ModelOrderedMap<SourceType, Bool?> = [
      .KAVITA: true, .GRIMMORY: nil,
    ]
    #expect(
      navigationConnectedServers(sessions: [.KAVITA: true, .GRIMMORY: false], lastConnectedSources: [.GRIMMORY]) == [.KAVITA]
    )
    #expect(
      navigationConnectedServers(sessions: sessions, lastConnectedSources: [.GRIMMORY]) == [
        .KAVITA, .GRIMMORY,
      ])
  }
  @Test("with nothing recorded, a server still loading counts as connected")
  func unknownSession() {
    let sessions: ModelOrderedMap<SourceType, Bool?> = [
      .KAVITA: nil, .GRIMMORY: false,
    ]
    #expect(
      navigationConnectedServers(sessions: sessions, lastConnectedSources: nil) == [
        .KAVITA,
      ])
  }
  @Test("the set to record waits for every session")
  func recordAfterLoading() {
    #expect(knownConnectedServers(sessions: [.KAVITA: true, .GRIMMORY: nil]) == nil)
    #expect(
      knownConnectedServers(sessions: [.KAVITA: true, .GRIMMORY: false]) == [.KAVITA]
    )
  }
}
