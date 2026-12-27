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
  private let startup: AsyncMutex?
  public init() { startup = nil }
  fileprivate init(startup: AsyncMutex) { self.startup = startup }
  public var format: FormatType { .CBZ }
  public func matchesFileName(fileName: String) -> Bool { rootLower(fileName).hasSuffix(".cbz") }
  @concurrent public func listEntries(archiveURL: URL) async throws -> [String] {
    do {
      try await startup?.withLock {}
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
      try await startup?.withLock {}
      try Task.checkCancellation()
      guard archiveFileSignature(archiveURL) != nil else { return nil }
      let archive = try await ReadiumZIPFoundation.Archive(url: archiveURL, accessMode: .read, pathEncoding: .utf8)
      let entries = try await archive.entries()
      guard entries.allSatisfy(zipEntryHasUTF8Name),
        let entry = entries.last(where: { textEquals($0.path(using: .utf8), entryName) }),
        entry.type != .directory else { return nil }
      let bytes = Mutex(ComicArchiveEntryBuffer())
      let length = entry.uncompressedSize
      let checksum = try await archive.extract(entry, skipCRC32: false) { chunk in
        try bytes.withLock { buffer in
          guard UInt64(chunk.count) <= length - UInt64(buffer.count) else { throw CocoaError(.fileReadCorruptFile) }
          try buffer.append(chunk)
        }
      }
      try Task.checkCancellation()
      guard checksum == entry.checksum else { return nil }
      return try bytes.withLock { buffer in
        guard UInt64(buffer.count) == length else { return nil }
        return try buffer.finish()
      }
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
  private let startup: AsyncMutex
  public init(cacheDirectory: URL) {
    self.cacheDirectory = cacheDirectory
    startup = Self.startupLock(cacheDirectory: cacheDirectory)
  }
  public var format: FormatType { .CBR }
  public func matchesFileName(fileName: String) -> Bool { rootLower(fileName).hasSuffix(".cbr") }
  @concurrent public func listEntries(archiveURL: URL) async throws -> [String] {
    do {
      try await startup.withLock {}
      try Task.checkCancellation()
      guard archiveFileSignature(archiveURL) != nil else { return [] }
      let entries = try await rarHeaders(archiveURL: archiveURL).filter { !$0.directory }.map(\.name)
      try Task.checkCancellation(); return entries
    } catch { try Task.checkCancellation(); if error is CancellationError { throw error }; return [] }
  }
  @concurrent public func readEntryBytes(archiveURL: URL, entryName: String) async throws -> Data? {
    do {
      try await startup.withLock {}
      try Task.checkCancellation()
      let root = cacheDirectory.appendingPathComponent(RAR_SOLID_EXTRACTION_CACHE_DIRECTORY)
      // Always acquire the cache root before a native session. A complete extraction
      // answers the request without opening UnRAR, even if the source is unreadable.
      return try await archiveCacheFor(root).lock.withLock {
        guard let directory = solidExtractionDirectory(archiveURL) else { return nil }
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
    let root = cacheDirectory.appendingPathComponent(RAR_SOLID_EXTRACTION_CACHE_DIRECTORY)
    let generation = archiveCacheFor(root).generation.withLock { $0 }
    return root.appendingPathComponent("\(generation)\(archiveURL.path):\(signature.size):\(signature.modified)".sha256Hex())
  }
  package static func startupLock(cacheDirectory: URL) -> AsyncMutex {
    archiveCacheFor(cacheDirectory.appendingPathComponent(RAR_SOLID_EXTRACTION_CACHE_DIRECTORY)).startup
  }
  // All codecs for a root must stop using the old key before the listener returns, even
  // if the application scope never gets to run the physical deletion.
  package static func invalidateLocalArchiveCache(cacheDirectory: URL) {
    let root = cacheDirectory.appendingPathComponent(RAR_SOLID_EXTRACTION_CACHE_DIRECTORY)
    archiveCacheFor(root).generation.withLock { $0 = UUID().uuidString }
  }
  @concurrent public static func clearLocalArchiveCache(cacheDirectory: URL) async throws {
    let root = cacheDirectory.appendingPathComponent(RAR_SOLID_EXTRACTION_CACHE_DIRECTORY)
    try await archiveCacheFor(root).lock.withLock { try? FileManager.default.removeItem(at: root) }
  }
}
let RAR_SOLID_EXTRACTION_CACHE_DIRECTORY = "comic-archives-solid"
let SOLID_EXTRACTION_COMPLETE_MARKER = ".complete"
let KEPT_SOLID_EXTRACTIONS = 2
private final class ArchiveCache: Sendable {
  let startup = AsyncMutex()
  let lock = AsyncMutex()
  let generation = Mutex("")
}
private let archiveCaches = Mutex<[[UInt16]: ArchiveCache]>([:])
private func archiveCacheFor(_ directory: URL) -> ArchiveCache {
  archiveCaches.withLock {
    let key = textKey(directory.resolvingSymlinksInPath().path)
    if let cache = $0[key] { return cache }
    let cache = ArchiveCache(); $0[key] = cache; return cache
  }
}
// Caller holds archiveCacheFor(root).lock throughout lookup and extraction. Native work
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
  return try Data(contentsOf: file, options: .mappedIfSafe)
}
private func modificationDate(_ url: URL) -> Date {
  (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
}
public func defaultComicArchiveCodecs(cacheDirectory: URL) -> [any ComicArchiveCodec] {
  [ZipComicArchiveCodec(startup: RarComicArchiveCodec.startupLock(cacheDirectory: cacheDirectory)),
    RarComicArchiveCodec(cacheDirectory: cacheDirectory)]
}
