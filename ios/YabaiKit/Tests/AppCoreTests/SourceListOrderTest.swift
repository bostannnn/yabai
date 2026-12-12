import AppCore
import CoreModel
import FeatureLists
import FeatureSettings
import Testing

struct SourceListOrderTest {
  private let order: [SourceType] = [.LOCAL, .GRIMMORY, .KAVITA]
  private var state: AppUiState {
    AppUiState(sourceOrder: order, connections: ModelOrderedMap(
      SourceType.allCases.filter { $0 != .LOCAL }.map { ($0, RemoteSourceConnectionUiState(source: $0, hasStoredSession: true)) }))
  }

  @Test("smart list picker follows the rail with Local last and preserves connected filtering")
  func smartListPickerFollowsTheRailWithLocalLastAndPreservesConnectedFiltering() {
    #expect(smartListSources(state) == [.GRIMMORY, .KAVITA, .LOCAL])
    let disconnected = state.withConnection(.GRIMMORY, RemoteSourceConnectionUiState(source: .GRIMMORY))
    #expect(smartListSources(disconnected) == [.KAVITA, .LOCAL])
    var standard = state
    standard.sourceOrder = SourceType.allCases
    #expect(smartListSources(standard) == [.KAVITA, .GRIMMORY, .LOCAL])
  }

  @Test("list destinations follow the rail while preserving supported destinations and wording")
  func listDestinationsFollowTheRailWhilePreservingSupportedDestinationsAndWording() {
    let connected = connectedListServers(state)
    #expect(Array(connected) == [.GRIMMORY, .KAVITA])
    #expect(Array(newListServers(connected).reversed()) == newListServers(connected, order))
    var standard = state
    standard.sourceOrder = SourceType.allCases
    #expect(Array(connectedListServers(standard)) == [.KAVITA, .GRIMMORY])
  }
}
