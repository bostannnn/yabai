import AppCore
import CoreModel
import FeatureSettings
import Testing

@MainActor struct RemoteSourceConnectionFormTest {
  @Test("keyed display name edits change only the requested source")
  func keyedDisplayNameEditsChangeOnlyTheRequestedSource() throws {
    try assertIsolatedEdit("Home server", \.displayName) {
      try $0.onServerDisplayNameChanged(source: $1, displayName: "Home server", updateState: $2)
    }
  }

  @Test("keyed base URL edits change only the requested source")
  func keyedBaseUrlEditsChangeOnlyTheRequestedSource() throws {
    try assertIsolatedEdit("https://new.example", \.baseUrl) {
      try $0.onServerBaseUrlChanged(source: $1, baseUrl: "https://new.example", updateState: $2)
    }
  }

  @Test("keyed backup URL edits change only the requested source")
  func keyedBackupUrlEditsChangeOnlyTheRequestedSource() throws {
    try assertIsolatedEdit("https://backup.example", \.backupBaseUrl) {
      try $0.onServerBackupBaseUrlChanged(source: $1, backupBaseUrl: "https://backup.example", updateState: $2)
    }
  }

  @Test("keyed username edits change only the requested source")
  func keyedUsernameEditsChangeOnlyTheRequestedSource() throws {
    try assertIsolatedEdit("another-reader", \.username) {
      try $0.onServerUsernameChanged(source: $1, username: "another-reader", updateState: $2)
    }
  }

  @Test("keyed password edits change only the requested source")
  func keyedPasswordEditsChangeOnlyTheRequestedSource() throws {
    try assertIsolatedEdit("new-password", \.password) {
      try $0.onServerPasswordChanged(source: $1, password: "new-password", updateState: $2)
    }
  }

  private func assertIsolatedEdit(
    _ expected: String, _ key: KeyPath<RemoteSourceConnectionUiState, String>,
    edit: (AppRemoteSourcesCoordinator, SourceType, AppUiStateUpdater) throws -> Void
  ) throws {
    let f = RemoteSourceTestFixture()
    for source in [SourceType.KAVITA, .GRIMMORY] {
      let before = f.state
      try edit(f.coordinator, source, f.updateState)
      let changed = f.state.connection(source)
      #expect(before.connection(source) != changed)
      #expect(changed[keyPath: key] == expected)
      var after = before
      after.connections[source] = changed
      #expect(after == f.state)
      for (other, connection) in before.connections where other != source {
        // Connection state is a value type, so compare every field in place of assertSame.
        #expect(connection == f.state.connection(other))
      }
    }
  }
}
