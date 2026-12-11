import CoreModel
import Synchronization
import Testing

@testable import FeatureSettings

struct SourceSettingsOrderTest {
  private var entries: [SourceSettingsEntry] {
    [.KAVITA, .GRIMMORY, .STUMP].map { (source: SourceType) in
      SourceSettingsEntry(
        sourceType: source, connection: RemoteSourceConnectionUiState(source: source),
        actions: actions)
    }
  }
  private var actions: RemoteSourceSettingsActions {
    RemoteSourceSettingsActions(
      onDisplayNameChanged: { _ in }, onBaseUrlChanged: { _ in },
      onBackupBaseUrlChanged: { _ in }, onUsernameChanged: { _ in }, onPasswordChanged: { _ in },
      onConnect: {}, onSync: {}, onPreloadCovers: {}, onRetryFailedCovers: {},
      onCancelCoverPreload: {}, onClearCoverCache: {})
  }
  private func recordingActions(_ source: SourceType, _ log: ActionLog)
    -> RemoteSourceSettingsActions
  {
    let tag = source.rawValue
    @Sendable func record(_ what: String) { log.entries.withLock { $0.append("\(tag):\(what)") } }
    var actions = RemoteSourceSettingsActions(
      onDisplayNameChanged: { _ in record("name") }, onBaseUrlChanged: { _ in record("url") },
      onBackupBaseUrlChanged: { _ in record("backup") }, onUsernameChanged: { _ in record("user") },
      onPasswordChanged: { _ in record("password") }, onConnect: { record("connect") },
      onSync: { record("sync") }, onPreloadCovers: { record("preload") },
      onRetryFailedCovers: { record("retry") }, onCancelCoverPreload: { record("cancel") },
      onClearCoverCache: { record("clear") })
    actions.onFastSync = { record("fast") }
    return actions
  }
  @Test("Settings entries follow a non-default rail order without replacing entry data")
  func entriesFollowOrder() throws {
    let entries = entries
    let sorted = orderedSourceSettingsEntries(
      entries, sourceOrder: [.LOCAL, .STUMP, .GRIMMORY, .KAVITA])
    #expect(sorted.map(\.sourceType) == [.STUMP, .GRIMMORY, .KAVITA])
    for entry in sorted {
      let original = try #require(entries.first { $0.sourceType == entry.sourceType })
      // Kotlin checks object identity; Swift entries are values. Check every data field.
      #expect(entry.connection == original.connection)
      #expect(entry.connectivity == original.connectivity)
      #expect(entry.readingDirectionLibraries == original.readingDirectionLibraries)
      #expect(entry.readerModeLibraries == original.readerModeLibraries)
      #expect(entry.lastSyncedAtEpochMillis == original.lastSyncedAtEpochMillis)
    }
    // Identity also covers the entry's actions: each reordered entry still calls its own source's actions.
    let log = ActionLog()
    let recorded = [SourceType.KAVITA, .GRIMMORY, .STUMP].map { (source: SourceType) in
      SourceSettingsEntry(
        sourceType: source, connection: RemoteSourceConnectionUiState(source: source),
        actions: recordingActions(source, log))
    }
    for entry in orderedSourceSettingsEntries(
      recorded, sourceOrder: [.LOCAL, .STUMP, .GRIMMORY, .KAVITA])
    {
      log.entries.withLock { $0.removeAll() }
      let a = entry.actions
      a.onDisplayNameChanged("x"); a.onBaseUrlChanged("x"); a.onBackupBaseUrlChanged("x")
      a.onUsernameChanged("x"); a.onPasswordChanged("x"); a.onConnect(); a.onSync()
      a.onFastSync?(); a.onPreloadCovers(); a.onRetryFailedCovers(); a.onCancelCoverPreload()
      a.onClearCoverCache()
      let name = entry.sourceType.rawValue
      #expect(
        log.entries.withLock { $0 } == [
          "name", "url", "backup", "user", "password", "connect", "sync", "fast", "preload",
          "retry", "cancel", "clear",
        ].map { "\(name):\($0)" })
    }
    #expect(
      orderedSourceSettingsEntries(entries, sourceOrder: SourceType.allCases).map(\.sourceType) == [
        .KAVITA, .STUMP, .GRIMMORY,
      ])
  }
  @Test("entries missing from a saved order come last in declaration order")
  func missingFromSavedOrder() {
    #expect(
      orderedSourceSettingsEntries(entries.reversed(), sourceOrder: [.GRIMMORY]).map(\.sourceType)
        == [.GRIMMORY, .KAVITA, .STUMP])
  }
  @Test("Settings summaries retain the non-default rail order")
  func summaryOrder() {
    let order: [SourceType] = [.LOCAL, .GRIMMORY, .STUMP, .KAVITA]
    #expect(drawerOrderSummary(order) == "Local, Grimmory, Stump, Kavita")
    let expected = order.map { filterChipsSummary([$0], [:]) }.joined(separator: ", ")
    #expect(filterChipsSummary(order, [:]) == expected)
  }
}

private final class ActionLog: Sendable {
  let entries = Mutex<[String]>([])
}
