import CoreCommon
import CoreModel
import FeatureJournal
import FeatureReaderComics
import FeatureReaderCore

public final class JournalRecordingReaderSessionStore: ReaderSessionStore {
  private let delegate: any ReaderSessionStore
  private let journalEventRecorder: any JournalEventRecorder
  private let visitStartedAt: @Sendable (String) -> Int64?
  private let scope: TaskScope
  private let journalWrites: JournalWriteQueue
  public init(
    delegate: any ReaderSessionStore, journalEventRecorder: any JournalEventRecorder,
    visitStartedAt: @escaping @Sendable (String) -> Int64? = { _ in nil }, scope: TaskScope
  ) {
    self.delegate = delegate
    self.journalEventRecorder = journalEventRecorder
    self.visitStartedAt = visitStartedAt
    self.scope = scope
    journalWrites = (journalEventRecorder as? any OrderedJournalRecorder)?.journalWrites ?? JournalWriteQueue()
  }
  public var isHydratedFlow: CurrentValueFlow<Bool> { delegate.isHydratedFlow }
  public var progressByItemIdFlow: CurrentValueFlow<ModelStringMap<ReaderProgressSnapshot>> {
    delegate.progressByItemIdFlow
  }
  public var sessionByItemIdFlow: CurrentValueFlow<ModelStringMap<ReaderSessionSnapshot>> {
    delegate.sessionByItemIdFlow
  }
  public func saveProgress(
    item: ReadableItem, locator: ReaderLocator, isFinished: Bool,
    isExplicitUnreadReset: Bool, syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64
  ) {
    delegate.saveProgress(
      item: item, locator: locator, isFinished: isFinished,
      isExplicitUnreadReset: isExplicitUnreadReset, syncState: syncState, pageCount: pageCount,
      updatedAtEpochMillis: updatedAtEpochMillis)
    let visit = visitStartedAt(item.id)
    journalWrites.enqueue(itemId: item.id, launch: scope.launch) { [journalEventRecorder] in
      try await journalEventRecorder.recordReaderProgress(
        input: JournalProgressInput(
          item: item, page: locator.toJournalPage(), percent: locator.percent,
          pageCount: pageCount ?? item.pageCount, isFinished: isFinished,
          occurredAtEpochMillis: updatedAtEpochMillis, visitStartedAtEpochMillis: visit))
    }
  }
  public func getProgress(item: ReadableItem) -> ReaderProgressSnapshot? {
    delegate.getProgress(item: item)
  }
  public func replaceProgressIfCurrent(
    expected: ReaderProgressSnapshot, replacement: ReaderProgressSnapshot?
  ) async throws -> Bool {
    try await delegate.replaceProgressIfCurrent(expected: expected, replacement: replacement)
  }
  public func flushPendingWrites() async throws { try await delegate.flushPendingWrites() }
  public func requestFlushPendingWrites() { delegate.requestFlushPendingWrites() }
  public func getSession(item: ReadableItem) -> ReaderSessionSnapshot? {
    delegate.getSession(item: item)
  }
  public func updateSession(itemId: String, pageCount: Int?, preferences: ModelStringMap<String>) {
    delegate.updateSession(itemId: itemId, pageCount: pageCount, preferences: preferences)
  }
  public func replaceSession(itemId: String, replacement: ReaderSessionSnapshot?) {
    delegate.replaceSession(itemId: itemId, replacement: replacement)
  }
  public func clearProgress(itemId: String) { delegate.clearProgress(itemId: itemId) }
  public func clearItem(itemId: String) { delegate.clearItem(itemId: itemId) }
  public func restoreItem(itemId: String) { delegate.restoreItem(itemId: itemId) }
}

public final class JournalRecordingComicReaderProgressStore: ComicReaderProgressStore {
  private let delegate: any ComicReaderProgressStore
  private let journalEventRecorder: any JournalEventRecorder
  private let visitStartedAt: @Sendable (String) -> Int64?
  private let scope: TaskScope
  private let journalWrites: JournalWriteQueue
  private let clock: @Sendable () -> Int64
  public init(
    delegate: any ComicReaderProgressStore, journalEventRecorder: any JournalEventRecorder,
    visitStartedAt: @escaping @Sendable (String) -> Int64? = { _ in nil }, scope: TaskScope,
    clock: @escaping @Sendable () -> Int64 = { currentEpochMillis() }
  ) {
    self.delegate = delegate
    self.journalEventRecorder = journalEventRecorder
    self.visitStartedAt = visitStartedAt
    self.scope = scope
    journalWrites = (journalEventRecorder as? any OrderedJournalRecorder)?.journalWrites ?? JournalWriteQueue()
    self.clock = clock
  }
  public var isHydratedFlow: CurrentValueFlow<Bool> { delegate.isHydratedFlow }
  public var savedPagesFlow: CurrentValueFlow<ModelStringMap<Int>> { delegate.savedPagesFlow }
  public func isFinished(item: ReadableItem) -> Bool { delegate.isFinished(item: item) }
  public func loadPage(item: ReadableItem) -> Int? { delegate.loadPage(item: item) }
  public func flushPendingWrites() async throws { try await delegate.flushPendingWrites() }
  public func requestFlushPendingWrites() { delegate.requestFlushPendingWrites() }
  public func savePage(item: ReadableItem, pageIndex: Int, pageCount: Int, isFinished: Bool) {
    let safeCount = max(pageCount, 0)
    let safeIndex = safeCount > 0 ? min(max(pageIndex, 0), safeCount - 1) : nil
    let previous = delegate.loadPage(item: item)
    let wasFinished = delegate.isFinished(item: item)
    delegate.savePage(
      item: item, pageIndex: pageIndex, pageCount: pageCount, isFinished: isFinished)
    let finishedNow = isFinished && !wasFinished && delegate.isFinished(item: item)
    let moved = previous != nil && previous != safeIndex
    guard let safeIndex, moved || finishedNow else { return }
    let displayPage = safeIndex + 1
    let visit = visitStartedAt(item.id)
    let occurredAt = clock()
    journalWrites.enqueue(itemId: item.id, launch: scope.launch) { [journalEventRecorder] in
      try await journalEventRecorder.recordReaderProgress(
        input: JournalProgressInput(
          item: item, page: displayPage, percent: Double(displayPage) / Double(safeCount),
          pageCount: safeCount, isFinished: isFinished, occurredAtEpochMillis: occurredAt,
          visitStartedAtEpochMillis: visit))
    }
  }
}
extension ReaderLocator {
  fileprivate func toJournalPage() -> Int? {
    // Kotlin's Int addition wraps, including the extreme representable page value.
    locatorType == .PAGE ? page.map { Int(Int32(truncatingIfNeeded: $0) &+ 1) } : page
  }
}
