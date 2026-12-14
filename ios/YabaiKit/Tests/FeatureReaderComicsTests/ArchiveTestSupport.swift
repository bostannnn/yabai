import CoreCommon
import CoreModel
import FeatureReaderCore
import Foundation
import ReadiumZIPFoundation
import Synchronization
import Testing
@testable import FeatureReaderComics

func archiveTestDirectory() throws -> URL {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent("yabai-archive-" + UUID().uuidString)
  try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
  return url
}
func sampleLocalComic(pageCount: Int = 12) -> ReadableItem {
  .init(id: "comic-local-1", sourceType: .LOCAL, libraryId: "local-imports", isLocalImport: true,
    title: "Local Comic", format: .CBZ, pageCount: pageCount,
    coverUrl: nil, description: "Imported local CBZ with \(pageCount) pages.")
}
func sampleLocalRecord(pageCount: Int = 12) -> LocalDocumentRecord {
  .init(id: "comic-local-1", uri: "file:///example/comic.cbz", displayName: "comic.cbz", title: "Local Comic",
    format: .CBZ, pageCount: pageCount, pageEntryNames: (0..<pageCount).map { "\($0).png" })
}
let LOCAL_TEST_PNG_BYTES = Data([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0,
  0xF0, 0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89,
  0x99, 0x3D, 0x1D, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82])

final class RecordingComicArchiveCodec: ComicArchiveCodec, Sendable {
  let format = FormatType.CBZ
  let calls = CurrentValueFlow<[String]>([])
  let gate = ComicAsyncSemaphore(permits: 0)
  let blockReads = Mutex(false)
  let operation = Mutex<(@Sendable () async throws -> Data?)?>(nil)
  func matchesFileName(fileName: String) -> Bool { true }
  func listEntries(archiveURL: URL) async throws -> [String] { [] }
  func readEntryBytes(archiveURL: URL, entryName: String) async throws -> Data? {
    calls.update { $0.append(entryName) }
    if blockReads.withLock({ $0 }) { try await gate.acquire(); gate.release() }
    if let custom = operation.withLock({ $0 }) { return try await custom() }
    return LOCAL_TEST_PNG_BYTES
  }
  func beginBlockingReads() { blockReads.withLock { $0 = true } }
  func awaitReads(_ count: Int) async throws {
    for try await names in calls { if names.count >= count { return } }
  }
  func releaseBlockedReads() { blockReads.withLock { $0 = false }; gate.release() }
  var requestedEntryNames: [String] { calls.value }
  func count(_ name: String) -> Int { requestedEntryNames.filter { $0 == name }.count }
}
func makeLocalLoader(_ codec: RecordingComicArchiveCodec, scope: TaskScope = TaskScope(),
  store: PersistentComicPagePreviewStore? = nil, coordinator: ReaderWorkCoordinator = ReaderWorkCoordinator()) -> LocalComicPageLoader {
  LocalComicPageLoader(comicArchiveCodecs: [codec], scope: scope, previewStore: store, readerWorkCoordinator: coordinator)
}
func createTestZip(_ url: URL, entries: [(String, Data)]) async throws {
  let archive = try await ReadiumZIPFoundation.Archive(url: url, accessMode: .create)
  for (name, data) in entries {
    try await archive.addEntry(with: name, type: name.hasSuffix("/") ? .directory : .file,
      uncompressedSize: Int64(data.count), compressionMethod: .deflate) { position, size in
        data.subdata(in: Int(position)..<min(data.count, Int(position) + size))
      }
  }
}
