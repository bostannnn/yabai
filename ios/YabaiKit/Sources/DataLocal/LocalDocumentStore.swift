import CoreCommon
import CoreDatabase
import CoreModel
import FeatureReaderComics
import Foundation
import Synchronization
import os

/// The exact persistence operations used by the local store; the app passes its existing GRDB DAO.
public protocol LocalDocumentDao: Sendable {
  func getAll() async throws -> [ImportedComicArchiveEntity]
  func getByItemId(itemId: String) async throws -> ImportedComicArchiveEntity?
  func insertOrReplace(entity: ImportedComicArchiveEntity) async throws
  func deleteByItemId(itemId: String) async throws
}
extension ImportedComicArchiveDao: LocalDocumentDao {}
extension LocalDocumentDao {
  // The GRDB DAO supplies its indexed lookup. Other stores can use their existing snapshot.
  public func getByItemId(itemId: String) async throws -> ImportedComicArchiveEntity? {
    try await getAll().first { textEquals($0.itemId, itemId) }
  }
}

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
    let persisted = try await importedComicArchiveDao.getAll().compactMap { entity -> LocalDocumentRecord? in
      try Task.checkCancellation()
      do {
        return try entityToRecord(entity, coverUri: persistedCoverUriResolver(entity.itemId, entity.coverFileName),
          documentUriResolver: documentUriResolver)
      } catch {
        try Task.checkCancellation()
        if error is CancellationError { throw error }
        // Keep the row and its ID intact so reimport can repair the metadata.
        localImportLogger.warning("Skipping an imported book with unreadable page metadata.")
        return nil
      }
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

  // The caller holds the import lock. Check persisted identities even before hydration
  // and for rows whose page metadata could not be decoded.
  func resolveImport(_ record: LocalDocumentRecord) async throws -> (record: LocalDocumentRecord, replacing: Bool) {
    try await appStartupTasks.initialize()
    let primary = try await importedComicArchiveDao.getByItemId(itemId: record.id)
    try Task.checkCancellation()
    let name = documentUriStorageResolver(record.uri) ?? record.uri
    func matches(_ row: ImportedComicArchiveEntity) -> Bool {
      textEquals(row.documentUri, name) || textEquals(row.documentUri, record.uri)
    }
    var result = record
    if let primary, matches(primary) {
      result.addedAtEpochMillis = primary.updatedAtEpochMillis
      return (result, true)
    }

    // A previous collision keeps its own ID even after the original book is removed.
    let alternate = record.id + "-" + name.sha256Hex()
    let secondary = try await importedComicArchiveDao.getByItemId(itemId: alternate)
    try Task.checkCancellation()
    if let secondary {
      guard matches(secondary) else { throw LocalImportIdentityError.occupied }
      result.id = secondary.itemId
      result.addedAtEpochMillis = secondary.updatedAtEpochMillis
      return (result, true)
    }
    if primary != nil { result.id = alternate }
    return (result, false)
  }
  // The DAO returns normally only after commit. Always reconcile the observable
  // snapshot and owned files before reporting cancellation to the caller.
  func upsert(record: LocalDocumentRecord, onCommitted: () -> Void = {}) async throws {
    try await appStartupTasks.initialize()
    try Task.checkCancellation()
    try await importedComicArchiveDao.insertOrReplace(entity: record.toEntity(documentUri: documentUriStorageResolver(record.uri)))
    publishRecords { $0.values.filter { !textEquals($0.id, record.id) } + [record] }
    onCommitted()
    try Task.checkCancellation()
  }
  func remove(itemId: String, onCommitted: (LocalDocumentRecord) -> Void = { _ in }) async throws -> LocalDocumentRecord? {
    guard let record = findRecord(itemId: itemId) else { return nil }
    try await appStartupTasks.initialize()
    try Task.checkCancellation()
    try await importedComicArchiveDao.deleteByItemId(itemId: itemId)
    publishRecords { $0.values.filter { !textEquals($0.id, itemId) } }
    onCommitted(record)
    try Task.checkCancellation()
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

private enum LocalImportIdentityError: Error { case occupied }

func resolvedLocalDocumentUri(_ stored: String, importsDirectory: URL) -> String {
  guard isBareLocalDocumentName(stored) else { return stored }
  return importsDirectory.appendingPathComponent(stored).absoluteString
}
func isBareLocalDocumentName(_ value: String) -> Bool {
  !value.isEmpty && !textEquals(value, ".") && !textEquals(value, "..")
    && !value.utf16.contains(47)
}
