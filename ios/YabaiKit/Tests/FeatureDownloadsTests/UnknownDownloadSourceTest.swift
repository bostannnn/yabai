import CoreDatabase
import CoreModel
import Foundation
import Testing

@testable import FeatureDownloads

struct UnknownDownloadSourceTest {
  @Test("known entries round trip and unknown outer or nested sources hide the whole batch", arguments: ["BOOKORBIT", "STUMP"])
  func roundTripsAndHiddenBatches(unknownSource: String) throws {
    for source in SourceType.allCases {
      for status in DownloadEntryStatus.allCases {
        let entry = unknownTestEntry(source.rawValue, source, status)
        let row = entry.toEntity()
        #expect(try row.toDomainOrNull() == entry)
        #expect(try row.copy { $0.sourceType = unknownSource }.toDomainOrNull() == nil)
        #expect(try row.withUnknownAction(unknownSource).toDomainOrNull() == nil)
        let legacy = row.copy {
          $0.actionItemsEncoded = row.actionItemsEncoded.components(separatedBy: "|").prefix(9)
            .joined(separator: "|")
        }
        let legacyEntry = entry.copy { entry in
          entry.actionItems = entry.actionItems.map {
            $0.copy {
              $0.coverUrl = nil
              $0.comicSeries = nil
              $0.comicIssueTitle = nil
              $0.comicVolume = nil
              $0.comicIssueNumber = nil
            }
          }
        }
        #expect(try legacy.toDomainOrNull() == legacyEntry)
        #expect(try legacy.withUnknownAction(unknownSource).toDomainOrNull() == nil)
      }
    }
  }
  @Test("observed lists and button counts exclude unknown batches without losing stored rows", arguments: ["BOOKORBIT", "STUMP"])
  func observedLists(unknownSource: String) async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = DownloadQueueDao(database: db)
    let store = DatabaseDownloadQueueStore(downloadQueueDao: dao)
    let hidden = try await seedHidden(dao, unknownSource)
    let running = unknownTestEntry("running", .KAVITA, .Running).copy { $0.completedItemIds = [] }
    let complete = unknownTestEntry("complete", .GRIMMORY, .Completed)
    try await store.putEntry(entry: running)
    try await store.putEntry(entry: complete)
    var iterator = store.observeEntries().makeAsyncIterator()
    let snapshot = try #require(try await iterator.next())
    #expect(Set(snapshot.entries) == Set([running, complete]))
    #expect(try await Set(store.getEntries()) == Set([running, complete]))
    #expect(snapshot.buttonState.activeCount == 1)
    #expect(snapshot.buttonState.progress == 0.5)
    #expect(snapshot.completedEntries == [complete])
    #expect(snapshot.failedEntries.isEmpty)
    for row in hidden { #expect(try await store.getEntry(entryId: row.id) == nil) }
    #expect(try await dao.getAll().count == hidden.count + 2)
  }
  @Test("hidden rows and files survive scheduling worker retry remove and clear completed", arguments: ["BOOKORBIT", "STUMP"])
  func hiddenRowsSurvive(unknownSource: String) async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = DownloadQueueDao(database: db)
    let store = DatabaseDownloadQueueStore(downloadQueueDao: dao)
    let hidden = try await seedHidden(dao, unknownSource)
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    var files: ModelStringMap<URL> = [:]
    for row in hidden {
      let file = folder.appendingPathComponent(row.id)
      try row.id.write(to: file, atomically: true, encoding: .utf8)
      files[row.selectedItemId] = file
    }
    let known = unknownTestEntry("known", .GRIMMORY, .Canceled)
    let knownFile = folder.appendingPathComponent("known")
    try "known".write(to: knownFile, atomically: true, encoding: .utf8)
    var allFiles = files
    allFiles[known.selectedItemId] = knownFile
    try await store.putEntry(entry: known)
    let scheduler = RecordingDownloadWorkScheduler()
    let source = GuardDownloadDataSource(files: allFiles)
    let controller = controller(store, source, scheduler)
    let worker = runner(store, source)
    #expect(try await controller.ensureScheduled() == 0)
    #expect(try await controller.waitingSourceTypes().isEmpty)
    for row in hidden {
      #expect(try await worker.runEntry(entryId: row.id) == .Success)
      try await controller.retry(entryId: row.id)
      #expect(try await !controller.remove(entryId: row.id))
    }
    #expect(scheduler.scheduledEntryIds.isEmpty)
    #expect(try await controller.remove(entryId: known.id))
    #expect(!FileManager.default.fileExists(atPath: knownFile.path))
    try await store.putEntry(entry: known.copy { $0.id = "clear-known" })
    #expect(try await controller.clearCompleted() == 1)
    #expect(try await Set(dao.getAll()) == Set(hidden))
    for (_, file) in files {
      #expect(try String(contentsOf: file, encoding: .utf8) == file.lastPathComponent)
    }
  }
}
private func seedHidden(_ dao: DownloadQueueDao, _ unknownSource: String) async throws -> [DownloadQueueEntryEntity] {
  var rows: [DownloadQueueEntryEntity] = []
  for status in DownloadEntryStatus.allCases {
    let outer = unknownTestEntry("outer-\(status.rawValue)", .GRIMMORY, status).toEntity().copy {
      $0.sourceType = unknownSource
    }
    let nested = unknownTestEntry("nested-\(status.rawValue)", .GRIMMORY, status).toEntity()
      .withUnknownAction(unknownSource)
    for row in [outer, nested] {
      try await dao.insertOrReplace(entry: row)
      rows.append(row)
    }
  }
  return rows
}
extension DownloadQueueEntryEntity {
  fileprivate func withUnknownAction(_ unknownSource: String) -> Self {
    var fields = actionItemsEncoded.components(separatedBy: "|")
    fields[1] = Data(unknownSource.utf8).base64EncodedString().replacingOccurrences(of: "=", with: "")
    return copy {
      $0.actionItemsEncoded = actionItemsEncoded + "\n" + fields.joined(separator: "|")
    }
  }
}
private func unknownTestEntry(_ id: String, _ source: SourceType, _ status: DownloadEntryStatus)
  -> DownloadEntry
{
  DownloadEntry(
    id: id, selectedItemId: "\(id):item", selectedItemTitle: "Book", sourceType: source,
    actionItems: [
      QueuedDownloadItem(
        id: "\(id):item", sourceType: source, libraryId: "library", remoteId: "1",
        remoteFileId: "file", remoteFileType: "EPUB", title: "Book", formatName: "EPUB",
        pageCount: 100,
        coverUrl: "cover", comicSeries: "Series", comicIssueTitle: "Issue", comicVolume: "Volume",
        comicIssueNumber: "1")
    ],
    trackedItemIds: ["\(id):item"], completedItemIds: ["\(id):item"], status: status,
    currentItemId: "\(id):item", currentItemTitle: "Book", errorMessage: "Kept message",
    createdAtEpochMillis: 1, updatedAtEpochMillis: 2, completedAtEpochMillis: 2)
}
private struct GuardDownloadDataSource: RemoteItemDownloadDataSource {
  let files: ModelStringMap<URL>
  let sourceType = SourceType.GRIMMORY
  func storedDocumentUri(item: ReadableItem) -> URL? { files[item.id] }
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? {
    throw DownloadError("Unexpected download: \(item.id)")
  }
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet {
    ModelStringSet(files.keys)
  }
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool {
    let file = try #require(files[item.id])
    guard FileManager.default.fileExists(atPath: file.path) else { return false }
    try FileManager.default.removeItem(at: file)
    return true
  }
}
