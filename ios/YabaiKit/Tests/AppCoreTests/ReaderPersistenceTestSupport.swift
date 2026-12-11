import CoreDatabase
import CoreModel
import FeatureReaderComics
import FeatureReaderCore
import Foundation
import GRDB
import Synchronization
import Testing

@testable import AppCore
@testable import CoreCommon

func persistenceItem(
  _ id: String = "comic-1", source: SourceType = .KAVITA, format: FormatType = .CBZ,
  kind: ReadableItemKind = .COMIC
) -> ReadableItem {
  ReadableItem(
    id: id, sourceType: source, libraryId: "library:1", remoteId: id,
    title: "Akira", format: format, kind: kind, pageCount: 10)
}
func persistenceSingle<T>(_ values: [T]) throws -> T {
  try #require(values.count == 1)
  return try #require(values.first)
}
enum PersistenceTestError: Error { case expected, timeout }
func drainReaderScope(_ scope: TaskScope) async throws {
  let deadline = ContinuousClock.now.advanced(by: .seconds(10))
  while scope.trackedTaskCount != 0 {
    if ContinuousClock.now >= deadline { throw PersistenceTestError.timeout }
    try await Task.sleep(for: .milliseconds(1))
  }
}
final class ReaderTestGate: Sendable {
  let opened = CurrentValueFlow(false)
  func open() { opened.set(true) }
  func wait() async throws {
    for try await value in opened {
      try Task.checkCancellation()
      if value { return }
    }
    try Task.checkCancellation()
  }
}
final class ReaderTestStartup: AppStartupTasks {
  let calls = Mutex(0)
  let action = Mutex<@Sendable (Int) async -> Void>({ _ in })
  func initialize() async {
    let count = calls.withLock {
      $0 += 1
      return $0
    }
    await action.withLock { $0 }(count)
  }
}

// Recording wrappers retain Kotlin's call assertions while every operation uses real in-memory GRDB.
final class RecordingReaderProgressDao: ReaderProgressPersistence {
  let dao: ReadingProgressDao
  let getAllCalls = Mutex(0)
  let getByItemIdsCalls = Mutex<[[String]]>([])
  let beforeInsert = Mutex<@Sendable () -> Void>({})
  let beforeRead = Mutex<@Sendable () async throws -> Void>({})
  init(_ database: any DatabaseWriter) { dao = ReadingProgressDao(database: database) }
  func getAll() async throws -> [ReadingProgressEntity] {
    getAllCalls.withLock { $0 += 1 }
    try await beforeRead.withLock { $0 }()
    return try await dao.getAll()
  }
  func getByItemIds(itemIds: [String]) async throws -> [ReadingProgressEntity] {
    getByItemIdsCalls.withLock { $0.append(itemIds) }
    try await beforeRead.withLock { $0 }()
    return try await dao.getByItemIds(itemIds: itemIds)
  }
  func insertOrReplace(entity: ReadingProgressEntity) async throws {
    beforeInsert.withLock { $0 }()
    try await dao.insertOrReplace(entity: entity)
  }
  func deleteByItemId(itemId: String) async throws { try await dao.deleteByItemId(itemId: itemId) }
}
final class RecordingReaderSessionDao: ReaderSessionPersistence {
  let dao: ReaderSessionStateDao
  let getAllCalls = Mutex(0)
  let getByItemIdsCalls = Mutex<[[String]]>([])
  let insertCalls = Mutex<[ReaderSessionStateEntity]>([])
  init(_ database: any DatabaseWriter) { dao = ReaderSessionStateDao(database: database) }
  func getAll() async throws -> [ReaderSessionStateEntity] {
    getAllCalls.withLock { $0 += 1 }
    return try await dao.getAll()
  }
  func getByItemIds(itemIds: [String]) async throws -> [ReaderSessionStateEntity] {
    getByItemIdsCalls.withLock { $0.append(itemIds) }
    return try await dao.getByItemIds(itemIds: itemIds)
  }
  func insertOrReplace(entity: ReaderSessionStateEntity) async throws {
    insertCalls.withLock { $0.append(entity) }
    try await dao.insertOrReplace(entity: entity)
  }
  func deleteByItemId(itemId: String) async throws { try await dao.deleteByItemId(itemId: itemId) }
}
struct ReaderPersistenceHarness: Sendable {
  let progress: RecordingReaderProgressDao
  let sessions: RecordingReaderSessionDao
  let scope = TaskScope()
  let startup = ReaderTestStartup()
  let store: RoomReaderSessionStore
  init() throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    progress = RecordingReaderProgressDao(database)
    sessions = RecordingReaderSessionDao(database)
    store = RoomReaderSessionStore(
      readingProgressDao: progress, readerSessionStateDao: sessions,
      appStartupTasks: startup, writeScope: scope, clock: { 1234 })
  }
  func drain() async throws { try await drainReaderScope(scope) }
}
final class RecordingJournalEvents: JournalEventRecorder {
  let inputs = Mutex<[JournalProgressInput]>([])
  func recordReaderProgress(input: JournalProgressInput) async throws {
    inputs.withLock { $0.append(input) }
  }
}
final class RecordingReadingSessions: JournalReadingSessionRecorder {
  let inputs = Mutex<[JournalReadingSessionInput]>([])
  func recordReadingSession(input: JournalReadingSessionInput) async throws {
    inputs.withLock { $0.append(input) }
  }
}
final class RecordingComicProgress: ComicReaderProgressStore {
  let isHydratedFlow = CurrentValueFlow(true)
  let savedPagesFlow: CurrentValueFlow<ModelStringMap<Int>>
  let flushes = Mutex(0)
  let requests = Mutex(0)
  init(item: ReadableItem, page: Int?) {
    savedPagesFlow = CurrentValueFlow(page.map { [item.id: $0] } ?? [:])
  }
  func loadPage(item: ReadableItem) -> Int? { savedPagesFlow.value[item.id] }
  func savePage(item: ReadableItem, pageIndex: Int, pageCount: Int, isFinished: Bool) {
    savedPagesFlow.update { $0[item.id] = min(max(pageIndex, 0), max(pageCount - 1, 0)) }
  }
  func flushPendingWrites() async throws { flushes.withLock { $0 += 1 } }
  func requestFlushPendingWrites() { requests.withLock { $0 += 1 } }
}
