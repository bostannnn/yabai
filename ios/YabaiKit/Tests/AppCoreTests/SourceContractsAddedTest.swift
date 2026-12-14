import AppCore
import CoreModel
import DataRepository
import FeatureSettings
import Foundation
import Testing

struct SourceContractsAddedTest {
  @Test func addedRemovedSourceSyncTimeIsHiddenAndKept() throws {
    try withFreshSuite { suite, defaults in
      defaults.set(Int64(200), forKey: "STUMP")
      let store = SourceSyncTimeStore(suiteName: suite)
      #expect(store.syncTimes.value.isEmpty)
      store.markSynced(.KAVITA, atEpochMillis: 100)
      #expect(store.syncTimes.value == [.KAVITA: 100])
      #expect((defaults.object(forKey: "STUMP") as? NSNumber)?.int64Value == 200)
    }
  }

  @Test func addedSyncTimeNeverSyncedIsNil() throws {
    try withFreshSuite { suite, _ in
      let store = SourceSyncTimeStore(suiteName: suite)
      #expect(store.lastSyncedAt(.KAVITA) == nil)
      #expect(store.syncTimes.value.isEmpty)
    }
  }

  @Test func addedSyncTimeMarkedThenRead() throws {
    try withFreshSuite { suite, defaults in
      let store = SourceSyncTimeStore(suiteName: suite)
      let time: Int64 = 1_798_000_123_456
      store.markSynced(.KAVITA, atEpochMillis: time)
      #expect(store.lastSyncedAt(.KAVITA) == time)
      #expect((defaults.object(forKey: "KAVITA") as? NSNumber)?.int64Value == time)
    }
  }

  @Test func addedSyncTimeStoredZeroIsNil() throws {
    try withFreshSuite { suite, defaults in
      defaults.set(Int64(0), forKey: "KAVITA")
      let store = SourceSyncTimeStore(suiteName: suite)
      #expect(store.lastSyncedAt(.KAVITA) == nil)
      #expect(store.syncTimes.value.isEmpty)
    }
  }

  @Test func addedSyncTimeNilSuiteKeepsNothing() {
    let store = SourceSyncTimeStore(suiteName: nil)
    store.markSynced(.KAVITA, atEpochMillis: 100)
    #expect(store.lastSyncedAt(.KAVITA) == nil)
    #expect(store.syncTimes.value.isEmpty)
  }

  @Test func addedSyncTimesUpdateInSourceTypeOrder() throws {
    try withFreshSuite { suite, _ in
      let store = SourceSyncTimeStore(suiteName: suite)
      for (index, source) in SourceType.allCases.reversed().enumerated() {
        store.markSynced(source, atEpochMillis: Int64(index + 1))
        #expect(store.syncTimes.value[source] == Int64(index + 1))
      }
      #expect(store.syncTimes.value.keys == SourceType.allCases)
      store.markSynced(.KAVITA, atEpochMillis: 0)
      #expect(store.syncTimes.value[.KAVITA] == nil)
      #expect(store.syncTimes.value.keys == SourceType.allCases.filter { $0 != .KAVITA })
    }
  }

