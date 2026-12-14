import CoreCommon
import CoreModel
import DataRepository
import FeatureDownloads
import FeatureReaderCore
import Foundation
import Synchronization
import Testing

@testable import AppCore

let pendingComic = ReadableItem(
  id: "kavita:item:pending", sourceType: .KAVITA, libraryId: "kavita:library:1",
  remoteId: "pending", title: "Pending Comic", format: .CBZ, pageCount: 12)
let pendingBook = ReadableItem(
  id: "grimmory:item:pending", sourceType: .GRIMMORY, libraryId: "grimmory:library:1",
  remoteId: "pending", title: "Pending Book", format: .EPUB, pageCount: 12)
let startupComic = ReadableItem(
  id: "kavita:item:startup-pending", sourceType: .KAVITA, libraryId: "kavita:library:1",
  remoteId: "startup-pending", title: "Startup Pending Comic", format: .CBZ, pageCount: 12)

struct PendingError: LocalizedError {
  let errorDescription: String?
  init(_ message: String = "Progress rejected") { errorDescription = message }
}

func pendingEntry(_ item: ReadableItem, state: SyncState = .FAILED) -> ItemJournalEntry {
  .init(
    itemId: item.id, sourceType: item.sourceType, libraryId: item.libraryId,
    itemTitle: item.title, coverUrl: item.coverUrl, itemKind: item.kind, format: item.format,
    rating: 4, reviewText: "Worth keeping.", reviewedAtEpochMillis: 200,
    updatedAtEpochMillis: 200, syncState: state)
}

func pendingSession(_ item: ReadableItem) -> JournalReadingSession {
  .init(
    id: "\(item.id):session:1", itemId: item.id, sourceType: item.sourceType,
    libraryId: item.libraryId, itemTitle: item.title, coverUrl: item.coverUrl,
    itemKind: item.kind, format: item.format, mediaType: item.format == .CBZ ? .COMIC : .BOOK,
    startedAtEpochMillis: 300, endedAtEpochMillis: 400, durationMillis: 100,
    fromPercent: nil, toPercent: nil, fromPage: 1, toPage: 4, pageCount: item.pageCount,
    syncState: .DIRTY)
}

final class PendingStore: ReaderSessionStore {
  let isHydratedFlow = CurrentValueFlow(true)
  let progressByItemIdFlow = CurrentValueFlow<ModelStringMap<ReaderProgressSnapshot>>([:])
  let sessionByItemIdFlow = CurrentValueFlow<ModelStringMap<ReaderSessionSnapshot>>([:])
  func getProgress(item: ReadableItem) -> ReaderProgressSnapshot? { progressByItemIdFlow.value[item.id] }
  func getSession(item: ReadableItem) -> ReaderSessionSnapshot? { sessionByItemIdFlow.value[item.id] }
  func saveProgress(
    item: ReadableItem, locator: ReaderLocator, isFinished: Bool, isExplicitUnreadReset: Bool,
    syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64
  ) {
    progressByItemIdFlow.update {
      $0[item.id] = ReaderProgressSnapshot(
        itemId: item.id, locatorType: locator.locatorType, page: locator.page, cfi: locator.cfi,
        percent: locator.percent, isFinished: isFinished, isExplicitUnreadReset: isExplicitUnreadReset,
        syncState: syncState, updatedAtEpochMillis: updatedAtEpochMillis)
    }
    if let pageCount { updateSession(item: item, pageCount: pageCount) }
  }
  func updateSession(itemId: String, pageCount: Int?, preferences: ModelStringMap<String>) {
    sessionByItemIdFlow.update {
      $0[itemId] = .init(itemId: itemId, pageCount: pageCount, preferences: preferences)
    }
  }
  func replaceProgressIfCurrent(
    expected: ReaderProgressSnapshot, replacement: ReaderProgressSnapshot?
  ) async throws -> Bool {
    var changed = false
    progressByItemIdFlow.update {
      if $0[expected.itemId] == expected {
        $0[expected.itemId] = replacement
        changed = true
      }
    }
    return changed
  }
  func clearProgress(itemId: String) { progressByItemIdFlow.update { $0[itemId] = nil } }
  func clearItem(itemId: String) {
    clearProgress(itemId: itemId)
    sessionByItemIdFlow.update { $0[itemId] = nil }
  }
  func restoreItem(itemId: String) {}
}

