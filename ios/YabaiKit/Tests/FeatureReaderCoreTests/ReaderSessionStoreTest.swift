import CoreModel
import Foundation
import Synchronization
import Testing

@testable import FeatureReaderCore

struct ReaderSessionStoreTest {
  @Test func defaultArgumentsDispatchToProtocolRequirements() async throws {
    let concrete = RecordingSessionStore()
    let store: any ReaderSessionStore = concrete
    let item = testBook()
    let locator = ReaderLocator(locatorType: .PAGE, page: 4)
    store.saveProgress(item: item, locator: locator)
    let saved = try #require(concrete.saved.withLock { $0 })
    #expect(saved.itemId == item.id)
    #expect(saved.page == 4)
    #expect(saved.syncState == .CLEAN)
    #expect(!saved.isFinished)
    #expect(!saved.isExplicitUnreadReset)
    #expect(abs(saved.updatedAtEpochMillis - currentEpochMillis()) < 5000)
    store.saveProgress(
      item: item, locator: locator, isFinished: true, isExplicitUnreadReset: true,
      syncState: .CLEAN, pageCount: 9, updatedAtEpochMillis: 123)
    #expect(concrete.saved.withLock { $0?.updatedAtEpochMillis } == 123)
    store.updateSession(itemId: item.id)
    #expect(concrete.session.withLock { $0 } == ReaderSessionSnapshot(itemId: item.id))
    store.updateSession(item: item, pageCount: 10, preferences: ["mode": "Curl"])
    #expect(
      concrete.session.withLock { $0 }
        == ReaderSessionSnapshot(itemId: item.id, pageCount: 10, preferences: ["mode": "Curl"]))
    try await store.flushPendingWrites()
    store.requestFlushPendingWrites()
    store.replaceSession(itemId: item.id, replacement: nil)
    #expect(concrete.flushCount.withLock { $0 } == 3)
  }
  @Test func snapshotsRetainLiteralIdentity() {
    #expect(ReaderSessionSnapshot(itemId: "é") != ReaderSessionSnapshot(itemId: "e\u{301}"))
    #expect(
      ReaderSessionSnapshot(itemId: "a", preferences: ["label": "é"])
        != ReaderSessionSnapshot(itemId: "a", preferences: ["label": "e\u{301}"]))
    #expect(
      ReaderLocator(locatorType: .PAGE, percent: .nan)
        == ReaderLocator(locatorType: .PAGE, percent: .nan))
    #expect(
      ReaderChapterPosition(index: 1, count: 1, starts: [-0.0])
        != ReaderChapterPosition(index: 1, count: 1, starts: [0.0]))
    #expect(
      ReaderSessionSnapshot(itemId: "a", preferences: ["a": "1", "b": "2"])
        == ReaderSessionSnapshot(itemId: "a", preferences: ["b": "2", "a": "1"]))
  }
}
private final class RecordingSessionStore: ReaderSessionStore {
  let isHydratedFlow = CurrentValueFlow(true)
  let progressByItemIdFlow = CurrentValueFlow<ModelStringMap<ReaderProgressSnapshot>>([:])
  let sessionByItemIdFlow = CurrentValueFlow<ModelStringMap<ReaderSessionSnapshot>>([:])
  let saved = Mutex<ReaderProgressSnapshot?>(nil)
  let session = Mutex<ReaderSessionSnapshot?>(nil)
  let flushCount = Mutex(0)
  func getProgress(item: ReadableItem) -> ReaderProgressSnapshot? { saved.withLock { $0 } }
  func saveProgress(
    item: ReadableItem, locator: ReaderLocator, isFinished: Bool, isExplicitUnreadReset: Bool,
    syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64
  ) {
    saved.withLock {
      $0 = .init(
        itemId: item.id, locatorType: locator.locatorType, page: locator.page, cfi: locator.cfi,
        percent: locator.percent, isFinished: isFinished,
        isExplicitUnreadReset: isExplicitUnreadReset,
        syncState: syncState, updatedAtEpochMillis: updatedAtEpochMillis)
    }
  }
  func replaceProgressIfCurrent(
    expected: ReaderProgressSnapshot, replacement: ReaderProgressSnapshot?
  ) async throws -> Bool { false }
  func flushPendingWrites() async throws { flushCount.withLock { $0 += 1 } }
  func requestFlushPendingWrites() { flushCount.withLock { $0 += 1 } }
  func replaceSession(itemId: String, replacement: ReaderSessionSnapshot?) {
    flushCount.withLock { $0 += 1 }
  }
  func getSession(item: ReadableItem) -> ReaderSessionSnapshot? { session.withLock { $0 } }
  func updateSession(itemId: String, pageCount: Int?, preferences: ModelStringMap<String>) {
    session.withLock { $0 = .init(itemId: itemId, pageCount: pageCount, preferences: preferences) }
  }
  func clearProgress(itemId: String) {}
  func clearItem(itemId: String) {}
  func restoreItem(itemId: String) {}
}
