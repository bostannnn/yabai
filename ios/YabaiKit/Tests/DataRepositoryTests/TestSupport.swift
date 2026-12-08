import CoreDatabase
import CoreModel
import DataRepository
import DataStump
import Foundation
import Synchronization
import Testing

struct TestError: Error, LocalizedError, Equatable {
  var message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}
final class Recorder<Value: Sendable>: Sendable {
  let storage: Mutex<Value>
  init(_ value: Value) { storage = Mutex(value) }
  var value: Value { storage.withLock { $0 } }
  @discardableResult func update<R: Sendable>(_ body: (inout Value) throws -> R) rethrows -> R {
    try storage.withLock { try body(&$0) }
  }
}
func constantFlow<T: Sendable>(_ value: T) -> ModelFlow<T> {
  ModelFlow {
    AsyncThrowingStream {
      $0.yield(value)
      $0.finish()
    }
  }
}

final class TestProgressSyncStore: ProgressSyncStore {
  struct State: Sendable {
    var progress: ModelStringMap<ProgressSyncSnapshot> = [:]
    var preferences: ModelStringMap<ModelStringMap<String>> = [:]
    var savedPageCounts: ModelStringMap<Int?> = [:]
    var clears: [String] = []
    var replacements: [String] = []
  }
  let state: Recorder<State>
  init(
    initial: [ProgressSyncSnapshot] = [], preferences: ModelStringMap<ModelStringMap<String>> = [:]
  ) {
    state = Recorder(
      State(progress: ModelStringMap(initial.map { ($0.itemId, $0) }), preferences: preferences))
  }
  var isHydratedFlow: ModelFlow<Bool> { constantFlow(true) }
  var progressByItemIdFlow: ModelFlow<ModelStringMap<ProgressSyncSnapshot>> {
    constantFlow(currentProgressByItemId())
  }
  func currentProgressByItemId() -> ModelStringMap<ProgressSyncSnapshot> { state.value.progress }
  func getProgress(item: ReadableItem) -> ProgressSyncSnapshot? { state.value.progress[item.id] }
  func saveProgress(
    item: ReadableItem, locator: ProgressSyncLocator, isFinished: Bool, isExplicitUnreadReset: Bool,
    syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64
  ) {
    state.update {
      $0.progress[item.id] = ProgressSyncSnapshot(
        itemId: item.id, locatorType: locator.locatorType, page: locator.page, cfi: locator.cfi,
        percent: locator.percent, isFinished: isFinished,
        isExplicitUnreadReset: isExplicitUnreadReset,
        syncState: syncState, updatedAtEpochMillis: updatedAtEpochMillis)
      $0.savedPageCounts[item.id] = .some(pageCount)
    }
  }
  func replaceProgressIfCurrent(expected: ProgressSyncSnapshot, replacement: ProgressSyncSnapshot?)
    async throws -> Bool
  {
    state.update {
      guard $0.progress[expected.itemId] == expected else { return false }
      $0.progress[expected.itemId] = replacement
      $0.replacements.append(expected.itemId)
      return true
    }
  }
  func clearProgress(itemId: String) { state.update { $0.progress[itemId] = nil } }
  func clearItem(itemId: String) {
    state.update {
      $0.progress[itemId] = nil
      $0.savedPageCounts[itemId] = nil
      $0.clears.append(itemId)
    }
  }
  func clearLocalReaderPosition(item: ReadableItem) {
    guard item.format == .CBZ || item.format == .CBR else { return }
    state.update {
      guard var preferences = $0.preferences[item.id] else { return }
      for key in ["resumeAnchorPage", "resumeSegment", "resumeScrollOffsetRatio"] {
        preferences[key] = nil
      }
      $0.preferences[item.id] = preferences.isEmpty ? nil : preferences
    }
  }
}

final class RecordingJournal: JournalRepository {
  struct Saved: Equatable, Sendable {
    var item: JournalItemRef
    var rating: Int?
    var review: String
  }
  struct TakenBack: Sendable {
    var itemId: String
    var since: Int64
  }
  struct State: Sendable {
    var recorded: [JournalProgressInput] = []
    var takenBack: [TakenBack] = []
    var saved: [Saved] = []
    var entryStates: ModelStringMap<SyncState> = [:]
    var sessionStates: ModelStringMap<SyncState> = [:]
    var sourceCalls: [SourceType] = []
  }
  let state = Recorder(State())
  let entries: [ItemJournalEntry]
  let sessions: [JournalReadingSession]
  let error: (any Error)?
  init(
    entries: [ItemJournalEntry] = [], sessions: [JournalReadingSession] = [],
    error: (any Error)? = nil
  ) {
    self.entries = entries
    self.sessions = sessions
    self.error = error
  }
  func observeSnapshot() -> ModelFlow<JournalSnapshot> { constantFlow(JournalSnapshot()) }
  func recordReaderProgress(input: JournalProgressInput) async throws {
    if let error { throw error }
    state.update { $0.recorded.append(input) }
  }
  func saveJournalEntry(item: ReadableItem, rating: Int?, reviewText: String) async throws {
    Issue.record("Unexpected ReadableItem overload")
  }
  func saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) async throws {
    if let error { throw error }
    state.update { $0.saved.append(Saved(item: item, rating: rating, review: reviewText)) }
  }
  func deleteItemJournal(itemId: String) async throws { Issue.record("Unexpected deletion") }
  func takeBackFinishesSince(itemId: String, sinceEpochMillis: Int64) async throws {
    if let error { throw error }
    state.update { $0.takenBack.append(TakenBack(itemId: itemId, since: sinceEpochMillis)) }
  }
  func getDirtyJournalEntriesForSource(sourceType: SourceType) async throws -> [ItemJournalEntry] {
    if let error { throw error }
    state.update { $0.sourceCalls.append(sourceType) }
    return entries.filter { $0.sourceType == sourceType }
  }
  func getDirtyReadingSessionsForSource(sourceType: SourceType) async throws
    -> [JournalReadingSession]
  {
    sessions.filter { $0.sourceType == sourceType }
  }
  func markJournalEntrySyncState(itemId: String, syncState: SyncState) async throws {
    state.update { $0.entryStates[itemId] = syncState }
  }
  func markReadingSessionSyncState(sessionId: String, syncState: SyncState) async throws {
    state.update { $0.sessionStates[sessionId] = syncState }
  }
}