struct PendingJournal: JournalRepository {
  let snapshot: CurrentValueFlow<JournalSnapshot>
  let delayed: ModelFlow<JournalSnapshot>?
  func observeSnapshot() -> ModelFlow<JournalSnapshot> { delayed ?? snapshot.flow }
  func recordReaderProgress(input: JournalProgressInput) async throws {}
  func saveJournalEntry(item: ReadableItem, rating: Int?, reviewText: String) async throws {}
  func saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) async throws {}
  func deleteItemJournal(itemId: String) async throws {}
}

final class PendingPusher: SourceProgressSync {
  let sourceType: SourceType
  let failure: (any Error)?
  let blocking: Bool
  let markFailed: PendingStore?
  let gate = ReaderTestGate()
  let calls = CurrentValueFlow<[[String]]>([])
  var invocations: [[String]] { calls.value }
  init(_ source: SourceType, failure: (any Error)?, blocking: Bool, markFailed: PendingStore?) {
    sourceType = source
    self.failure = failure
    self.blocking = blocking
    self.markFailed = markFailed
  }
  func syncItem(item: ReadableItem) async throws {}
  func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure] {
    let books = items.filter { supports(item: $0) }
    guard !books.isEmpty else { return [] }
    calls.update { $0.append(books.map(\.id)) }
    try await gate.wait()
    guard let failure else { return [] }
    if isCancellation(failure) { throw failure }
    if let markFailed {
      for item in books {
        guard let current = markFailed.getProgress(item: item) else { continue }
        var failed = current
        failed.syncState = .FAILED
        _ = try await markFailed.replaceProgressIfCurrent(expected: current, replacement: failed)
      }
    }
    return [.init(sourceType: sourceType, throwable: failure, blocksDependentArtifacts: blocking)]
  }
}

final class PendingJournalPusher: RemoteJournalPusher {
  let failure: (any Error)?
  let calls = Mutex<[(SourceType, [String])]>([])
  init(_ failure: (any Error)?) { self.failure = failure }
  func pushPendingJournalEntries(
    sourceType: SourceType, items: [ReadableItem], artifacts: ModelOrderedSet<RemoteSyncArtifact>
  ) async throws -> [any Error] {
    calls.withLock { $0.append((sourceType, items.map(\.id))) }
    guard let failure else { return [] }
    if isCancellation(failure) { throw failure }
    return [failure]
  }
}

struct PendingJournalSupport: SourceRemoteJournalPusher {
  let sourceType: SourceType
  let pusher: PendingJournalPusher
  let supportedArtifacts: ModelOrderedSet<RemoteSyncArtifact> = [.JOURNAL_ENTRY, .READING_SESSION]
  func pushPendingJournalEntries(
    items: [ReadableItem], artifacts: ModelOrderedSet<RemoteSyncArtifact>
  ) async throws -> [any Error] {
    try await pusher.pushPendingJournalEntries(sourceType: sourceType, items: items, artifacts: artifacts)
  }
}

/// Scheduling yields only. All elapsed time, including the debounce, comes from the test.
@MainActor func pendingUntil(_ condition: () -> Bool) async throws {
  for _ in 0..<100_000 {
    if condition() { return }
    try Task.checkCancellation()
    await Task.yield()
  }
  throw PersistenceTestError.timeout
}

final class PendingClock: Sendable {
  let epoch = CurrentValueFlow<Int64>(1_000)
  let elapsed = CurrentValueFlow<Int64>(0)
  let registrations = CurrentValueFlow(0)
  let retryDelays = CurrentValueFlow<[Int64]>([])
  func now() -> Int64 { epoch.value }
  func advance(_ millis: Int64) { epoch.update { $0 += millis } }
  func sleep(_ millis: Int64) async throws {
    let deadline = elapsed.value + millis
    registrations.update { $0 += 1 }
    try await wait(until: deadline)
  }

  // Keep the sync harness's debounce signal distinct from scheduled retries.
  // Reader deadlines use the ordinary clock, independent of their duration.
  func sleepForSync(_ millis: Int64) async throws {
    if millis == 1_500 { return try await sleep(millis) }
    let deadline = elapsed.value + millis
    retryDelays.update { $0.append(millis) }
    try await wait(until: deadline)
  }

  private func wait(until deadline: Int64) async throws {
    for try await instant in elapsed {
      try Task.checkCancellation()
      if instant >= deadline { return }
    }
    try Task.checkCancellation()
  }
}
