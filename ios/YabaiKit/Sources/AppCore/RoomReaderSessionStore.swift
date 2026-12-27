import CoreCommon
import CoreDatabase
import CoreModel
import DataRepository
import FeatureReaderCore
import Foundation
import Synchronization

// Room's interfaces are concrete structs on Swift. These narrow seams keep the same DAO calls
// testable, including reads paused while local edits arrive; production uses the existing GRDB DAOs.
public protocol ReaderProgressPersistence: Sendable {
  func getAll() async throws -> [ReadingProgressEntity]
  func getByItemIds(itemIds: [String]) async throws -> [ReadingProgressEntity]
  func insertOrReplace(entity: ReadingProgressEntity) async throws
  func deleteByItemId(itemId: String) async throws
}
public protocol ReaderSessionPersistence: Sendable {
  func getAll() async throws -> [ReaderSessionStateEntity]
  func getByItemIds(itemIds: [String]) async throws -> [ReaderSessionStateEntity]
  func insertOrReplace(entity: ReaderSessionStateEntity) async throws
  func deleteByItemId(itemId: String) async throws
}
extension ReadingProgressDao: ReaderProgressPersistence {}
extension ReaderSessionStateDao: ReaderSessionPersistence {}

public final class RoomReaderSessionStore: ReaderSessionStore, ReaderSessionHydrator,
  StartupReaderSessionCacheSeeder
{
  private let readingProgressDao: any ReaderProgressPersistence
  private let readerSessionStateDao: any ReaderSessionPersistence
  private let appStartupTasks: any AppStartupTasks
  private let writeScope: TaskScope
  private let clock: @Sendable () -> Int64
  private let recovery = ReaderWriteRecovery()
  package var writeFailure: CurrentValueFlow<UUID?> { recovery.notice }
  private let hydrationMutex = AsyncMutex()
  private struct Tombstones {
    var items = ModelStringSet()
    // Clearing just the position must survive a late hydration read without
    // blocking new reader saves or dropping the book's session preferences.
    var progress = ModelStringSet()
    // A settled unread reset can leave the same nil row a pull started with.
    // Only pulls already in flight need to remember that clear.
    var clearedByPull: [UUID: ModelStringSet] = [:]

    mutating func recordClear(_ itemId: String) {
      for id in Array(clearedByPull.keys) { clearedByPull[id]?.insert(itemId) }
    }
  }
  private let stateMonitor = Mutex(Tombstones())
  private struct PendingWrite: Sendable {
    let id: UUID
    let completed: CurrentValueFlow<Bool>
  }
  private let pendingWriteJobs = Mutex<[PendingWrite]>([])
  public let isHydratedFlow = CurrentValueFlow(false)
  public let progressByItemIdFlow = CurrentValueFlow(ModelStringMap<ReaderProgressSnapshot>())
  public let sessionByItemIdFlow = CurrentValueFlow(ModelStringMap<ReaderSessionSnapshot>())

  public init(
    readingProgressDao: any ReaderProgressPersistence,
    readerSessionStateDao: any ReaderSessionPersistence,
    appStartupTasks: (any AppStartupTasks)? = nil, writeScope: TaskScope,
    clock: @escaping @Sendable () -> Int64 = { currentEpochMillis() }
  ) {
    self.readingProgressDao = readingProgressDao
    self.readerSessionStateDao = readerSessionStateDao
    self.appStartupTasks = appStartupTasks ?? EmptyReaderStartupTasks()
    self.writeScope = writeScope
    self.clock = clock
  }

  public func hydrate() async throws {
    try Task.checkCancellation()
    if isHydratedFlow.value { return }
    try await hydrationMutex.withLock {
      if self.isHydratedFlow.value { return }
      try await self.appStartupTasks.initialize()
      try Task.checkCancellation()
      let progress = try await self.readingProgressDao.getAll().map { $0.toSnapshot() }
      let sessions = try await self.readerSessionStateDao.getAll().map { $0.toSnapshot() }
      try Task.checkCancellation()
      self.mergePersistedReaderState(persistedProgress: progress, persistedSessions: sessions)
      self.isHydratedFlow.set(true)
    }
  }

  public func seedForStartupItemIds(itemIds: [String]) async throws {
    try Task.checkCancellation()
    let requested = Array(ModelStringSet(itemIds))
    if requested.isEmpty { return }
    let progress = try await runSuspendCatching {
      var result: [ReaderProgressSnapshot] = []
      for start in stride(from: 0, to: requested.count, by: SQLITE_BIND_SAFE_CHUNK_SIZE) {
        try Task.checkCancellation()
        let chunk = Array(
          requested[start..<min(start + SQLITE_BIND_SAFE_CHUNK_SIZE, requested.count)])
        result += try await readingProgressDao.getByItemIds(itemIds: chunk).map { $0.toSnapshot() }
      }
      return result
    }
    try Task.checkCancellation()
    let sessions = try await runSuspendCatching {
      var result: [ReaderSessionSnapshot] = []
      for start in stride(from: 0, to: requested.count, by: SQLITE_BIND_SAFE_CHUNK_SIZE) {
        try Task.checkCancellation()
        let chunk = Array(
          requested[start..<min(start + SQLITE_BIND_SAFE_CHUNK_SIZE, requested.count)])
        result += try await readerSessionStateDao.getByItemIds(itemIds: chunk).map {
          $0.toSnapshot()
        }
      }
      return result
    }
    try Task.checkCancellation()
    mergePersistedReaderState(
      persistedProgress: (try? progress.get()) ?? [], persistedSessions: (try? sessions.get()) ?? []
    )
  }

  public func getProgress(item: ReadableItem) -> ReaderProgressSnapshot? {
    progressByItemIdFlow.value[item.id]
  }
  public func getSession(item: ReadableItem) -> ReaderSessionSnapshot? {
    sessionByItemIdFlow.value[item.id]
  }

  public func saveProgress(
    item: ReadableItem, locator: ReaderLocator, isFinished: Bool, isExplicitUnreadReset: Bool,
    syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64
  ) {
    let snapshot = ReaderProgressSnapshot(
      itemId: item.id, locatorType: locator.locatorType, page: locator.page, cfi: locator.cfi,
      percent: locator.percent, isFinished: isFinished,
      isExplicitUnreadReset: isExplicitUnreadReset,
      syncState: syncState, updatedAtEpochMillis: updatedAtEpochMillis)
    let accepted = stateMonitor.withLock { tombstones in
      guard !tombstones.items.contains(item.id) else { return false }
      tombstones.progress.remove(item.id)
      progressByItemIdFlow.update { $0[item.id] = snapshot }
      return true
    }
    guard accepted else { return }
    enqueue(.progress, itemId: item.id)
    if let pageCount { updateSession(item: item, pageCount: pageCount) }
  }

  func beginProgressPull(_ id: UUID) -> ModelStringMap<ReaderProgressSnapshot> {
    stateMonitor.withLock { tombstones in
      tombstones.clearedByPull[id] = []
      return progressByItemIdFlow.value
    }
  }

  func endProgressPull(_ id: UUID) {
    stateMonitor.withLock { $0.clearedByPull[id] = nil }
  }

  /// A pull can start with no local row. Check even that case under the same lock
  /// as reader saves, and enqueue only an accepted remote write.
  func applyPulledProgress(
    pullID: UUID, itemId: String, expected: ReaderProgressSnapshot?, replacement: ReaderProgressSnapshot?,
    pageCount: Int?
  ) {
    let accepted = stateMonitor.withLock { tombstones in
      guard tombstones.clearedByPull[pullID]?.contains(itemId) == false,
        !tombstones.items.contains(itemId), progressByItemIdFlow.value[itemId] == expected else {
        return false
      }
      if replacement == nil {
        tombstones.recordClear(itemId)
        tombstones.progress.insert(itemId)
      } else { tombstones.progress.remove(itemId) }
      progressByItemIdFlow.update { $0[itemId] = replacement }
      return true
    }
    guard accepted else { return }
    enqueue(.progress, itemId: itemId)
    if let pageCount { updateSession(itemId: itemId, pageCount: pageCount) }
  }

  public func replaceProgressIfCurrent(
    expected: ReaderProgressSnapshot, replacement: ReaderProgressSnapshot?
  ) async throws -> Bool {
    try Task.checkCancellation()
    let matched = stateMonitor.withLock { tombstones in
      guard progressByItemIdFlow.value[expected.itemId] == expected else { return false }
      if replacement == nil {
        tombstones.recordClear(expected.itemId)
        tombstones.progress.insert(expected.itemId)
      }
      progressByItemIdFlow.update { $0[expected.itemId] = replacement }
      return true
    }
    guard matched else { return false }
    try await write(.progress, itemId: expected.itemId)
    return true
  }

  public func flushPendingWrites() async throws {
    while true {
      try Task.checkCancellation()
      let jobs = pendingWriteJobs.withLock { $0 }
      if jobs.isEmpty { break }
      for job in jobs {
        // Job.join waits for completion, not its result. The stream also lets cancellation of
        // the joining caller interrupt the wait without cancelling application-owned writes.
        for try await completed in job.completed {
          try Task.checkCancellation()
          if completed { break }
        }
        try Task.checkCancellation()
      }
    }
    try await recovery.retryFailed { table, id in
      try await write(table, itemId: id, retry: true)
    }
  }
  public func requestFlushPendingWrites() {
    writeScope.launch { [self] in try await flushPendingWrites() }
  }

  public func updateSession(itemId: String, pageCount: Int?, preferences: ModelStringMap<String>) {
    let accepted = stateMonitor.withLock { tombstones in
      guard !tombstones.items.contains(itemId) else { return false }
      var next = sessionByItemIdFlow.value[itemId] ?? ReaderSessionSnapshot(itemId: itemId)
      next.pageCount = pageCount ?? next.pageCount
      for (key, value) in preferences { next.preferences[key] = value }
      sessionByItemIdFlow.update { $0[itemId] = next }
      return true
    }
    guard accepted else { return }
    enqueue(.session, itemId: itemId)
  }
  public func replaceSession(itemId: String, replacement: ReaderSessionSnapshot?) {
    let accepted = stateMonitor.withLock { tombstones in
      guard !tombstones.items.contains(itemId) else { return false }
      sessionByItemIdFlow.update { $0[itemId] = replacement }
      return true
    }
    guard accepted else { return }
    enqueue(.session, itemId: itemId)
  }
  public func clearProgress(itemId: String) {
    stateMonitor.withLock { tombstones in
      tombstones.recordClear(itemId)
      tombstones.progress.insert(itemId)
      progressByItemIdFlow.update { $0[itemId] = nil }
    }
    enqueue(.progress, itemId: itemId)
  }
  public func clearItem(itemId: String) {
    stateMonitor.withLock { tombstones in
      tombstones.recordClear(itemId)
      tombstones.items.insert(itemId)
      progressByItemIdFlow.update { $0[itemId] = nil }
      sessionByItemIdFlow.update { $0[itemId] = nil }
    }
    enqueue(.progress, itemId: itemId)
    enqueue(.session, itemId: itemId)
  }
  public func restoreItem(itemId: String) { stateMonitor.withLock { $0.items.remove(itemId) } }

  private func write(_ table: ReaderWriteRecovery.Table, itemId: String, retry: Bool = false) async throws {
    try await recovery.write(table, id: itemId, startup: appStartupTasks, retry: retry) { [self] in
      switch table {
      case .progress: try await persistLatestProgress(itemId: itemId)
      case .session: try await persistLatestSession(itemId: itemId)
      }
    }
  }

  private func enqueue(_ table: ReaderWriteRecovery.Table, itemId: String) {
    let job = PendingWrite(id: UUID(), completed: CurrentValueFlow(false))
    pendingWriteJobs.withLock { $0.append(job) }
    writeScope.launch { [self] in
      defer {
        pendingWriteJobs.withLock { $0.removeAll { $0.id == job.id } }
        job.completed.set(true)
      }
      try Task.checkCancellation()
      try await write(table, itemId: itemId)
    }
  }
  private func persistLatestProgress(itemId: String) async throws {
    let latest = stateMonitor.withLock { _ in progressByItemIdFlow.value[itemId] }
    if let latest {
      try await readingProgressDao.insertOrReplace(entity: latest.toEntity())
    } else {
      try await readingProgressDao.deleteByItemId(itemId: itemId)
    }
  }
  private func persistLatestSession(itemId: String) async throws {
    let latest = stateMonitor.withLock { _ in sessionByItemIdFlow.value[itemId] }
    if let latest {
      try await readerSessionStateDao.insertOrReplace(entity: latest.toEntity(clock: clock))
    } else {
      try await readerSessionStateDao.deleteByItemId(itemId: itemId)
    }
  }
  private func mergePersistedReaderState(
    persistedProgress: [ReaderProgressSnapshot], persistedSessions: [ReaderSessionSnapshot]
  ) {
    stateMonitor.withLock { tombstones in
      progressByItemIdFlow.update { existing in
        var merged = ModelStringMap(
          persistedProgress.filter {
            !tombstones.items.contains($0.itemId) && !tombstones.progress.contains($0.itemId)
          }.map { ($0.itemId, $0) })
        for (key, value) in existing { merged[key] = value }
        existing = merged
      }
      sessionByItemIdFlow.update { existing in
        var merged = ModelStringMap(
          persistedSessions.filter { !tombstones.items.contains($0.itemId) }.map { ($0.itemId, $0) })
        for (key, value) in existing { merged[key] = value }
        existing = merged
      }
    }
  }
}
private struct EmptyReaderStartupTasks: AppStartupTasks { func initialize() async {} }
private let SQLITE_BIND_SAFE_CHUNK_SIZE = 900
