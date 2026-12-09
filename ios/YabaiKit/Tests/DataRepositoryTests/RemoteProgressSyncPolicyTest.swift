import CoreModel
import DataRepository
import Testing

struct RemoteProgressSyncPolicyTest {
  @Test("local position that refines the remote one is kept even when the remote is newer")
  func localPositionThatRefinesTheRemoteOneIsKeptEvenWhenTheRemoteIsNewer() {
    let local = ProgressSyncSnapshot(
      itemId: "book-1", locatorType: .CFI, cfi: "{}", syncState: .CLEAN, updatedAtEpochMillis: 10)
    let remote = ReadingProgress(
      itemId: "book-1", locatorType: .PAGE, page: 3, updatedAtEpochMillis: 20)
    let refined = decideRemoteProgressSync(
      local: local, remote: remote, nowEpochMillis: 30, localRefinesRemote: { _, _ in true })
    let cleared = decideRemoteProgressSync(
      local: local, remote: nil, nowEpochMillis: 30,
      missingRemoteClearsLocal: true, localRefinesRemote: { _, _ in true })
    #expect(refined == .keepLocal)
    #expect(cleared == .keepLocal)
  }
  @Test(
    "a pending local save gives way only to a server copy newer by more than the clock tolerance")
  func aPendingLocalSaveGivesWayOnlyToAServerCopyNewerByMoreThanTheClockTolerance() {
    let local = ProgressSyncSnapshot(
      itemId: "book-1", locatorType: .PAGE, page: 12, syncState: .DIRTY,
      updatedAtEpochMillis: 1_000_000)
    func remoteAt(_ time: Int64) -> ReadingProgress {
      ReadingProgress(itemId: "book-1", locatorType: .PAGE, page: 30, updatedAtEpochMillis: time)
    }
    let ownPush = decideRemoteProgressSync(
      local: local, remote: remoteAt(1_000_000 + 60_000), nowEpochMillis: 0)
    let elsewhere = decideRemoteProgressSync(
      local: local,
      remote: remoteAt(1_000_000 + PENDING_LOCAL_PROGRESS_CLOCK_TOLERANCE_MILLIS + 1),
      nowEpochMillis: 0)
    let clean = decideRemoteProgressSync(
      local: local.copy { $0.syncState = .CLEAN }, remote: remoteAt(1_000_000 + 60_000),
      nowEpochMillis: 0)
    #expect(ownPush == .keepLocal)
    if case .applyRemote(let locator, _, _) = elsewhere {
      #expect(locator.page == 30)
    } else {
      Issue.record("Expected ApplyRemote")
    }
    if case .applyRemote(let locator, _, _) = clean {
      #expect(locator.page == 30)
    } else {
      Issue.record("Expected ApplyRemote")
    }
  }
  @Test("missing remote progress keeps dirty local progress by default")
  func missingRemoteProgressKeepsDirtyLocalProgressByDefault() {
    let local = ProgressSyncSnapshot(
      itemId: "book-1", locatorType: .PERCENT, percent: 0.55, syncState: .DIRTY,
      updatedAtEpochMillis: 10)
    #expect(decideRemoteProgressSync(local: local, remote: nil, nowEpochMillis: 20) == .keepLocal)
  }
  @Test("missing remote progress clears clean local progress only when explicitly requested")
  func missingRemoteProgressClearsCleanLocalProgressOnlyWhenExplicitlyRequested() {
    let local = ProgressSyncSnapshot(
      itemId: "book-1", locatorType: .PERCENT, percent: 0.55, syncState: .CLEAN,
      updatedAtEpochMillis: 10)
    #expect(
      decideRemoteProgressSync(
        local: local, remote: nil, nowEpochMillis: 20, missingRemoteClearsLocal: true)
        == .clearLocal)
  }
  @Test("explicit remote reset keeps dirty local progress when remote clear override is disabled")
  func explicitRemoteResetKeepsDirtyLocalProgressWhenRemoteClearOverrideIsDisabled() {
    let local = ProgressSyncSnapshot(
      itemId: "book-1", locatorType: .PERCENT, percent: 0.55, syncState: .DIRTY,
      updatedAtEpochMillis: 10)
    #expect(
      decideRemoteProgressSync(
        local: local, remote: nil, nowEpochMillis: 20,
        missingRemoteClearsLocal: true, remoteClearOverridesLocal: false) == .keepLocal)
  }
  @Test("older remote progress does not overwrite clean local progress")
  func olderRemoteProgressDoesNotOverwriteCleanLocalProgress() {
    let local = ProgressSyncSnapshot(
      itemId: "book-1", locatorType: .PERCENT, percent: 0.80, syncState: .CLEAN,
      updatedAtEpochMillis: 200)
    let remote = ReadingProgress(
      itemId: "book-1", locatorType: .PERCENT, percent: 0.35, updatedAtEpochMillis: 100)
    #expect(
      decideRemoteProgressSync(local: local, remote: remote, nowEpochMillis: 250) == .keepLocal)
  }
  @Test("newer remote progress overwrites clean local progress")
  func newerRemoteProgressOverwritesCleanLocalProgress() {
    let local = ProgressSyncSnapshot(
      itemId: "book-1", locatorType: .PERCENT, percent: 0.35, syncState: .CLEAN,
      updatedAtEpochMillis: 100)
    let remote = ReadingProgress(
      itemId: "book-1", locatorType: .PERCENT, percent: 0.80, updatedAtEpochMillis: 200)
    #expect(
      decideRemoteProgressSync(local: local, remote: remote, nowEpochMillis: 250)
        == .applyRemote(
          locator: remote.toProgressSyncLocator(), isFinished: false, updatedAtEpochMillis: 200))
  }
}
