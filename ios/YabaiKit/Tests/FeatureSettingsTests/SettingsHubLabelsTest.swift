import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureSettings

struct SettingsHubLabelsTest {
  @Test func limitedCoverFailurePreviewKeepsTotal() {
    let rows = (0..<8).map { CoverPreloadFailureUiItem(title: "Title \($0)", variant: "Grid", reason: "Offline") }
    let state = CoverPreloadUiState(failedItems: rows, result: .init(loaded: 12, total: 60, failedTitles: 10))
    #expect(state.failedTitleCount == 10)
    #expect(state.runningLabel == nil)
    let cancelling = CoverPreloadUiState(isRunning: true, message: "Cancelling cover preload...")
    #expect(cancelling.runningLabel == cancelling.message)
    #expect(CoverPreloadUiState(isRunning: true).runningLabel == "Preloading covers")
    #expect(coversLine(state) == CoversLine("10 covers didn't download", isProblem: true))
    #expect(state.result?.fraction == 0.2)
    #expect(CoverPreloadSummary(loaded: 0, total: 0, failedTitles: 0).fraction == 0)
  }

  @Test("source status follows the stored session and connectivity")
  func test1() {
    let connected = RemoteSourceConnectionUiState(source: .KAVITA, hasStoredSession: true)
    #expect(
      remoteSourceHubStatus(
        connection: RemoteSourceConnectionUiState(source: .KAVITA), connectivity: .Online,
        lastSyncedAtEpochMillis: nil) == SourceHubStatus(label: "Not connected", tone: .neutral))
    #expect(
      remoteSourceHubStatus(
        connection: connected, connectivity: .Unknown, lastSyncedAtEpochMillis: nil)
        == SourceHubStatus(label: "Connected", tone: .good))
    #expect(
      remoteSourceHubStatus(
        connection: connected, connectivity: .Offline, lastSyncedAtEpochMillis: NOW)
        == SourceHubStatus(label: "Offline", tone: .neutral))
    #expect(
      remoteSourceHubStatus(
        connection: connected, connectivity: .Checking, lastSyncedAtEpochMillis: NOW)
        == SourceHubStatus(label: "Checking", tone: .neutral))
  }
  @Test("a connected source says when it last synced")
  func test2() {
    let connected = RemoteSourceConnectionUiState(source: .KAVITA, hasStoredSession: true)
    let today = settingsTestMoment(2026, 11, 6, 9, 12)
    #expect(
      remoteSourceHubStatus(
        connection: connected, connectivity: .Online, lastSyncedAtEpochMillis: today,
        nowEpochMillis: NOW) == SourceHubStatus(label: "Synced 09:12", tone: .good))
    #expect(
      remoteSourceHubStatus(
        connection: connected, connectivity: .Online, lastSyncedAtEpochMillis: today - DAY,
        nowEpochMillis: NOW
      ).label == "Synced yesterday")
  }
  @Test("an active action wins over the stored state")
  func test3() {
    #expect(
      remoteSourceHubStatus(
        connection: RemoteSourceConnectionUiState(
          source: .GRIMMORY, isConnecting: true, activeAction: .connect), connectivity: .Online,
        lastSyncedAtEpochMillis: nil
      ).label == "Connecting")
    #expect(
      remoteSourceHubStatus(
        connection: RemoteSourceConnectionUiState(
          source: .GRIMMORY, hasStoredSession: true, isConnecting: true, activeAction: .fastSync),
        connectivity: .Online, lastSyncedAtEpochMillis: NOW
      ).label == "Syncing")
  }
  @Test("sync summary reads as a status line")
  func test4() {
    #expect(SyncSettingsUiState().summaryLabel() == "Up to date")
    #expect(
      SyncSettingsUiState(pendingCount: 1, queuedCount: 1).summaryLabel()
        == "1 item waiting to upload")
    #expect(
      SyncSettingsUiState(pendingCount: 3, queuedCount: 2, failedCount: 1).summaryLabel()
        == "3 items waiting to upload")
    #expect(
      SyncSettingsUiState(pendingCount: 3, queuedCount: 2, failedCount: 1).detailLabel()
        == "1 failed, 2 queued")
  }
  @Test("books no longer in the library show only when nothing waits")
  func test5() {
    let gone = [
      goneItem("grimmory:item:2", "Moths of Lisbon", "Progress"),
      goneItem("grimmory:item:2", "Moths of Lisbon", "Reading session"),
      goneItem("grimmory:item:5", "A Field Guide to Fog", "Journal entry"),
    ]
    #expect(
      SyncSettingsUiState(goneItems: gone).summaryLabel() == "2 books no longer in your library")
    #expect(
      SyncSettingsUiState(goneItems: Array(gone.prefix(2))).summaryLabel()
        == "1 book no longer in your library")
    #expect(
      SyncSettingsUiState(pendingCount: 1, queuedCount: 1, goneItems: gone).summaryLabel()
        == "1 item waiting to upload")
  }
  @Test("a gone book is one row with what it held")
  func test6() {
    let rows = SyncSettingsUiState(goneItems: [
      goneItem("grimmory:item:2", "Moths of Lisbon", "Progress"),
      goneItem("grimmory:item:2", "Moths of Lisbon", "Reading session"),
      goneItem("grimmory:item:2", "Moths of Lisbon", "Reading session"),
      goneItem("grimmory:item:5", "A Field Guide to Fog", "Journal entry"),
    ]).goneRows()
    #expect(
      rows == [
        SyncQueueRow(
          title: "Moths of Lisbon", line: "Grimmory · Progress, 2 reading sessions", failed: false),
        SyncQueueRow(
          title: "A Field Guide to Fog", line: "Grimmory · Journal entry", failed: false),
      ])
  }
  @Test("drawer order summary is the order itself")
  func test7() {
    #expect(drawerOrderSummary([.GRIMMORY, .KAVITA]) == "Grimmory, Kavita")
    #expect(drawerOrderSummary([]) == "The order of your sources")
  }
  @Test("filter chips summary counts each library's filters in the sources' order")
  func test8() {
    let kavitaDefault = resolveLibraryFilterPanels(sourceType: .KAVITA, preferredPanels: nil).count
    let local = Array(
      resolveLibraryFilterPanels(sourceType: .LOCAL, preferredPanels: nil).prefix(2))
    #expect(
      filterChipsSummary([.KAVITA, .LOCAL], [.LOCAL: local])
        == "\(kavitaDefault) in Kavita, 2 in Local")
  }
  @Test("the covers row says the job, what failed, how it went, or what it is for")
  func test9() {
    #expect(failedCoversTitle(1) == "1 cover didn't download")
    let failed = CoverPreloadUiState(result: .init(loaded: 34, total: 36, failedTitles: 2))
    #expect(coversLine(failed) == CoversLine("2 covers didn't download", isProblem: true))
    var running = failed
    running.isRunning = true
    running.progressLabel = "3 of 36 covers"
    #expect(coversLine(running) == CoversLine("3 of 36 covers"))
    #expect(
      coversLine(.init(message: "Preloaded 36 covers.", result: .init(loaded: 36, total: 36, failedTitles: 0)))
        == CoversLine("36 of 36 loaded in the last run"))
    #expect(
      coversLine(.init(message: "Storage is full", isError: true)) == CoversLine("Storage is full", isProblem: true))
    #expect(coversLine(.init()) == CoversLine("Keep covers here for browsing offline"))
  }
  @Test("the server row names the account and the backup address")
  func test10() {
    #expect(
      serverAccountLine(
        RemoteSourceConnectionUiState(
          source: .KAVITA, backupBaseUrl: "http://books.example.com:5000/", username: "reader"))
        == "reader · backup books.example.com:5000")
    #expect(
      serverAccountLine(
        RemoteSourceConnectionUiState(source: .KAVITA, backupBaseUrl: "", username: "")) == nil)
  }
}

private let DAY: Int64 = 24 * 60 * 60 * 1000
private let NOW = settingsTestMoment(2026, 11, 6, 12, 0)
private func goneItem(_ bookKey: String, _ title: String, _ artifact: String)
  -> SyncSettingsGoneItem
{
  SyncSettingsGoneItem(
    bookKey: bookKey, title: title, sourceLabel: "Grimmory", artifactLabel: artifact)
}
