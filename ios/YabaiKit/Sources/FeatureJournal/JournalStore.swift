import CoreDatabase
import CoreModel
import DataRepository
import Foundation
import Synchronization

public protocol JournalStore: Sendable {
  associatedtype EventsObservation: AsyncSequence & Sendable
  where EventsObservation.Element == [JournalReadingEventEntity]
  associatedtype SessionsObservation: AsyncSequence & Sendable
  where SessionsObservation.Element == [JournalReadingSessionEntity]
  associatedtype EntriesObservation: AsyncSequence & Sendable
  where EntriesObservation.Element == [ItemJournalEntryEntity]
  func observeReadingEvents() -> EventsObservation
  func observeReadingSessions() -> SessionsObservation
  func observeJournalEntries() -> EntriesObservation
  func updateReadingEvents(
    itemId: String, next: @escaping @Sendable ([JournalReadingEventEntity]) -> JournalReadingEventEntity?
  ) async throws
  func insertReadingSession(session: JournalReadingSessionEntity) async throws
  func updateJournalEntry(
    itemId: String, edit: @escaping @Sendable (ItemJournalEntryEntity?) -> ItemJournalEntryEntity
  ) async throws
  func deleteItemJournal(itemId: String) async throws
  func settleJournalEntry(
    uploaded: ItemJournalEntryEntity, syncState: String, note: JournalReviewNoteUpdate
  ) async throws
  func deleteFinishedReadingEventsForItemSince(
    itemId: String, sinceEpochMillis: Int64
  ) async throws -> Int
  func getReadingSessionsForItem(itemId: String) async throws
    -> [JournalReadingSessionEntity]
  func replaceCleanSourceJournalCache(
    sourceType: String,
    events: [JournalReadingEventEntity],
    entries: [ItemJournalEntryEntity],
    sessions: [JournalReadingSessionEntity],
    preserveReviewFieldsWhenIncomingBlank: Bool,
    preserveRatingWhenIncomingBlank: Bool,
    preserveReadingEventsWhenIncomingIncomplete: Bool,
    preserveReadingSessionsWhenIncomingIncomplete: Bool,
    readingEventReplacementItemIds: ModelStringSet?,
    readingSessionReplacementItemIds: ModelStringSet?,
    journalEntryReplacementItemIds: ModelStringSet?,
    preserveRatingOnlyEntriesWhenIncomingMissing: Bool,
    ratingOnlyPreservationExcludedItemIds: ModelStringSet?
  ) async throws
  func getDirtyJournalEntriesForSource(sourceType: String) async throws
    -> [ItemJournalEntryEntity]
  func getCleanJournalEntriesForSource(sourceType: String) async throws
    -> [ItemJournalEntryEntity]
  func getJournalItemIdsForSource(sourceType: String) async throws -> [String]
  func getDirtyReadingSessionsForSource(sourceType: String) async throws
    -> [JournalReadingSessionEntity]
  func updateJournalEntrySyncState(itemId: String, syncState: String)
    async throws -> Int
  func updateJournalEntryRemoteReviewNoteId(
    itemId: String, remoteReviewNoteId: String?
  ) async throws -> Int
  func updateReadingSessionSyncState(sessionId: String, syncState: String)
    async throws -> Int
}
extension JournalDao: JournalStore {}
public protocol JournalCatalogStore: Sendable {
  associatedtype ItemsObservation: AsyncSequence & Sendable
  where ItemsObservation.Element == [ReadableItemLibraryEntity]
  func observeLibraryItems() -> ItemsObservation
}
extension RemoteCatalogDao: JournalCatalogStore {}

// The screen's synchronous action launches a task in the owner's scope. Only that
// task inherits this confirmation, even when two screens delete the same book.
enum JournalDeletion {
  @TaskLocal static var completion: (@MainActor @Sendable (String, Bool) -> Void)?
}

// Reserve before the caller's scope launches work, including deferred read-status changes.
package protocol OrderedJournalRecorder: JournalEventRecorder, JournalWriteOrdering {
  var journalWrites: JournalWriteQueue { get }
}

extension OrderedJournalRecorder {
  package func trackJournalSession(itemId: String) -> @Sendable () -> Bool {
    journalWrites.trackSession(itemId: itemId)
  }

