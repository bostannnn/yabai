import CoreModel
import Foundation
import Testing

@testable import FeatureSettings

struct SourceStartModelTest {
  @Test("a running sync shows the step it is on")
  func test1() {
    let connection = RemoteSourceConnectionUiState(
      source: .KAVITA, hasStoredSession: true, isConnecting: true, activeAction: .sync,
      syncProgressLabel: "Loading Kavita series...")
    #expect(
      firstSyncState(connection, lastSyncedAtEpochMillis: nil, nowEpochMillis: now)
        == FirstSyncState(
          title: "Getting your library", detail: "Loading Kavita series...", running: true))
  }
  @Test("signed in before the sync starts already reads as getting the library")
  func test2() {
    let connection = RemoteSourceConnectionUiState(source: .KAVITA, hasStoredSession: true)
    #expect(
      firstSyncState(
        connection, lastSyncedAtEpochMillis: nil, startingSync: true, nowEpochMillis: now)
        == FirstSyncState(title: "Getting your library", detail: nil, running: true))
  }
  @Test(
    "signed in, never synced and nothing running offers the sync instead of a bar that never fills")
  func test3() {
    let connection = RemoteSourceConnectionUiState(source: .KAVITA, hasStoredSession: true)
    #expect(
      firstSyncState(connection, lastSyncedAtEpochMillis: nil, nowEpochMillis: now)
        == FirstSyncState(
          title: "Your first sync", detail: "Sync to bring in your titles.", running: false, notStarted: true))
  }
  @Test("a failed sync shows the server's answer")
  func test4() {
    let connection = RemoteSourceConnectionUiState(
      source: .GRIMMORY, hasStoredSession: true, message: "Grimmory sync failed: timeout", isError: true)
    #expect(
      firstSyncState(connection, lastSyncedAtEpochMillis: nil, nowEpochMillis: now)
        == FirstSyncState(
          title: "The library didn't sync", detail: "Grimmory sync failed: timeout", running: false,
          failed: true))
  }
  @Test(
    "a sync that saved the library but couldn't upload everything reads as here, with the warning")
  func test5() {
    let syncedAt = settingsTestMoment(2026, 10, 23, 14, 58)
    let connection = RemoteSourceConnectionUiState(
      source: .GRIMMORY, hasStoredSession: true,
      message:
        "Grimmory library synced. Some changes didn't upload to Grimmory and will go with the next sync (timeout).",
      isError: true)
    #expect(
      firstSyncState(connection, lastSyncedAtEpochMillis: syncedAt, nowEpochMillis: now)
        == FirstSyncState(
          title: "Your library is here", detail: connection.message, running: false, warning: true))
  }
  @Test("a finished sync says when")
  func test6() {
    let syncedAt = settingsTestMoment(2026, 10, 23, 10, 42)
    let connection = RemoteSourceConnectionUiState(source: .GRIMMORY, hasStoredSession: true)
    #expect(
      firstSyncState(connection, lastSyncedAtEpochMillis: syncedAt, nowEpochMillis: now)
        == FirstSyncState(
          title: "Your library is here", detail: "Synced today at 10:42", running: false))
  }
}
private let now = settingsTestMoment(2026, 10, 23, 15, 0)
