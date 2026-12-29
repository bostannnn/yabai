import CoreModel
import DataGrimmory
import DataRepository
import FeatureReaderCore
import Foundation
import Synchronization
import Testing

@testable import AppGrimmory

final class FakeGrimmoryCatalogSyncer: GrimmoryCatalogSyncer {
  private let connectionResult: GrimmoryCatalogConnectionResult
  private let result: GrimmoryCatalogSyncResult
  private let failure: (any Error)?
  private let syncGate: (@Sendable () async throws -> Void)?
  private let steps: [GrimmorySyncProgress]
  private let connectRequest = Mutex<GrimmoryCatalogSyncRequest?>(nil)
  private let syncRequest = Mutex<GrimmoryCatalogSyncRequest?>(nil)
  private let calls = Mutex((last: GrimmoryCatalogSyncRequest?.none, sync: 0, refresh: 0))
  var lastRequest: GrimmoryCatalogSyncRequest? { calls.withLock { $0.last } }
  var syncCount: Int { calls.withLock { $0.sync } }
  var refreshCount: Int { calls.withLock { $0.refresh } }
  var lastConnectRequest: GrimmoryCatalogSyncRequest? { connectRequest.withLock { $0 } }
  var lastSyncRequest: GrimmoryCatalogSyncRequest? { syncRequest.withLock { $0 } }

  init(
    connectionResult: GrimmoryCatalogConnectionResult = .init(libraryCount: 0),
    result: GrimmoryCatalogSyncResult = .init(
      libraryCount: 0, itemCount: 0, supportedFormatCounts: [:]),
    failure: (any Error)? = nil, syncGate: (@Sendable () async throws -> Void)? = nil,
    steps: [GrimmorySyncProgress] = []
  ) {
    self.connectionResult = connectionResult
    self.result = result
    self.failure = failure
    self.syncGate = syncGate
    self.steps = steps
  }

  func connect(
    request: GrimmoryCatalogSyncRequest
  ) async throws -> GrimmoryCatalogConnectionResult {
    calls.withLock { $0.last = request }
    connectRequest.withLock { $0 = request }
    if let failure { throw failure }
    return connectionResult
  }

  nonisolated(nonsending) func sync(
    request: GrimmoryCatalogSyncRequest, onProgress: (GrimmorySyncProgress) -> Void
  ) async throws -> GrimmoryCatalogSyncResult {
    syncRequest.withLock { $0 = request }
    calls.withLock {
      $0.last = request
      $0.sync += 1
    }
    try await syncGate?()
    steps.forEach(onProgress)
    if let failure { throw failure }
    return result
  }

  nonisolated(nonsending) func refresh(
    request: GrimmoryCatalogSyncRequest, onProgress: (GrimmorySyncProgress) -> Void
  ) async throws -> GrimmoryCatalogSyncResult {
    calls.withLock {
      $0.last = request
      $0.refresh += 1
    }
    steps.forEach(onProgress)
    if let failure { throw failure }
    return result
  }
}

final class FakeGrimmoryCredentialStore: GrimmoryCredentialStore {
  let sessionFlow: CurrentValueFlow<GrimmoryStoredSession?>
  init(_ initial: GrimmoryStoredSession? = nil) { sessionFlow = CurrentValueFlow(initial) }
  func save(session: GrimmoryStoredSession) async throws { sessionFlow.set(session) }
  func clear() async throws { sessionFlow.set(nil) }
}

protocol StubGrimmoryApi: GrimmoryApi {}
extension StubGrimmoryApi {
  func login(username: String, password: String) async throws -> GrimmorySession {
    throw GrimmoryError("Not used")
  }
  func getLibraries(accessToken: String) async throws -> [Library] {
    throw GrimmoryError("Not used")
  }
  func getBooks(accessToken: String, libraryId: String) async throws -> [ReadableItem] {
    throw GrimmoryError("Not used")
  }
  func bookContentUrl(bookId: String, bookType: String?) -> String {
    Issue.record("Not used")
    return ""
  }
  func bookCoverUrl(bookId: String) -> String {
    Issue.record("Not used")
    return ""
  }
}

func savedGrimmorySession() -> GrimmoryStoredSession {
  .init(
    displayName: "Grimmory", baseUrl: "https://grimmory.example", username: "reader",
    accessToken: "saved-access-token", refreshToken: "saved-refresh-token")
}

func single<T>(_ values: [T]) throws -> T {
  try #require(values.count == 1)
  return try #require(values.first)
}

