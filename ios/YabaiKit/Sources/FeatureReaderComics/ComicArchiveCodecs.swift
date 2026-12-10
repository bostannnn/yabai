import CoreGraphics
import CoreModel
import DataRepository
import Foundation
import ReadiumZIPFoundation
import Synchronization

public protocol ComicArchiveCodec: Sendable {
  var format: FormatType { get }
  func matchesFileName(fileName: String) -> Bool
  func listEntries(archiveURL: URL) async throws -> [String]
  func readEntryBytes(archiveURL: URL, entryName: String) async throws -> Data?
}
extension ComicArchiveCodec {
  public func listImageEntries(archiveURL: URL) async throws -> [String] {
    try await listEntries(archiveURL: archiveURL).filter { $0.isImageEntryName() }.sorted(by: NaturalPageOrderComparator)
  }
  @concurrent public func decodePageImage(archiveURL: URL, entryName: String) async throws -> CGImage? {
    guard let bytes = try await readEntryBytes(archiveURL: archiveURL, entryName: entryName) else { return nil }
    // BitmapFactory's codec default is an unsampled decode, unlike the loader's bounded decode.
    let options = try ComicPageImageDecodeOptions(maxLongEdge: Int.max, maxPixelCount: Int.max)
    return decodeComicPageImage(bytes: bytes, options: options)?.image
  }
}
public struct ZipComicArchiveCodec: ComicArchiveCodec {
  public init() {}
  public var format: FormatType { .CBZ }
  public func matchesFileName(fileName: String) -> Bool { rootLower(fileName).hasSuffix(".cbz") }
  @concurrent public func listEntries(archiveURL: URL) async throws -> [String] {
    do {
      try Task.checkCancellation()
      guard archiveFileSignature(archiveURL) != nil else { return [] }
      let archive = try await ReadiumZIPFoundation.Archive(url: archiveURL, accessMode: .read, pathEncoding: .utf8)
      let entries = try await archive.entries()
      guard entries.allSatisfy(zipEntryHasUTF8Name) else { return [] }
      try Task.checkCancellation()
      return entries.filter { $0.type != .directory }.map { $0.path(using: .utf8) }
    } catch { try Task.checkCancellation(); if error is CancellationError { throw error }; return [] }
  }
  @concurrent public func readEntryBytes(archiveURL: URL, entryName: String) async throws -> Data? {
    do {
      try Task.checkCancellation()
      guard archiveFileSignature(archiveURL) != nil else { return nil }
      let archive = try await ReadiumZIPFoundation.Archive(url: archiveURL, accessMode: .read, pathEncoding: .utf8)
      let entries = try await archive.entries()
      guard entries.allSatisfy(zipEntryHasUTF8Name),
        let entry = entries.last(where: { textEquals($0.path(using: .utf8), entryName) }),
        entry.type != .directory else { return nil }
      let bytes = Mutex(Data())
      let checksum = try await archive.extract(entry, skipCRC32: false) { chunk in
        try Task.checkCancellation()
        bytes.withLock { $0.append(chunk) }
      }
      try Task.checkCancellation()
      guard checksum == entry.checksum else { return nil }
      return bytes.withLock { $0 }
    } catch { try Task.checkCancellation(); if error is CancellationError { throw error }; return nil }
  }
  public static func clearLocalArchiveCache(cacheDirectory: URL) {} // No content-URI copy cache on iOS.
}

// The public Entry API hides fileNameData. ISO Latin-1 is a lossless byte mapping,
// so round-trip it to validate the raw central-directory bytes, including an empty name.
private func zipEntryHasUTF8Name(_ entry: ReadiumZIPFoundation.Entry) -> Bool {
  guard let rawName = entry.path(using: .isoLatin1).data(using: .isoLatin1) else { return false }
  return String(data: rawName, encoding: .utf8) != nil
}