  package func orderedJournalWrite(
    itemId: String, operation: @escaping @Sendable () async throws -> Void
  ) -> @Sendable () async throws -> Void {
    journalWrites.reserve(itemId: itemId, operation: operation)
  }
}

package final class JournalWriteQueue: Sendable {
  private final class Reservation: Sendable {
    let release: @Sendable () -> Void
    init(release: @escaping @Sendable () -> Void) { self.release = release }
    // The caller can be cancelled before it ever invokes the returned closure.
    deinit { release() }
  }
  private struct Turn {
    let order: UInt64
    let ready: CurrentValueFlow<Bool>
  }
  private struct State {
    var order: UInt64 = 0
    var waiting: [[UInt16]: ArraySlice<Turn>] = [:]
    var sessions: [UUID: (key: [UInt16], order: UInt64)] = [:]
  }
  private let state = Mutex(State())

  package init() {}

  // Remember where the visit began without holding a queue slot while the book is open.
  fileprivate func trackSession(itemId: String) -> @Sendable () -> Bool {
    let id = UUID()
    let key = textKey(itemId)
    state.withLock { $0.sessions[id] = (key, $0.order) }
    let visit = Reservation { [self] in state.withLock { $0.sessions[id] = nil } }
    return { [self] in
      withExtendedLifetime(visit) { state.withLock { $0.sessions[id] != nil } }
    }
  }

  fileprivate func didDelete(itemId: String) {
    let key = textKey(itemId)
    state.withLock { state in
      // The delete still owns the first turn. Visits begun after it was requested survive.
      guard let delete = state.waiting[key]?.first else { return }
      state.sessions = state.sessions.filter { $0.value.key != key || $0.value.order >= delete.order }
    }
  }

  package func enqueue(
    itemId: String, launch: (@escaping @Sendable () async throws -> Void) -> Task<Void, any Error>,
    operation: @escaping @Sendable () async throws -> Void
  ) {
    _ = launch(reserve(itemId: itemId, operation: operation))
  }

  func reserve(
    itemId: String, operation: @escaping @Sendable () async throws -> Void
  ) -> @Sendable () async throws -> Void {
    let key = textKey(itemId)
    let turn = state.withLock { state in
      state.order &+= 1
      let turn = CurrentValueFlow(state.waiting[key] == nil)
      state.waiting[key, default: []].append(Turn(order: state.order, ready: turn))
      return turn
    }
    let reservation = Reservation { [self] in
      let next = state.withLock { state -> CurrentValueFlow<Bool>? in
        guard let index = state.waiting[key]?.firstIndex(where: { $0.ready === turn }) else { return nil }
        let first = index == state.waiting[key]?.startIndex
        state.waiting[key]?.remove(at: index)
        if state.waiting[key]?.isEmpty == true { state.waiting[key] = nil }
        return first ? state.waiting[key]?.first?.ready : nil
      }
      next?.set(true)
    }
    return {
      defer { reservation.release() }
      if !turn.value {
        for try await ready in turn where ready { break }
      }
      try Task.checkCancellation()
      try await operation()
    }
  }
}