final class GrimmoryTestReaderSessionStore: ReaderSessionStore {
  let isHydratedFlow = CurrentValueFlow(true)
  let progressByItemIdFlow = CurrentValueFlow(ModelStringMap<ReaderProgressSnapshot>())
  let sessionByItemIdFlow = CurrentValueFlow(ModelStringMap<ReaderSessionSnapshot>())
  func getProgress(item: ReadableItem) -> ReaderProgressSnapshot? {
    progressByItemIdFlow.value[item.id]
  }
  func saveProgress(
    item: ReadableItem, locator: ReaderLocator, isFinished: Bool, isExplicitUnreadReset: Bool,
    syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64
  ) {
    progressByItemIdFlow.update {
      $0[item.id] = ReaderProgressSnapshot(
        itemId: item.id, locatorType: locator.locatorType,
        page: locator.page, cfi: locator.cfi, percent: locator.percent, isFinished: isFinished,
        isExplicitUnreadReset: isExplicitUnreadReset, syncState: syncState,
        updatedAtEpochMillis: updatedAtEpochMillis)
    }
    if let pageCount { updateSession(item: item, pageCount: pageCount) }
  }
  func replaceProgressIfCurrent(
    expected: ReaderProgressSnapshot, replacement: ReaderProgressSnapshot?
  ) async throws -> Bool {
    var replaced = false
    progressByItemIdFlow.update {
      guard $0[expected.itemId] == expected else { return }
      $0[expected.itemId] = replacement
      replaced = true
    }
    return replaced
  }
  func getSession(item: ReadableItem) -> ReaderSessionSnapshot? {
    sessionByItemIdFlow.value[item.id]
  }
  func updateSession(itemId: String, pageCount: Int?, preferences: ModelStringMap<String>) {
    sessionByItemIdFlow.update {
      var session = $0[itemId] ?? ReaderSessionSnapshot(itemId: itemId)
      session.pageCount = pageCount ?? session.pageCount
      for (key, value) in preferences { session.preferences[key] = value }
      $0[itemId] = session
    }
  }
  func clearProgress(itemId: String) { progressByItemIdFlow.update { $0[itemId] = nil } }
  func clearItem(itemId: String) {
    clearProgress(itemId: itemId)
    sessionByItemIdFlow.update { $0[itemId] = nil }
  }
  func restoreItem(itemId: String) {}
}

final class GrimmoryRecordingJournalRepository: JournalRepository {
  private let dirtyEntries: [ItemJournalEntry]
  private let dirtyReads = Mutex(0)
  var dirtyEntryReadCount: Int { dirtyReads.withLock { $0 } }
  private let snapshot = CurrentValueFlow(JournalSnapshot())
  private let cache = Mutex(
    (
      count: 0, events: [JournalReadingEvent](), entries: [ItemJournalEntry](),
      sessions: [JournalReadingSession]()
    ))
  /// What the journal holds each time it is asked. The last answer stays.
  let itemIdAnswers = Mutex<[ModelStringSet]>([])
  let itemsOfPull = Mutex<ModelStringSet?>(nil)
  func getJournalItemIdsForSource(sourceType: SourceType) async throws -> ModelStringSet {
    itemIdAnswers.withLock { $0.count > 1 ? $0.removeFirst() : $0.first ?? [] }
  }
  var replaceCount: Int { cache.withLock { $0.count } }
  var lastEvents: [JournalReadingEvent] { cache.withLock { $0.events } }
  var lastEntries: [ItemJournalEntry] { cache.withLock { $0.entries } }
  var lastSessions: [JournalReadingSession] { cache.withLock { $0.sessions } }
  private let dirtySessions: [JournalReadingSession]
  init(dirtyEntries: [ItemJournalEntry] = [], dirtySessions: [JournalReadingSession] = []) {
    self.dirtyEntries = dirtyEntries
    self.dirtySessions = dirtySessions
  }
  func getDirtyReadingSessionsForSource(sourceType: SourceType) async throws
    -> [JournalReadingSession]
  {
    dirtySessions.filter { $0.sourceType == sourceType }
  }
  func observeSnapshot() -> ModelFlow<JournalSnapshot> { snapshot.flow }
  func recordReaderProgress(input: JournalProgressInput) async throws {}
  func saveJournalEntry(item: ReadableItem, rating: Int?, reviewText: String) async throws {}
  func saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) async throws {}
  func deleteItemJournal(itemId: String) async throws {}
  func getDirtyJournalEntriesForSource(sourceType: SourceType) async throws -> [ItemJournalEntry] {
    dirtyReads.withLock { $0 += 1 }
    return dirtyEntries.filter { $0.sourceType == sourceType }
  }
  func getCleanJournalEntriesForSource(sourceType: SourceType) async throws -> [ItemJournalEntry] {
    lastEntries.filter { $0.sourceType == sourceType }
  }
  func replaceCleanSourceJournalCache(
    sourceType: SourceType, events: [JournalReadingEvent], entries: [ItemJournalEntry],
    sessions: [JournalReadingSession], preserveReviewFieldsWhenIncomingBlank: Bool,
    preserveRatingWhenIncomingBlank: Bool, preserveReadingEventsWhenIncomingIncomplete: Bool,
    preserveReadingSessionsWhenIncomingIncomplete: Bool,
    readingEventReplacementItemIds: ModelStringSet?,
    readingSessionReplacementItemIds: ModelStringSet?,
    journalEntryReplacementItemIds: ModelStringSet?,
    preserveRatingOnlyEntriesWhenIncomingMissing: Bool,
    ratingOnlyPreservationExcludedItemIds: ModelStringSet?
  ) async throws {
    itemsOfPull.withLock { $0 = JournalPull.current?.items }
    cache.withLock { $0 = ($0.count + 1, events, entries, sessions) }
  }
}

func journalEntry(_ item: ReadableItem, rating: Int? = nil, reviewText: String = "")
  -> ItemJournalEntry
{
  ItemJournalEntry(
    itemId: item.id, sourceType: item.sourceType, libraryId: item.libraryId,
    itemTitle: item.title, coverUrl: item.coverUrl, itemKind: item.kind, format: item.format,
    rating: rating, reviewText: reviewText, reviewedAtEpochMillis: nil, updatedAtEpochMillis: 1000,
    syncState: .DIRTY)
}