public struct RarComicArchiveCodec: ComicArchiveCodec {
  let cacheDirectory: URL
  public init(cacheDirectory: URL) { self.cacheDirectory = cacheDirectory }
  public var format: FormatType { .CBR }
  public func matchesFileName(fileName: String) -> Bool { rootLower(fileName).hasSuffix(".cbr") }
  @concurrent public func listEntries(archiveURL: URL) async throws -> [String] {
    do {
      try Task.checkCancellation()
      guard archiveFileSignature(archiveURL) != nil else { return [] }
      let entries = try await rarHeaders(archiveURL: archiveURL).filter { !$0.directory }.map(\.name)
      try Task.checkCancellation(); return entries
    } catch { try Task.checkCancellation(); if error is CancellationError { throw error }; return [] }
  }
  @concurrent public func readEntryBytes(archiveURL: URL, entryName: String) async throws -> Data? {
    do {
      try Task.checkCancellation()
      guard let directory = solidExtractionDirectory(archiveURL) else { return nil }
      // Always acquire the cache root before a native session. A complete extraction
      // answers the request without opening UnRAR, even if the source is unreadable.
      return try await archiveCacheLockFor(directory.deletingLastPathComponent()).withLock {
        let marker = directory.appendingPathComponent(SOLID_EXTRACTION_COMPLETE_MARKER)
        if !FileManager.default.fileExists(atPath: marker.path) {
          guard let header = try await rarHeaders(archiveURL: archiveURL, matching: entryName).last,
            !header.directory, textEquals(header.name, entryName) else { return nil }
          if !header.solid {
            let bytes = try await extractRarEntry(archiveURL: archiveURL, entryName: entryName)
            try Task.checkCancellation()
            return bytes
          }
        }
        return try await solidArchiveEntryBytes(extractionDirectory: directory, entryName: entryName) {
          try await extractSolidRar(archiveURL: archiveURL, directory: directory)
        }
      }
    } catch { try Task.checkCancellation(); if error is CancellationError { throw error }; return nil }
  }
  func solidExtractionDirectory(_ archiveURL: URL) -> URL? {
    guard let signature = archiveFileSignature(archiveURL) else { return nil }
    return cacheDirectory.appendingPathComponent(RAR_SOLID_EXTRACTION_CACHE_DIRECTORY)
      .appendingPathComponent("\(archiveURL.path):\(signature.size):\(signature.modified)".sha256Hex())
  }
  @concurrent public static func clearLocalArchiveCache(cacheDirectory: URL) async throws {
    let root = cacheDirectory.appendingPathComponent(RAR_SOLID_EXTRACTION_CACHE_DIRECTORY)
    try await archiveCacheLockFor(root).withLock { try? FileManager.default.removeItem(at: root) }
  }
}
let RAR_SOLID_EXTRACTION_CACHE_DIRECTORY = "comic-archives-solid"
let SOLID_EXTRACTION_COMPLETE_MARKER = ".complete"
let KEPT_SOLID_EXTRACTIONS = 2
private let archiveCacheLocks = Mutex<[[UInt16]: AsyncMutex]>([:])
private func archiveCacheLockFor(_ directory: URL) -> AsyncMutex {
  archiveCacheLocks.withLock {
    let key = textKey(directory.resolvingSymlinksInPath().path)
    if let lock = $0[key] { return lock }
    let lock = AsyncMutex(); $0[key] = lock; return lock
  }
}
// Caller holds archiveCacheLockFor(root) throughout lookup and extraction. Native work
// takes only the inner, process-wide lock; listing never waits for a cache root.
private func solidArchiveEntryBytes(extractionDirectory: URL, entryName: String,
  extractAll: @Sendable () async throws -> Void) async throws -> Data? {
  let root = extractionDirectory.deletingLastPathComponent()
  let files = FileManager.default, marker = extractionDirectory.appendingPathComponent(SOLID_EXTRACTION_COMPLETE_MARKER)
  if !files.fileExists(atPath: marker.path) {
    try? files.removeItem(at: extractionDirectory)
    try files.createDirectory(at: extractionDirectory, withIntermediateDirectories: true)
    try await extractAll()
    try Task.checkCancellation()
    try Data().write(to: marker)
    let others = (try? files.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey])) ?? []
    let directories = others.filter { !textEquals($0.lastPathComponent, extractionDirectory.lastPathComponent) && (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
      .sorted { modificationDate($0) > modificationDate($1) }
    for old in directories.dropFirst(KEPT_SOLID_EXTRACTIONS - 1) { try? files.removeItem(at: old) }
  }
  try? files.setAttributes([.modificationDate: Date()], ofItemAtPath: extractionDirectory.path)
  let file = extractionDirectory.appendingPathComponent(entryName.sha256Hex())
  guard archiveFileSignature(file) != nil else { return nil }
  return try Data(contentsOf: file)
}
private func modificationDate(_ url: URL) -> Date {
  (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
}
public func defaultComicArchiveCodecs(cacheDirectory: URL) -> [any ComicArchiveCodec] {
  [ZipComicArchiveCodec(), RarComicArchiveCodec(cacheDirectory: cacheDirectory)]
}
