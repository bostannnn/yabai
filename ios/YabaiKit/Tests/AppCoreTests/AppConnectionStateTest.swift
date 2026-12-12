import AppCore
import CoreModel
import FeatureSettings
import Testing

struct AppConnectionStateTest {
  @Test func defaultConnectionsContainExactlyTheTwoRemoteSourcesWithTheirOriginalDefaults() {
    let state = AppUiState()
    #expect(state.connections.keys == [.KAVITA, .GRIMMORY])
    for (source, connection) in state.connections {
      #expect(connection == RemoteSourceConnectionUiState(source: source))
      #expect(state.connection(source) == connection)
    }
  }

  @Test func lookupSuppliesDefaultsForMissingEntriesWithoutChangingTheMap() {
    let state = AppUiState(connections: [:])
    for source in SourceType.allCases {
      #expect(state.connection(source) == RemoteSourceConnectionUiState(source: source))
    }
    #expect(state.connections.isEmpty)
  }

  @Test func replacingAConnectionPreservesEveryOtherEntryAndAppField() {
    let state = AppUiState(topLevel: .Settings, selectedItemId: "open-item")
    var replacement = state.connection(.GRIMMORY)
    replacement.displayName = "Home Grimmory"
    let changed = state.withConnection(.GRIMMORY, replacement)
    #expect(changed.connection(.GRIMMORY) == replacement)
    #expect(changed.connection(.KAVITA) == state.connection(.KAVITA))
    var expected = state
    expected.connections[.GRIMMORY] = replacement
    #expect(changed == expected)
    #expect(state.withConnection(.LOCAL, RemoteSourceConnectionUiState(source: .LOCAL)) == state)
  }

  @Test func orderedConnectionsAndVisibleSourceListsIgnoreMapInsertionOrder() {
    let expected: [SourceType] = [.KAVITA, .GRIMMORY]
    let state = AppUiState(
      connections: ModelOrderedMap(expected.reversed().map { source in
        (source, RemoteSourceConnectionUiState(source: source, hasStoredSession: true, isSessionKnown: true))
      }))
    #expect(state.orderedRemoteConnections().map(\.source) == expected)
    #expect(state.serverSessions.keys == expected)
    #expect(Array(state.navigationConnectedServers) == expected)
  }

  @Test func orderedLookupKeepsAbsentSourcesInPlaceAndIgnoresLocalEntries() {
    let state = AppUiState(connections: [.LOCAL: RemoteSourceConnectionUiState(source: .LOCAL)])
    let expected: [SourceType] = [.KAVITA, .GRIMMORY]
    #expect(state.orderedRemoteConnections() == expected.map { RemoteSourceConnectionUiState(source: $0) })
    // Added for the missing connections case. Unknown sessions still occupy their positions.
    #expect(state.serverSessions.keys == expected)
    #expect(state.serverSessions.values == [nil, nil])
    #expect(Array(state.navigationConnectedServers) == expected)
  }
}