final class RecordingCatalogWriter: RemoteCatalogWriter {
  struct State: Sendable {
    var storedReads = 0
    var itemReads: [SourceType] = []
    var replaceCalls = 0
    var replacedSourceType: SourceType?
    var libraries: [LibraryEntity] = []
    var items: [ReadableItemEntity] = []
    var groups: [RemoteCatalogSyncGroupEntity] = []
    var deltas: [RemoteCatalogDelta] = []
  }
  let state = Recorder(State())
  let existingItems: [ReadableItem]
  let stored: StoredRemoteCatalog?
  let error: (any Error)?
  init(
    existingItems: [ReadableItem] = [], stored: StoredRemoteCatalog? = nil,
    error: (any Error)? = nil
  ) {
    self.existingItems = existingItems
    self.stored = stored
    self.error = error
  }
  func getItemsForSourceType(sourceType: SourceType) async throws -> [ReadableItem] {
    if let error { throw error }
    state.update { $0.itemReads.append(sourceType) }
    return existingItems
  }
  func getStoredSourceCatalog(sourceType: SourceType) async throws -> StoredRemoteCatalog? {
    if let error { throw error }
    state.update { $0.storedReads += 1 }
    return stored
  }
  func replaceSourceCatalog(
    sourceType: SourceType, libraries: [LibraryEntity], items: [ReadableItemEntity],
    syncGroups: [RemoteCatalogSyncGroupEntity]
  ) async throws {
    if let error { throw error }
    state.update {
      $0.replaceCalls += 1
      $0.replacedSourceType = sourceType
      $0.libraries = libraries
      $0.items = items
      $0.groups = syncGroups
    }
  }
  func applySourceCatalogDelta(delta: RemoteCatalogDelta) async throws {
    if let error { throw error }
    state.update { $0.deltas.append(delta) }
  }
}

struct RecordingSourceSync: SourceProgressSync {
  let sourceType: SourceType
  var syncError: (any Error)? = nil
  var pushError: (any Error)? = nil
  var failures: [SourceProgressSyncFailure] = []
  var supported: (@Sendable (ReadableItem) -> Bool)? = nil
  let synced = Recorder<[ReadableItem]>([])
  let pushed = Recorder<[[ReadableItem]]>([])
  func supports(item: ReadableItem) -> Bool { supported?(item) ?? (sourceType == item.sourceType) }
  func syncItem(item: ReadableItem) async throws {
    synced.update { $0.append(item) }
    if let syncError { throw syncError }
  }
  func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure] {
    pushed.update { $0.append(items) }
    if let pushError { throw pushError }
    return failures
  }
}
struct JournalPushCall: Hashable, Sendable {
  var source: SourceType
  var ids: [String]
  var artifacts: ModelOrderedSet<RemoteSyncArtifact>
}
struct RecordingRemoteJournalPusher: RemoteJournalPusher {
  var error: (any Error)? = nil
  var failures: [any Error] = []
  let calls = Recorder<[JournalPushCall]>([])
  func pushPendingJournalEntries(
    sourceType: SourceType, items: [ReadableItem], artifacts: ModelOrderedSet<RemoteSyncArtifact>
  ) async throws -> [any Error] {
    if let error { throw error }
    calls.update {
      $0.append(JournalPushCall(source: sourceType, ids: items.map(\.id), artifacts: artifacts))
    }
    return failures
  }
}
struct RecordingSourceJournalPusher: SourceRemoteJournalPusher {
  var sourceType: SourceType
  var supportedArtifacts: ModelOrderedSet<RemoteSyncArtifact> = [.JOURNAL_ENTRY, .READING_SESSION]
  var error: (any Error)? = nil
  var failures: [any Error] = []
  let calls = Recorder<[JournalPushCall]>([])
  func pushPendingJournalEntries(
    items: [ReadableItem], artifacts: ModelOrderedSet<RemoteSyncArtifact>
  ) async throws -> [any Error] {
    if let error { throw error }
    calls.update {
      $0.append(JournalPushCall(source: sourceType, ids: items.map(\.id), artifacts: artifacts))
    }
    return failures
  }
}
func artifactItem(_ source: SourceType = .GRIMMORY) -> ReadableItem {
  ReadableItem(
    id: source.remoteItemId("1"), sourceType: source,
    libraryId: source.remoteLibraryId("1"), remoteId: "1", title: "Item 1", format: .EPUB)
}
func flushUseCase(
  _ progress: any SourceProgressSync, _ journal: any RemoteJournalPusher,
  _ sources: [any SourceRemoteJournalPusher]
) -> FlushPendingRemoteArtifactsUseCase {
  FlushPendingRemoteArtifactsUseCase(
    flushPendingSourceProgressUseCase: FlushPendingSourceProgressUseCase(
      sourceProgressSyncRegistry: SourceProgressSyncRegistry(syncs: [progress])),
    remoteJournalPusher: journal, sourceJournalPushers: sources)
}