  @Test func addedSecondSyncTimeStoreReadsFirstWrite() throws {
    try withFreshSuite { suite, _ in
      let first = SourceSyncTimeStore(suiteName: suite)
      first.markSynced(.GRIMMORY, atEpochMillis: 200)
      first.markSynced(.KAVITA, atEpochMillis: 100)
      let second = SourceSyncTimeStore(suiteName: suite)
      #expect(second.lastSyncedAt(.KAVITA) == 100)
      #expect(second.lastSyncedAt(.GRIMMORY) == 200)
      #expect(second.syncTimes.value == first.syncTimes.value)
      #expect(
        second.syncTimes.value.keys == SourceType.allCases.filter { $0 == .KAVITA || $0 == .GRIMMORY })
    }
  }

  @Test func addedSyncTimeDefaultUsesEpochMillisecondsAndRejectsNegative() throws {
    try withFreshSuite { suite, _ in
      let store = SourceSyncTimeStore(suiteName: suite)
      let before = currentEpochMillis()
      store.markSynced(.KAVITA)
      let after = currentEpochMillis()
      let value = try #require(store.lastSyncedAt(.KAVITA))
      #expect(value >= before && value <= after)
      store.markSynced(.KAVITA, atEpochMillis: -1)
      #expect(store.lastSyncedAt(.KAVITA) == nil)
      #expect(store.syncTimes.value.isEmpty)
    }
  }

  @Test func addedUserFacingLocalizedErrorMessage() {
    #expect(MessageError(errorDescription: "  offline  ").userFacingMessage() == "  offline  ")
  }

  @Test func addedUserFacingBlankMessageFallsBackToTypeName() {
    #expect(MessageError(errorDescription: " \t\n").userFacingMessage() == "MessageError")
    #expect(MessageError(errorDescription: nil).userFacingMessage() == "MessageError")
  }

  @Test func addedUserFacingNSErrorDescription() {
    let error = NSError(
      domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "No network"])
    #expect(error.userFacingMessage() == "No network")
  }

  @Test func addedProgressPushWarningWithoutFailuresIsNil() {
    #expect(progressPushWarningMessage(sourceLabel: "Server", failures: []) == nil)
  }

  @Test func addedProgressPushWarningUsesFirstFailureExactSentence() {
    #expect(
      progressPushWarningMessage(
        sourceLabel: "Server",
        failures: [
          MessageError(errorDescription: "offline"), MessageError(errorDescription: "later"),
        ]
      ) == "Some changes didn't upload to Server and will go with the next sync (offline).")
  }

  @Test func addedWithStoredSessionNilResetsOnlySpecifiedFields() {
    let original = busyConnection()
    var expected = original
    expected.availableLibraries = []
    expected.hasStoredSession = false
    expected.isSessionKnown = true
    expected.activeAction = nil
    expected.syncProgressFraction = nil
    expected.syncProgressLabel = nil
    #expect(original.withStoredSession(session: nil) == expected)
  }

  @Test func addedWithStoredSessionNilBackupSetsEverySpecifiedField() {
    var original = busyConnection()
    original.hasStoredSession = false
    let session = AddedStoredSession()
    var expected = original
    expected.displayName = session.displayName
    expected.baseUrl = session.baseUrl
    expected.backupBaseUrl = ""
    expected.username = session.username
    expected.password = ""
    expected.availableLibraries = []
    expected.hasStoredSession = true
    expected.isSessionKnown = true
    expected.activeAction = nil
    expected.syncProgressFraction = nil
    expected.syncProgressLabel = nil
    #expect(original.withStoredSession(session: session) == expected)
  }

  @Test func addedAssociateNotNullSkipsNilKeepsOrderAndLastValue() {
    let pairs: [(String, Int)?] = [("b", 1), nil, ("a", 2), ("b", 3)]
    let result = pairs.associateNotNull { $0 }
    #expect(result.keys == ["b", "a"])
    #expect(result.values == [3, 2])
  }

  @Test func addedAssociateNotNullKeepsUTF16DistinctKeys() {
    let result = ["é", "e\u{301}"].enumerated().associateNotNull { ($0.element, $0.offset) }
    #expect(result.count == 2)
    #expect(result.values == [0, 1])
  }

  @Test func addedConnectionSuccessMessageWithoutWarning() {
    #expect(
      connectionSuccessMessage(message: "Connected.", cleartextWarningMessage: nil) == "Connected.")
    #expect(
      connectionSuccessMessage(message: "Connected.", cleartextWarningMessage: "") == "Connected. ")
  }

  @Test func addedSourceSyncExecutionResultDefaults() {
    let connection = busyConnection()
    let result = SourceSyncExecutionResult.success(
      libraryCount: 2, itemCount: 3, supportedFormatCounts: [:], connection: connection)
    #expect(
      result
        == .success(
          libraryCount: 2, itemCount: 3, supportedFormatCounts: [:],
          availableLibraries: [], hasCatalogChanges: true, connection: connection))
    #expect(
      SourceConnectExecutionResult.success(libraryCount: 2, connection: connection)
        == .success(libraryCount: 2, availableLibraries: [], connection: connection))
  }

  @Test func addedProgressUsesKotlinFloatAndStringEquality() {
    #expect(
      SourceSyncProgress(message: "step", fraction: .nan)
        == SourceSyncProgress(message: "step", fraction: .nan))
    #expect(
      SourceSyncProgress(message: "step", fraction: 0.0)
        != SourceSyncProgress(message: "step", fraction: -0.0))
    #expect(
      SourceSyncProgress(message: "é", fraction: nil)
        != SourceSyncProgress(message: "e\u{301}", fraction: nil))
  }
}

private func withFreshSuite(_ body: (String, UserDefaults) throws -> Void) throws {
  let suite = "AppCoreTests.\(UUID().uuidString)"
  let defaults = try #require(UserDefaults(suiteName: suite))
  defer { defaults.removePersistentDomain(forName: suite) }
  try body(suite, defaults)
}

private struct MessageError: LocalizedError {
  let errorDescription: String?
}

private struct AddedStoredSession: StoredSourceSession {
  let sourceType: SourceType = .KAVITA
  let displayName = "Saved"
  let baseUrl = "https://saved.example.com"
  let backupBaseUrl: String? = nil
  let activeBaseUrl: String? = nil
  let username = "saved-user"
}

private func busyConnection() -> RemoteSourceConnectionUiState {
  RemoteSourceConnectionUiState(
    source: .KAVITA, displayName: "Before", baseUrl: "https://before.example.com",
    backupBaseUrl: "https://backup.example.com", username: "before-user", password: "secret",
    availableLibraries: [Library(id: "1", sourceType: .KAVITA, title: "Books")],
    hasStoredSession: true, isSessionKnown: false, isConnecting: true, activeAction: .sync,
    syncProgressFraction: 0.5, syncProgressLabel: "Working",
    coverPreload: CoverPreloadUiState(isRunning: true, message: "Covers"),
    message: "Earlier failure", isError: true)
}
