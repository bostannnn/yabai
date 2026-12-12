import CoreCommon
import CoreDatabase
import CoreModel
import FeatureReaderComics
import Foundation
import Synchronization

/// The exact persistence operations used by the local store; the app passes its existing GRDB DAO.
public protocol LocalDocumentDao: Sendable {
  func getAll() async throws -> [ImportedComicArchiveEntity]
  func insertOrReplace(entity: ImportedComicArchiveEntity) async throws
  func deleteByItemId(itemId: String) async throws
}
extension ImportedComicArchiveDao: LocalDocumentDao {}

struct NoLocalStartupTasks: AppStartupTasks { func initialize() async {} }
final class LocalDocumentStore: Sendable {
  private let appStartupTasks: any AppStartupTasks
  private let importedComicArchiveDao: any LocalDocumentDao
  private let persistedCoverUriResolver: @Sendable (String, String?) -> String?
  private let documentUriResolver: @Sendable (String) -> String
  private let documentUriStorageResolver: @Sendable (String) -> String?
  private let recordsById = Mutex(ModelStringMap<LocalDocumentRecord>())
  let isHydratedFlow = CurrentValueFlow(false)
  let importedItemsFlow = CurrentValueFlow<[ReadableItem]>([])

  init(appStartupTasks: any AppStartupTasks = NoLocalStartupTasks(),
    importedComicArchiveDao: any LocalDocumentDao,
    persistedCoverUriResolver: @escaping @Sendable (String, String?) -> String? = { _, _ in nil },
    documentUriResolver: @escaping @Sendable (String) -> String = { $0 },
    documentUriStorageResolver: @escaping @Sendable (String) -> String? = { _ in nil }) {
    self.appStartupTasks = appStartupTasks; self.importedComicArchiveDao = importedComicArchiveDao
    self.persistedCoverUriResolver = persistedCoverUriResolver; self.documentUriResolver = documentUriResolver
    self.documentUriStorageResolver = documentUriStorageResolver
  }
  @concurrent func hydrate() async throws -> [LocalDocumentRecord] {
    try await appStartupTasks.initialize()
    let persisted = try await importedComicArchiveDao.getAll().map { entity in
      try entityToRecord(entity, coverUri: persistedCoverUriResolver(entity.itemId, entity.coverFileName),
        documentUriResolver: documentUriResolver)
    }.filter { $0.isSupportedLocalFormat() }
    try Task.checkCancellation()
    publishRecords { existing in
      var merged = ModelStringMap(persisted.map { ($0.id, $0) })
      for record in existing.values { merged[record.id] = record }
      return merged.values
    }
    isHydratedFlow.set(true)
    return persisted
  }
  func getImportedItems() -> [ReadableItem] { recordsById.withLock { $0.values.map(recordToReadableItem) } }
  func findRecord(itemId: String) -> LocalDocumentRecord? { recordsById.withLock { $0[itemId] } }
  func upsert(record: LocalDocumentRecord) async throws {
    try await appStartupTasks.initialize()
    try await importedComicArchiveDao.insertOrReplace(entity: record.toEntity(documentUri: documentUriStorageResolver(record.uri)))
    try Task.checkCancellation()
    publishRecords { $0.values.filter { !textEquals($0.id, record.id) } + [record] }
  }
  func remove(itemId: String) async throws -> LocalDocumentRecord? {
    guard let record = findRecord(itemId: itemId) else { return nil }
    try await appStartupTasks.initialize()
    try await importedComicArchiveDao.deleteByItemId(itemId: itemId)
    try Task.checkCancellation()
    publishRecords { $0.values.filter { !textEquals($0.id, itemId) } }
    return record
  }
  private func publishRecords(_ update: (ModelStringMap<LocalDocumentRecord>) -> [LocalDocumentRecord]) {
    // CurrentValueFlow's termination callback never waits on this lock. Serialize map + flow publication
    // together, so concurrent hydrate/import cannot publish an older snapshot after a newer one.
    recordsById.withLock { records in
      let sorted = update(records).sorted {
        textLess(rootLower(nonblank($0.title) ?? $0.displayName), rootLower(nonblank($1.title) ?? $1.displayName))
      }
      records = ModelStringMap(sorted.map { ($0.id, $0) })
      importedItemsFlow.set(sorted.map(recordToReadableItem))
    }
  }
}

func resolvedLocalDocumentUri(_ stored: String, importsDirectory: URL) -> String {
  guard isBareLocalDocumentName(stored) else { return stored }
  return importsDirectory.appendingPathComponent(stored).absoluteString
}
func isBareLocalDocumentName(_ value: String) -> Bool {
  !value.isEmpty && !textEquals(value, ".") && !textEquals(value, "..")
    && !value.utf16.contains(47)
}
