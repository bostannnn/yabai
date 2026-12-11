import CoreCommon
import CoreModel
import FeatureReaderCore
import Foundation
import Synchronization
import Testing

@testable import AppCore

struct ProgressPushPlanAddedTest {
  @Test("Added: pushDirtyProgress selects DIRTY and FAILED oldest first, keeping tie order")
  func addedPushDirtyProgressOldestFirstAndOnlyDirtyAndFailed() async throws {
    let h = try ReaderPersistenceHarness()
    for (id, time, state) in [
      ("new", Int64(30), SyncState.DIRTY), ("clean", 0, .CLEAN), ("old", 10, .FAILED),
      ("tie", 10, .DIRTY),
    ] {
      h.store.saveProgress(
        item: persistenceItem(id), locator: ReaderLocator(locatorType: .PAGE, page: 1),
        syncState: state, updatedAtEpochMillis: time)
    }
    var planned: [String] = []
    let failures = try await pushDirtyProgress(readerSessionStore: h.store) { progress in
      planned.append(progress.itemId)
      return .leave
    }
    #expect(planned == ["old", "tie", "new"])
    #expect(failures.isEmpty)
    #expect(h.store.getProgress(item: persistenceItem("old"))?.syncState == .FAILED)
    #expect(h.store.getProgress(item: persistenceItem("new"))?.syncState == .DIRTY)
    try await h.drain()
  }
  @Test("Added: pushDirtyProgress settles locally with a replacement or removes the row")
  func addedPushDirtyProgressSettleLocally() async throws {
    let h = try ReaderPersistenceHarness()
    let keep = persistenceItem("keep")
    let remove = persistenceItem("remove")
    for item in [keep, remove] {
      h.store.saveProgress(
        item: item, locator: ReaderLocator(locatorType: .PAGE, page: 4), syncState: .DIRTY,
        updatedAtEpochMillis: 10)
    }
    let replacement = ReaderProgressSnapshot(
      itemId: keep.id, locatorType: .CFI, cfi: "cfi", percent: 0.4, updatedAtEpochMillis: 20)
    let failures = try await pushDirtyProgress(readerSessionStore: h.store) {
      .settleLocally(replacement: $0.itemId == keep.id ? replacement : nil)
    }
    #expect(failures.isEmpty)
    #expect(h.store.getProgress(item: keep) == replacement)
    #expect(h.store.getProgress(item: remove) == nil)
    try await h.drain()
    #expect(try persistenceSingle(await h.progress.dao.getAll()).toSnapshot() == replacement)
  }
  @Test("Added: pushDirtyProgress Pushed, ServerNewer and Skipped call onSent and settle correctly")
  func addedPushDirtyProgressPushOutcomes() async throws {
    let h = try ReaderPersistenceHarness()
    let sent = Mutex<[String]>([])
    let server = ReaderProgressSnapshot(
      itemId: "remote", locatorType: .PAGE, page: 8, percent: 0.9, isFinished: true,
      updatedAtEpochMillis: 400_000)
    for id in ["pushed", "remote", "skipped"] {
      h.store.saveProgress(
        item: persistenceItem(id), locator: ReaderLocator(locatorType: .PAGE, page: 4),
        syncState: .DIRTY, updatedAtEpochMillis: 10)
    }
    let skippedBefore = h.store.getProgress(item: persistenceItem("skipped"))
    let failures = try await pushDirtyProgress(readerSessionStore: h.store) { progress in
      .push(
        push: {
          switch progress.itemId {
          case "pushed": return .pushed
          case "remote": return .serverNewer(serverCopy: server)
          default: return .skipped
          }
        }, onSent: { sent.withLock { $0.append(progress.itemId) } },
        onFailed: { _ in Issue.record("Unexpected failure") })
    }
    #expect(failures.isEmpty)
    #expect(sent.withLock { $0 } == ["pushed", "remote", "skipped"])
    #expect(h.store.getProgress(item: persistenceItem("pushed"))?.syncState == .CLEAN)
    #expect(h.store.getProgress(item: persistenceItem("pushed"))?.page == 4)
    #expect(h.store.getProgress(item: persistenceItem("remote")) == server)
    #expect(h.store.getProgress(item: persistenceItem("skipped")) == skippedBefore)
    try await h.drain()
  }
  @Test("Added: failed push returns its error, calls onFailed, marks FAILED and continues")
  func addedPushDirtyProgressFailure() async throws {
    let h = try ReaderPersistenceHarness()
    let failed = Mutex(0)
    let sent = Mutex(0)
    for (id, time) in [("fail", Int64(1)), ("next", 2)] {
      h.store.saveProgress(
        item: persistenceItem(id), locator: ReaderLocator(locatorType: .PAGE, page: 3),
        syncState: .DIRTY, updatedAtEpochMillis: time)
    }
    let failures = try await pushDirtyProgress(readerSessionStore: h.store) { progress in
      .push(
        push: {
          if progress.itemId == "fail" { throw PersistenceTestError.expected }
          return .pushed
        },
        onSent: { sent.withLock { $0 += 1 } },
        onFailed: { error in
          #expect(error as? PersistenceTestError == .expected)
          failed.withLock { $0 += 1 }
        })
    }
    #expect(try persistenceSingle(failures) as? PersistenceTestError == .expected)
    #expect(failed.withLock { $0 } == 1)
    #expect(sent.withLock { $0 } == 1)
    #expect(h.store.getProgress(item: persistenceItem("fail"))?.syncState == .FAILED)
    #expect(h.store.getProgress(item: persistenceItem("next"))?.syncState == .CLEAN)
    try await h.drain()
  }
  @Test("Added: unreachable address stops the push run, invokes onFailed and propagates")
  func addedPushDirtyProgressUnreachableStopsRun() async throws {
    let h = try ReaderPersistenceHarness()
    let failed = Mutex(0)
    for (id, time) in [("fail", Int64(1)), ("next", 2)] {
      h.store.saveProgress(
        item: persistenceItem(id), locator: ReaderLocator(locatorType: .PAGE, page: 3),
        syncState: .DIRTY, updatedAtEpochMillis: time)
    }
    var planned: [String] = []
    do {
      _ = try await pushDirtyProgress(readerSessionStore: h.store) { progress in
        planned.append(progress.itemId)
        return .push(
          push: { throw URLError(.cannotConnectToHost) },
          onFailed: { _ in failed.withLock { $0 += 1 } })
      }
      Issue.record("Expected unreachable error")
    } catch { #expect((error as? URLError)?.code == .cannotConnectToHost) }
    #expect(planned == ["fail"])
    #expect(failed.withLock { $0 } == 1)
    #expect(h.store.getProgress(item: persistenceItem("fail"))?.syncState == .DIRTY)
    #expect(h.store.getProgress(item: persistenceItem("next"))?.syncState == .DIRTY)
    try await h.drain()
  }
  @Test(
    "Added: a newer local save during push survives all settlement outcomes", arguments: [0, 1, 2])
  func addedPushDirtyProgressNewerLocalSaveWins(outcome: Int) async throws {
    let h = try ReaderPersistenceHarness()
    let item = persistenceItem()
    h.store.saveProgress(
      item: item, locator: ReaderLocator(locatorType: .PAGE, page: 3), syncState: .DIRTY,
      updatedAtEpochMillis: 123)
    let failures = try await pushDirtyProgress(readerSessionStore: h.store) { _ in
      .push(push: {
        h.store.saveProgress(
          item: item, locator: ReaderLocator(locatorType: .PAGE, page: 7), syncState: .DIRTY,
          updatedAtEpochMillis: 456)
        if outcome == 2 { throw PersistenceTestError.expected }
        if outcome == 1 {
          return .serverNewer(
            serverCopy: ReaderProgressSnapshot(
              itemId: item.id, locatorType: .PAGE, page: 5, updatedAtEpochMillis: 400))
        }
        return .pushed
      })
    }
    #expect(failures.count == (outcome == 2 ? 1 : 0))
    let current = try #require(h.store.getProgress(item: item))
    #expect(current.page == 7)
    #expect(current.syncState == .DIRTY)
    #expect(current.updatedAtEpochMillis == 456)
    try await h.drain()
    #expect(try persistenceSingle(await h.progress.dao.getAll()).toSnapshot() == current)
  }
  @Test("Added: explicit unread reset is removed after push instead of marked clean")
  func addedPushDirtyProgressExplicitUnreadResetIsRemoved() async throws {
    let h = try ReaderPersistenceHarness()
    let item = persistenceItem()
    h.store.saveProgress(
      item: item, locator: ReaderLocator(locatorType: .PAGE, page: 0), isExplicitUnreadReset: true,
      syncState: .DIRTY, updatedAtEpochMillis: 10)
    let failures = try await pushDirtyProgress(readerSessionStore: h.store) { _ in
      .push(push: { .pushed })
    }
    #expect(failures.isEmpty)
    #expect(h.store.getProgress(item: item) == nil)
    try await h.drain()
    #expect(try await h.progress.dao.getAll().isEmpty)
  }
  @Test("Added: cancellation is not a failed push and does not invoke failure callbacks")
  func addedPushDirtyProgressCancellationPropagates() async throws {
    let h = try ReaderPersistenceHarness()
    let failed = Mutex(0)
    h.store.saveProgress(
      item: persistenceItem(), locator: ReaderLocator(locatorType: .PAGE), syncState: .DIRTY)
    do {
      _ = try await pushDirtyProgress(readerSessionStore: h.store) { _ in
        .push(push: { throw CancellationError() }, onFailed: { _ in failed.withLock { $0 += 1 } })
      }
      Issue.record("Expected cancellation")
    } catch { #expect(error is CancellationError) }
    #expect(failed.withLock { $0 } == 0)
    #expect(h.store.getProgress(item: persistenceItem())?.syncState == .DIRTY)
    try await h.drain()
  }
  @Test("Added: cancelled transport error stays cancellation rather than FAILED")
  func addedPushDirtyProgressCancelledTransportPropagates() async throws {
    let h = try ReaderPersistenceHarness()
    let failed = Mutex(0)
    let entered = ReaderTestGate()
    let release = ReaderTestGate()
    h.store.saveProgress(
      item: persistenceItem(), locator: ReaderLocator(locatorType: .PAGE), syncState: .DIRTY)
    let push = Task {
      try await pushDirtyProgress(readerSessionStore: h.store) { _ in
        .push(
          push: {
            entered.open()
            try? await release.wait()
            throw URLError(.cancelled)
          }, onFailed: { _ in failed.withLock { $0 += 1 } })
      }
    }
    try await entered.wait()
    push.cancel()
    do {
      _ = try await push.value
      Issue.record("Expected cancellation")
    } catch { #expect(error is CancellationError) }
    #expect(failed.withLock { $0 } == 0)
    #expect(h.store.getProgress(item: persistenceItem())?.syncState == .DIRTY)
    try await h.drain()
  }
  @Test("Added: newerServerCopy date rules and local refinement")
  func addedNewerServerCopy() throws {
    let local = ReaderProgressSnapshot(
      itemId: "book", locatorType: .PAGE, page: 4, syncState: .DIRTY, updatedAtEpochMillis: 1000)
    #expect(local.newerServerCopy(remote: nil) == nil)
    let undated = ReadingProgress(
      itemId: "book", locatorType: .CFI, cfi: "cfi", percent: 0.8, isFinished: true)
    #expect(local.newerServerCopy(remote: undated) == nil)
    var remote = undated
    remote.updatedAtEpochMillis = 500
    #expect(local.newerServerCopy(remote: remote) == nil)
    remote.updatedAtEpochMillis = 121_000
    #expect(local.newerServerCopy(remote: remote) == nil)  // strict boundary of dirty clock tolerance
    remote.updatedAtEpochMillis = 121_001
    let copy = try #require(local.newerServerCopy(remote: remote))
    #expect(
      copy
        == ReaderProgressSnapshot(
          itemId: "book", locatorType: .CFI, cfi: "cfi", percent: 0.8, isFinished: true,
          updatedAtEpochMillis: 121_001))
    let refined = local.newerServerCopy(
      remote: remote,
      localRefinesRemote: { snapshot, read in
        #expect(snapshot.page == 4)
        #expect(snapshot.syncState == .DIRTY)
        #expect(read?.cfi == "cfi")
        return true
      })
    #expect(refined == nil)
  }
  @Test("Added: heldAtBookEnd and withoutHeld cover finished, threshold and unopened items")
  func addedHeldAtBookEndAndWithoutHeld() {
    let progress: ModelStringMap<ReaderProgressSnapshot> = [
      "finished": ReaderProgressSnapshot(itemId: "finished", locatorType: .PAGE, isFinished: true),
      "threshold": ReaderProgressSnapshot(
        itemId: "threshold", locatorType: .PERCENT, percent: 0.995),
      "under": ReaderProgressSnapshot(itemId: "under", locatorType: .PERCENT, percent: 0.994999),
      "closed": ReaderProgressSnapshot(itemId: "closed", locatorType: .PERCENT, percent: 1),
    ]
    let held = progress.heldAtBookEnd(openItemIds: ["threshold", "finished", "under", "missing"])
    #expect(Array(held) == ["threshold", "finished"])
    let books = ["under", "finished", "closed", "threshold"].map { persistenceItem($0) }
    #expect(books.withoutHeld(heldItemIds: held).map(\.id) == ["under", "closed"])
    #expect(books.withoutHeld(heldItemIds: []) == books)
    #expect(progress.heldAtBookEnd(openItemIds: []).isEmpty)
  }
}