public final class RoomJournalRepository<J: JournalStore, C: JournalCatalogStore>:
  JournalRepository, JournalReadingSessionRecorder, OrderedJournalRecorder
{
  private let journalDao: J
  private let remoteCatalogDao: C
  private let stateComputer: JournalStateComputer
  private let nowEpochMillis: @Sendable () -> Int64
  package let journalWrites = JournalWriteQueue()
  public init(
    journalDao: J, remoteCatalogDao: C,
    stateComputer: JournalStateComputer = JournalStateComputer(),
    nowEpochMillis: @escaping @Sendable () -> Int64 = currentEpochMillis
  ) {
    self.journalDao = journalDao
    self.remoteCatalogDao = remoteCatalogDao
    self.stateComputer = stateComputer
    self.nowEpochMillis = nowEpochMillis
  }
  public func observeSnapshot() -> ModelFlow<JournalSnapshot> {
    observeSnapshot(
      extraCatalogItems: ModelFlow {
        AsyncThrowingStream {
          $0.yield([])
          $0.finish()
        }
      })
  }
  public func observeSnapshot(extraCatalogItems: ModelFlow<[ReadableItem]>) -> ModelFlow<
    JournalSnapshot
  > {
    let catalog = mapJournalFlow(remoteCatalogDao.observeLibraryItems()) {
      $0.compactMap { SourceType(rawValue: $0.sourceType) == nil ? nil : $0.toDomainOrNull() }
    }
    return snapshotFor(
      mapJournalFlow(combineJournalFlows([catalog, extraCatalogItems])) {
        ModelStringMap($0.flatMap { $0 }.map { ($0.id, $0) })
      })
  }
  public func observeSnapshotForCatalog(catalogItems: ModelFlow<[ReadableItem]>) -> ModelFlow<
    JournalSnapshot
  > {
    snapshotFor(mapJournalFlow(catalogItems) { ModelStringMap($0.map { ($0.id, $0) }) })
  }
  private func snapshotFor(_ catalog: ModelFlow<ModelStringMap<ReadableItem>>) -> ModelFlow<
    JournalSnapshot
  > {
    let flows = journalInputs() + [mapJournalFlow(catalog) { JournalInput.catalog($0) }]
    return mapJournalFlow(combineJournalFlows(flows)) { [stateComputer] values in
      var events: [JournalReadingEvent] = []
      var sessions: [JournalReadingSession] = []
      var entries: [ItemJournalEntry] = []
      var catalog = ModelStringMap<ReadableItem>()
      for value in values {
        switch value {
        case .events(let v): events = v
        case .sessions(let v): sessions = v
        case .entries(let v): entries = v
        case .catalog(let v): catalog = v
        }
      }
      return stateComputer.snapshot(
        events: events, sessions: sessions, entries: entries, catalogItemsById: catalog)
    }
  }
  private func journalInputs() -> [ModelFlow<JournalInput>] {
    [
      mapJournalFlow(journalDao.observeReadingEvents()) { .events($0.compactMap { $0.toDomainOrNull() }) },
      mapJournalFlow(journalDao.observeReadingSessions()) { .sessions($0.compactMap { $0.toDomainOrNull() }) },
      mapJournalFlow(journalDao.observeJournalEntries()) { .entries($0.compactMap { $0.toDomainOrNull() }) },
    ]
  }
  public func observeWriteState() -> ModelFlow<JournalSnapshot> {
    mapJournalFlow(combineJournalFlows(journalInputs())) { values in
      var result = JournalSnapshot()
      for value in values {
        switch value {
        case .events(let v):
          result.events = v.sorted { $0.occurredAtEpochMillis > $1.occurredAtEpochMillis }
        case .sessions(let v):
          result.sessions = v.sorted { $0.endedAtEpochMillis > $1.endedAtEpochMillis }
        case .entries(let v):
          result.entries = v.sorted { $0.updatedAtEpochMillis > $1.updatedAtEpochMillis }
        case .catalog: break
        }
      }
      return result
    }
  }
  public func recordReaderProgress(input: JournalProgressInput) async throws {
    try await journalDao.updateReadingEvents(itemId: input.item.id) { rows in
      let events = rows.compactMap { $0.toDomainOrNull() }
      let latestTime = events.map(\.occurredAtEpochMillis).max()
      let latest = events.first { $0.occurredAtEpochMillis == latestTime }
      // A delayed page from before the finish is not a deliberate return to an earlier page.
      if latest?.eventType == .FINISHED, let latestTime, input.occurredAtEpochMillis < latestTime {
        return nil
      }
      let next = takeBackVisitFinish(
        input: input, latestEvent: latest, hasEarlierEvents: events.count > 1)
        ?? buildJournalEvent(input: input, latestEvent: latest)
      return next?.toEntity()
    }
  }
  public func recordReadingSession(input: JournalReadingSessionInput) async throws {
    guard let session = buildJournalReadingSession(input) else { return }
    try await journalDao.insertReadingSession(session: session.toEntity())
  }
  public func saveJournalEntry(item: ReadableItem, rating: Int?, reviewText: String) async throws {
    try await saveEntry(itemId: item.id, reviewText: reviewText) { now, review in
      item.toJournalEntry(
        rating: rating, reviewText: review,
        reviewedAtEpochMillis: nonblank(review) == nil ? nil : now, updatedAtEpochMillis: now)
    }
  }
  public func saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) async throws
  {
    try await saveEntry(itemId: item.itemId, reviewText: reviewText) { now, review in
      item.toJournalEntry(
        rating: rating, reviewText: review,
        reviewedAtEpochMillis: nonblank(review) == nil ? nil : now, updatedAtEpochMillis: now)
    }
  }
  private func saveEntry(
    itemId: String, reviewText: String, make: @escaping @Sendable (Int64, String) -> ItemJournalEntry
  ) async throws {
    let review = trimmed(reviewText)
    try await journalDao.updateJournalEntry(itemId: itemId) { [nowEpochMillis] row in
      let existing = row?.toDomainOrNull()
      var entry = make(nowEpochMillis(), review)
      entry.remoteEntryId = existing?.remoteEntryId
      entry.remoteReviewNoteId = existing?.remoteReviewNoteId
      entry.remoteUpdatedAtEpochMillis = existing?.remoteUpdatedAtEpochMillis
      entry.syncState = entry.sourceType.profile.localJournalWriteSyncState
      return entry.toEntity()
    }
  }
  public func deleteItemJournal(itemId: String) async throws {
    do {
      try await journalDao.deleteItemJournal(itemId: itemId)
    } catch {
      if !Task.isCancelled && !isCancellation(error) {
        await JournalDeletion.completion?(itemId, false)
      }
      throw error
    }
    journalWrites.didDelete(itemId: itemId)
    if !Task.isCancelled { await JournalDeletion.completion?(itemId, true) }
  }
  public func takeBackFinishesSince(itemId: String, sinceEpochMillis: Int64) async throws {
    _ = try await journalDao.deleteFinishedReadingEventsForItemSince(
      itemId: itemId, sinceEpochMillis: sinceEpochMillis)
  }
  public func getReadingSessionsForItem(itemId: String) async throws -> [JournalReadingSession] {
    try await journalDao.getReadingSessionsForItem(itemId: itemId).compactMap { $0.toDomainOrNull() }
  }
  public func replaceCleanSourceJournalCache(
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
    try await journalDao.replaceCleanSourceJournalCache(
      sourceType: sourceType.rawValue,
      events: events.map { $0.copy { $0.syncState = .CLEAN }.toEntity() },
      entries: entries.map { $0.copy { $0.syncState = .CLEAN }.toEntity() },
      sessions: sessions.map { $0.copy { $0.syncState = .CLEAN }.toEntity() },
      preserveReviewFieldsWhenIncomingBlank: preserveReviewFieldsWhenIncomingBlank,
      preserveRatingWhenIncomingBlank: preserveRatingWhenIncomingBlank,
      preserveReadingEventsWhenIncomingIncomplete: preserveReadingEventsWhenIncomingIncomplete,
      preserveReadingSessionsWhenIncomingIncomplete: preserveReadingSessionsWhenIncomingIncomplete,
      readingEventReplacementItemIds: readingEventReplacementItemIds,
      readingSessionReplacementItemIds: readingSessionReplacementItemIds,
      journalEntryReplacementItemIds: journalEntryReplacementItemIds,
      preserveRatingOnlyEntriesWhenIncomingMissing: preserveRatingOnlyEntriesWhenIncomingMissing,
      ratingOnlyPreservationExcludedItemIds: ratingOnlyPreservationExcludedItemIds
    )
  }
  public func getDirtyJournalEntriesForSource(sourceType: SourceType) async throws
    -> [ItemJournalEntry]
  {
    try await journalDao.getDirtyJournalEntriesForSource(sourceType: sourceType.rawValue).compactMap {
      $0.toDomainOrNull()
    }
  }
  public func getCleanJournalEntriesForSource(sourceType: SourceType) async throws
    -> [ItemJournalEntry]
  {
    try await journalDao.getCleanJournalEntriesForSource(sourceType: sourceType.rawValue).compactMap {
      $0.toDomainOrNull()
    }
  }
  public func getJournalItemIdsForSource(sourceType: SourceType) async throws -> ModelStringSet {
    ModelStringSet(try await journalDao.getJournalItemIdsForSource(sourceType: sourceType.rawValue))
  }
  public func getDirtyReadingSessionsForSource(sourceType: SourceType) async throws
    -> [JournalReadingSession]
  {
    try await journalDao.getDirtyReadingSessionsForSource(sourceType: sourceType.rawValue).compactMap {
      $0.toDomainOrNull()
    }
  }
  public func settleJournalEntry(
    uploaded: ItemJournalEntry, syncState: SyncState, note: JournalReviewNoteUpdate
  ) async throws {
    try await journalDao.settleJournalEntry(
      uploaded: uploaded.toEntity(), syncState: syncState.rawValue, note: note)
  }
  public func markJournalEntrySyncState(itemId: String, syncState: SyncState) async throws {
    _ = try await journalDao.updateJournalEntrySyncState(
      itemId: itemId, syncState: syncState.rawValue)
  }
  public func updateJournalEntryRemoteReviewNoteId(itemId: String, remoteReviewNoteId: String?)
    async throws
  {
    _ = try await journalDao.updateJournalEntryRemoteReviewNoteId(
      itemId: itemId, remoteReviewNoteId: remoteReviewNoteId)
  }
  public func markReadingSessionSyncState(sessionId: String, syncState: SyncState) async throws {
    _ = try await journalDao.updateReadingSessionSyncState(
      sessionId: sessionId, syncState: syncState.rawValue)
  }
}
private enum JournalInput: Sendable {
  case events([JournalReadingEvent])
  case sessions([JournalReadingSession])
  case entries([ItemJournalEntry])
  case catalog(ModelStringMap<ReadableItem>)
}
func mapJournalFlow<S: AsyncSequence & Sendable, R: Sendable>(
  _ source: S, _ transform: @escaping @Sendable (S.Element) -> R
) -> ModelFlow<R> where S.Element: Sendable {
  ModelFlow {
    AsyncThrowingStream { continuation in
      let task = Task { @concurrent in
        do {
          for try await value in source {
            try Task.checkCancellation()
            continuation.yield(transform(value))
          }
          continuation.finish()
        } catch { continuation.finish(throwing: error) }
      }
      continuation.onTermination = { _ in task.cancel() }
    }
  }
}
func combineJournalFlows<T: Sendable>(_ sources: [ModelFlow<T>]) -> ModelFlow<[T]> {
  ModelFlow {
    AsyncThrowingStream { output in
      let task = Task { @concurrent in
        do {
          // A single consumer orders all updates and publishes outside application locks.
          let updates = AsyncThrowingStream<(Int, T), any Error>.makeStream()
          try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
              do {
                try await withThrowingTaskGroup(of: Void.self) { upstream in
                  for (index, source) in sources.enumerated() {
                    upstream.addTask {
                      for try await value in source {
                        try Task.checkCancellation()
                        updates.continuation.yield((index, value))
                      }
                    }
                  }
                  do {
                    while try await upstream.next() != nil {}
                  } catch {
                    // Finish before the group drains: an upstream may be slow to cancel.
                    // Finishing output also cancels the parent through onTermination.
                    output.finish(throwing: error)
                    updates.continuation.finish(throwing: error)
                    upstream.cancelAll()
                    throw error
                  }
                }
                updates.continuation.finish()
              } catch {
                updates.continuation.finish(throwing: error)
                throw error
              }
            }
            var latest = [T?](repeating: nil, count: sources.count)
            for try await (index, value) in updates.stream {
              try Task.checkCancellation()
              latest[index] = value
              if latest.allSatisfy({ $0 != nil }) { output.yield(latest.compactMap { $0 }) }
            }
            try await group.waitForAll()
            try Task.checkCancellation()
          }
          output.finish()
        } catch { output.finish(throwing: error) }
      }
      output.onTermination = { _ in task.cancel() }
    }
  }
}
private func buildJournalReadingSession(_ input: JournalReadingSessionInput)
  -> JournalReadingSession?
{
  let start = min(input.startedAtEpochMillis, input.endedAtEpochMillis)
  let end = max(input.startedAtEpochMillis, input.endedAtEpochMillis)
  guard end > start else { return nil }
  let item = input.item
  return JournalReadingSession(
    id: "local:\(item.id):\(start):\(end)", itemId: item.id, sourceType: item.sourceType,
    libraryId: item.libraryId, itemTitle: item.title, coverUrl: item.coverUrl, itemKind: item.kind,
    format: item.format, mediaType: item.journalMediaType(), startedAtEpochMillis: start,
    endedAtEpochMillis: end, durationMillis: end - start,
    fromPercent: input.fromPercent.map { clamped($0, 0, 1) },
    toPercent: input.toPercent.map { clamped($0, 0, 1) }, fromPage: input.fromPage,
    toPage: input.toPage, pageCount: input.pageCount ?? item.pageCount,
    syncState: input.syncState ?? .CLEAN)
}
func buildJournalEvent(
  input: JournalProgressInput, latestEvent: JournalReadingEvent?, timeZone: TimeZone = .current
) -> JournalReadingEvent? {
  let position = JournalPosition(input)
  let latest = latestEvent.map(JournalPosition.init)
  if var event = latestEvent, event.eventType != .FINISHED,
    localDateKey(event.occurredAtEpochMillis, timeZone: timeZone)
      == localDateKey(input.occurredAtEpochMillis, timeZone: timeZone),
    input.isFinished || position.isMeaningfullyAfter(latest)
  {
    if input.isFinished { event.eventType = .FINISHED }
    event.toPercent = position.percent
    event.toPage = position.page
    event.pageCount = input.pageCount ?? input.item.pageCount
    event.occurredAtEpochMillis = input.occurredAtEpochMillis
    return event
  }
  let again = latestEvent?.eventType == .FINISHED && latest?.isMeaningfullyAfter(position) == true
  let type: JournalReadingEventType
  if input.isFinished && latestEvent?.eventType != .FINISHED {
    type = .FINISHED
  } else if latestEvent == nil {
    type = .STARTED
  } else if again {
    type = position.isStartingOver ? .STARTED : .CONTINUED
  } else if latestEvent?.eventType == .FINISHED {
    return nil
  } else if position.isMeaningfullyAfter(latest) {
    type = .CONTINUED
  } else {
    return nil
  }
  let from = again && type == .STARTED ? position : latest
  let item = input.item
  return JournalReadingEvent(
    id: "\(item.id):\(type.rawValue):\(input.occurredAtEpochMillis)", itemId: item.id,
    sourceType: item.sourceType, libraryId: item.libraryId, itemTitle: item.title,
    coverUrl: item.coverUrl, itemKind: item.kind, format: item.format, eventType: type,
    fromPercent: from?.percent, toPercent: position.percent, fromPage: from?.page,
    toPage: position.page, pageCount: input.pageCount ?? item.pageCount,
    occurredAtEpochMillis: input.occurredAtEpochMillis)
}
func takeBackVisitFinish(
  input: JournalProgressInput, latestEvent: JournalReadingEvent?, hasEarlierEvents: Bool
) -> JournalReadingEvent? {
  guard let visit = input.visitStartedAtEpochMillis, !input.isFinished, var finish = latestEvent,
    finish.eventType == .FINISHED, finish.remoteEventId == nil,
    finish.occurredAtEpochMillis >= visit
  else { return nil }
  let position = JournalPosition(input)
  guard JournalPosition(finish).isMeaningfullyAfter(position) else { return nil }
  finish.eventType = hasEarlierEvents ? .CONTINUED : .STARTED
  finish.toPercent = position.percent
  finish.toPage = position.page
  finish.occurredAtEpochMillis = input.occurredAtEpochMillis
  return finish
}
private struct JournalPosition: Hashable, Sendable {
  let page: Int?
  let percent: Double?
  var isStartingOver: Bool { percent.map { $0 < JournalStartedOverPercent } == true }
  init(_ input: JournalProgressInput) {
    page = input.page
    let count = input.pageCount ?? input.item.pageCount
    let inferred: Double? = input.page.flatMap { page in
      count.flatMap { $0 > 0 ? Double(page) / Double($0) : nil }
    }
    percent = (input.percent ?? inferred).map { clamped($0, 0, 1) }
  }
  init(_ event: JournalReadingEvent) {
    page = event.toPage
    percent = event.toPercent
  }
  func isMeaningfullyAfter(_ previous: Self?) -> Bool {
    guard let previous else { return true }
    if let page, let prior = previous.page, page - prior >= 3 { return true }
    if let percent, let prior = previous.percent { return percent - prior >= 0.02 }
    return false
  }
}
