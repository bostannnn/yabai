import CoreModel
import FeatureReaderComics
import Foundation

struct PreparedLocalCover: Sendable {
  let record: LocalDocumentRecord
  var finish: @Sendable (_ committed: Bool) -> Void = { _ in }
}

protocol LocalDocumentCoverSupport: Sendable {
  func prepare(record: LocalDocumentRecord, forceRefresh: Bool) async throws -> PreparedLocalCover
  func resolvePersistedCoverUri(itemId: String, coverFileName: String?) -> String?
  func attach(record: LocalDocumentRecord, forceRefresh: Bool) async throws -> LocalDocumentRecord
  func clear(itemId: String)
}
extension LocalDocumentCoverSupport {
  func prepare(record: LocalDocumentRecord, forceRefresh: Bool) async throws -> PreparedLocalCover {
    try await PreparedLocalCover(record: attach(record: record, forceRefresh: forceRefresh))
  }
}
struct LocalCoverCache: LocalDocumentCoverSupport {
  let filesDirectory: URL
  let comicArchiveCodecs: [any ComicArchiveCodec]
  func resolvePersistedCoverUri(itemId: String, coverFileName: String?) -> String? {
    guard let name = coverFileName, coverFile(name).isValidCoverFileFor(itemId) else { return nil }
    return coverUriForFileName(name)
  }
  @concurrent func attach(record: LocalDocumentRecord, forceRefresh: Bool) async throws -> LocalDocumentRecord {
    let change = try await prepare(record: record, forceRefresh: forceRefresh)
    change.finish(true)
    return change.record
  }
  @concurrent func prepare(record: LocalDocumentRecord, forceRefresh: Bool) async throws -> PreparedLocalCover {
    let existing = existingCoverFileName(record)
    let result = try await runSuspendCatching {
      do {
        switch record.format {
        case .CBZ, .CBR: return try await cacheComicCover(record, forceRefresh: forceRefresh)
        case .EPUB: return try await cacheEpubCover(record, forceRefresh: forceRefresh)
        case .PDF: return nil as String?
        }
      } catch { try Task.checkCancellation(); throw error }
    }
    var updated = record
    updated.coverFileName = (try? result.get()) ?? existing
    updated.coverUri = updated.coverFileName.map(coverUriForFileName)
    // A reimport must not invalidate the persisted cover until the new row commits.
    guard let name = updated.coverFileName, existing.map(textKey) != textKey(name) else {
      return PreparedLocalCover(record: updated)
    }
    return PreparedLocalCover(record: updated) { committed in
      if committed {
        for old in files() where old.isValidCoverFileFor(record.id) && !textEquals(old.lastPathComponent, name) {
          try? FileManager.default.removeItem(at: old)
        }
      } else {
        try? FileManager.default.removeItem(at: coverFile(name))
      }
    }
  }
  func clear(itemId: String) {
    for file in files() where file.isRegularLocalFile && literalPrefix(file.lastPathComponent, itemId + ".") {
      try? FileManager.default.removeItem(at: file)
    }
  }
  private func cacheComicCover(_ record: LocalDocumentRecord, forceRefresh: Bool) async throws -> String? {
    if !forceRefresh, let existing = existingCoverFileName(record) { return existing }
    guard let entry = record.pageEntryNames.first, let codec = comicArchiveCodecs.first(where: { $0.format == record.format }),
      let url = URL(string: record.uri), let bytes = try await codec.readEntryBytes(archiveURL: url, entryName: entry) else { return nil }
    return cacheCoverBytes(record.id, extension: coverExtension(entry), bytes: bytes)
  }
  private func cacheEpubCover(_ record: LocalDocumentRecord, forceRefresh: Bool) async throws -> String? {
    if !forceRefresh, let existing = existingCoverFileName(record) { return existing }
    guard let url = URL(string: record.uri) else { return nil }
    let entry: String?
    if let recorded = record.epubCoverEntryName { entry = recorded }
    else { entry = try await extractEpubMetadata(url: url)?.coverEntryName }
    guard let entry, let bytes = try await readZipEntryBytes(url: url, entryName: entry) else { return nil }
    return cacheCoverBytes(record.id, extension: coverExtension(entry), bytes: bytes)
  }
  private func existingCoverFileName(_ record: LocalDocumentRecord) -> String? {
    if let name = record.coverFileName, coverFile(name).isValidCoverFileFor(record.id) { return name }
    return files().first { $0.isValidCoverFileFor(record.id) }?.lastPathComponent
  }
  private func cacheCoverBytes(_ itemId: String, extension ext: String, bytes: Data) -> String? {
    let normalized = nonblank(rootLower(ext)) ?? "jpg"
    let directory = coverStorageDirectory()
    let file = directory.appendingPathComponent("\(itemId).\(DispatchTime.now().uptimeNanoseconds).\(normalized)")
    let temporary = directory.appendingPathComponent(file.lastPathComponent + ".tmp")
    defer { try? FileManager.default.removeItem(at: temporary) }
    do {
      try bytes.write(to: temporary)
      guard temporary.localFileSize > 0 else { return nil }
      try temporary.moveReplacing(target: file)
      return file.lastPathComponent
    } catch { return nil }
  }
  private func coverStorageDirectory() -> URL {
    let directory = filesDirectory.appendingPathComponent("imported-cover-cache")
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory
  }
  private func files() -> [URL] { (try? FileManager.default.contentsOfDirectory(at: coverStorageDirectory(), includingPropertiesForKeys: nil)) ?? [] }
  private func coverFile(_ name: String) -> URL { coverStorageDirectory().appendingPathComponent(name) }
  private func coverUriForFileName(_ name: String) -> String { coverFile(name).absoluteString }
  private func coverExtension(_ entry: String) -> String {
    entry.range(of: ".", options: [.literal, .backwards]).map { String(entry[$0.upperBound...]) } ?? "jpg"
  }
}
extension URL {
  var localFileSize: Int64 { (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber)?.int64Value ?? 0 }
  var isRegularLocalFile: Bool { (try? resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
  func isValidCoverFileFor(_ itemId: String) -> Bool {
    isRegularLocalFile && literalPrefix(lastPathComponent, itemId + ".")
      && !lastPathComponent.utf16.suffix(4).elementsEqual(".tmp".utf16) && localFileSize > 0
  }
}
