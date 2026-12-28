import CoreModel
import Foundation
import ImageIO
import Synchronization

public struct CachedCoverAsset: Hashable, Sendable {
  public let file: URL
  public let isPersistent: Bool
  public let matchesRequestedVariant: Bool
  public init(file: URL, isPersistent: Bool, matchesRequestedVariant: Bool) {
    self.file = file
    self.isPersistent = isPersistent
    self.matchesRequestedVariant = matchesRequestedVariant
  }
}
public final class RemoteCoverCacheResolver: Sendable {
  package let decoded = DecodedCoverCache()
  let coverStore: PersistentRemoteCoverStore
  let thumbnailGenerator: LibraryCoverThumbnailGenerator
  private final class Validation: Sendable {
    let revision: CoverFileRevision
    let result = Mutex<Bool?>(nil)
    init(_ revision: CoverFileRevision) { self.revision = revision }
  }
  private let validated = Mutex([URL: Validation]())
  // A server can consistently omit the JPEG end marker. Keep these exceptions
  // across probe cache evictions, but only for the revision we actually decoded.
  private let partialDownloads = Mutex([URL: CoverFileRevision]())
  private let damagedDownloads = Mutex([[UInt16]: Set<[UInt16]>]())

  // Only the off-main lookup probes images. The display hint stays memory-only.
  func canDecode(_ file: URL) -> Bool {
    guard let revision = CoverFileRevision(file) else { return false }
    let validation = validated.withLock { entries in
      if let entry = entries[file], entry.revision == revision { return entry }
      if entries.count >= 4096 { entries.removeAll(keepingCapacity: true) }
      let entry = Validation(revision)
      entries[file] = entry
      return entry
    }
    // Concurrent variant lookups share one probe without blocking other covers.
    let complete = validation.result.withLock { result in
      if let result { return result }
      let complete = decodesCompletely(file)
      result = complete
      return complete
    }
    return complete || partialDownloads.withLock { $0[file] == revision }
  }
  private func decodesCompletely(_ file: URL) -> Bool {
    guard let data = try? Data(contentsOf: file, options: .mappedIfSafe) else { return false }
    // ImageIO can report a partial JPEG as complete. Allow trailing data, but
    // an end marker in an embedded preview before the main scan doesn't count.
    if data.starts(with: [0xff, 0xd8]), data.suffix(2) != Data([0xff, 0xd9]) {
      guard let scan = data.range(of: Data([0xff, 0xda]), options: .backwards),
        data.range(of: Data([0xff, 0xd9]), in: scan.upperBound..<data.endIndex) != nil
      else { return false }
    }
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
      CGImageSourceCreateThumbnailAtIndex(source, 0, [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceThumbnailMaxPixelSize: 16,
        kCGImageSourceShouldCacheImmediately: true,
      ] as CFDictionary) != nil, CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete
    else { return false }
    return true
  }
  public init(
    coverStore: PersistentRemoteCoverStore, thumbnailGenerator: LibraryCoverThumbnailGenerator
  ) {
    self.coverStore = coverStore
    self.thumbnailGenerator = thumbnailGenerator
  }
  package func indexedThumbnail(
    storage: RemoteCoverStorageDirectory, baseFileName: String, variant: LibraryCoverVariant
  ) -> URL? {
    coverStore.indexedThumbnailFile(
      thumbnailDirectoryName: thumbnailDirectoryName(
        storageDirectoryName: storage.storageDirectoryName, variant: variant),
      fileName: thumbnailFileName(baseFileName: baseFileName, variant: variant))
  }
  public func cachedCover(
    storage: RemoteCoverStorageDirectory, baseFileName: String, variant: LibraryCoverVariant,
    legacyBaseFileNames: @autoclosure () -> [String] = []
  ) -> CachedCoverAsset? {
    let directory = thumbnailDirectoryName(
      storageDirectoryName: storage.storageDirectoryName, variant: variant)
    let name = thumbnailFileName(baseFileName: baseFileName, variant: variant)
    if let file = coverStore.cachedThumbnailFile(thumbnailDirectoryName: directory, fileName: name),
      canDecode(file)
    {
      return CachedCoverAsset(file: file, isPersistent: true, matchesRequestedVariant: true)
    }
    let cached =
      coverStore.cachedCoverFile(
        storageDirectoryName: storage.storageDirectoryName, fileName: baseFileName,
        legacyDirectoryName: storage.legacyDirectoryName)
      ?? findLegacyCachedCover(
        storage: storage, baseFileName: baseFileName, legacyBaseFileNames: legacyBaseFileNames())
    guard let cached, canDecode(cached.file) else { return nil }
    return CachedCoverAsset(file: cached.file, isPersistent: cached.isPersistent, matchesRequestedVariant: false)
  }
  @concurrent public func resolveCoverFile(
    storage: RemoteCoverStorageDirectory, baseFileName: String, variant: LibraryCoverVariant,
    legacyBaseFileNames: [String] = [], downloadOriginal: @Sendable (URL) async throws -> Void
  ) async throws -> URL {
    let directory = thumbnailDirectoryName(
      storageDirectoryName: storage.storageDirectoryName, variant: variant)
    let name = thumbnailFileName(baseFileName: baseFileName, variant: variant)
    if let existing = coverStore.cachedThumbnailFile(
      thumbnailDirectoryName: directory, fileName: name), canDecode(existing)
    {
      return existing
    }
    let folder = storage.storageDirectoryName
    return try await coverStore.withCoverLock(storageDirectoryName: folder, fileName: baseFileName) {
      [self] checkCurrent in
      // Recheck after waiting for another request for this original.
      if let existing = coverStore.cachedThumbnailFile(thumbnailDirectoryName: directory, fileName: name),
        let revision = CoverFileRevision(existing)
      {
        if canDecode(existing) { return existing }
        try await discard(existing, revision, directory, checkCurrent)
      }
      let source = try await coverStore.withStorageLock(storageDirectoryName: folder) {
        [self] () -> URL? in
        try checkCurrent()
        let cachedFile = coverStore.persistentCoverFile(
          storageDirectoryName: folder, fileName: baseFileName)
        if isNonemptyCoverFile(cachedFile) { return cachedFile }
        if let legacy = findLegacyCachedCover(
          storage: storage, baseFileName: baseFileName, legacyBaseFileNames: legacyBaseFileNames)
        {
          return legacy.file
        }
        guard let legacyDirectory = storage.legacyDirectoryName else { return nil }
        return try await coverStore.moveLegacyCoverIfPresent(
          storageDirectoryName: folder, fileName: baseFileName, legacyDirectoryName: legacyDirectory)
      }
      if let source, let revision = CoverFileRevision(source) {
        if let thumbnail = try await ensureThumbnailOrOriginal(
          sourceFile: source, thumbnailDirectory: directory, thumbnailName: name,
          variant: variant, checkCurrent: checkCurrent) { return thumbnail }
        try await discard(source, revision, folder, checkCurrent)
      }
      let key = textKey(baseFileName)
      let damaged = LibraryCoverThumbnailError(message: "Unable to decode cover.")
      try checkCurrent()
      if damagedDownloads.withLock({ $0[textKey(folder)]?.contains(key) == true }) { throw damaged }
      let original: URL
      let downloadedRevision: CoverFileRevision?
      do {
        // Stage outside both indexed folders, on the same volume as the final rename.
        let staging = coverStore.stagingDirectory.appendingPathComponent(UUID().uuidString + ".cover")
        defer { try? FileManager.default.removeItem(at: staging) }
        try await downloadOriginal(staging)
        downloadedRevision = CoverFileRevision(staging)
        original = try await coverStore.withStorageLock(storageDirectoryName: folder) { [self] in
          try checkCurrent()
          let cachedFile = coverStore.persistentCoverFile(
            storageDirectoryName: folder, fileName: baseFileName)
          // A stored document may have backfilled the original during the download.
          if !isNonemptyCoverFile(cachedFile) {
            try staging.moveReplacing(target: cachedFile)
          }
          coverStore.recordPersistentCoverFile(
            storageDirectoryName: folder, fileName: baseFileName, file: cachedFile)
          return cachedFile
        }
      }
      let revision = CoverFileRevision(original)
      if let thumbnail = try await ensureThumbnailOrOriginal(
        sourceFile: original, thumbnailDirectory: directory, thumbnailName: name,
        variant: variant, checkCurrent: checkCurrent,
        freshDownload: revision == downloadedRevision ? revision : nil) { return thumbnail }
      try damagedDownloads.withLock { marks in
        try checkCurrent()
        marks[textKey(folder), default: []].insert(key)
      }
      if let revision { try await discard(original, revision, folder, checkCurrent) }
      throw damaged
    }
  }
  private func discard(
    _ file: URL, _ failed: CoverFileRevision, _ folder: String, _ checkCurrent: @Sendable () throws -> Void
  ) async throws {
    try await coverStore.withStorageLock(storageDirectoryName: folder) { [self] in
      try checkCurrent()
      guard CoverFileRevision(file) == failed else { return }
      try FileManager.default.removeItem(at: file)
      // Drop the stale indexed hint even if the replacement download fails.
      _ = coverStore.cachedThumbnailFile(thumbnailDirectoryName: folder, fileName: file.lastPathComponent)
    }
  }
  @concurrent public func warmCacheIndexes(
    storage: RemoteCoverStorageDirectory,
    variants: [LibraryCoverVariant] = LibraryCoverVariant.allCases
  ) async throws {
    let directories = distinctText(
      variants.map {
        thumbnailDirectoryName(storageDirectoryName: storage.storageDirectoryName, variant: $0)
      })
    try await coverStore.deleteStorageDirectoriesWithPrefix(
      prefix: thumbnailDirectoryPrefix(storageDirectoryName: storage.storageDirectoryName),
      keep: directories)
    // The thumbnails are what the screens draw, so the originals come last.
    for directory in directories {
      try await coverStore.warmStorageDirectoryIndex(storageDirectoryName: directory)
    }
    try await coverStore.warmStorageDirectoryIndex(
      storageDirectoryName: storage.storageDirectoryName,
      legacyDirectoryName: storage.legacyDirectoryName)
  }
  @concurrent public func clearCachedCovers(
    storage: RemoteCoverStorageDirectory,
    variants: [LibraryCoverVariant] = LibraryCoverVariant.allCases
  ) async throws {
    defer { decoded.clear() }
    try await coverStore.clearStorageDirectory(
      storageDirectoryName: storage.storageDirectoryName,
      legacyDirectoryName: storage.legacyDirectoryName,
      additionalStorageDirectories: distinctText(
        variants.map {
          thumbnailDirectoryName(storageDirectoryName: storage.storageDirectoryName, variant: $0)
        }))
    damagedDownloads.withLock { $0[textKey(storage.storageDirectoryName)] = nil }
    partialDownloads.withLock { entries in
      entries = entries.filter {
        !textEquals($0.key.deletingLastPathComponent().lastPathComponent, storage.storageDirectoryName)
      }
    }
  }
  private func ensureThumbnailOrOriginal(
    sourceFile: URL, thumbnailDirectory: String, thumbnailName: String,
    variant: LibraryCoverVariant, checkCurrent: @Sendable () throws -> Void,
    freshDownload: CoverFileRevision? = nil
  ) async throws -> URL? {
    let accepted = canDecode(sourceFile)
    // For a fresh download, making the requested thumbnail is the final decode test.
    guard accepted || freshDownload != nil else { return nil }
    let staging = coverStore.stagingDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
    defer { try? FileManager.default.removeItem(at: staging) }
    guard try await thumbnailGenerator.ensureThumbnail(
      sourceFile: sourceFile, destinationFile: staging, variant: variant) != nil
    else {
      try checkCurrent()
      return nil
    }
    // Only publication needs to exclude repairs, clears and index scans.
    return try await coverStore.withStorageLock(storageDirectoryName: thumbnailDirectory) { [self] in
      try checkCurrent()
      let destinationThumbnailFile = coverStore.thumbnailCoverFile(
        thumbnailDirectoryName: thumbnailDirectory, fileName: thumbnailName)
      if !isNonemptyCoverFile(destinationThumbnailFile) {
        try staging.moveReplacing(target: destinationThumbnailFile)
      }
      coverStore.recordThumbnailFile(
        thumbnailDirectoryName: thumbnailDirectory, fileName: thumbnailName,
        file: destinationThumbnailFile)
      if !accepted, let freshDownload {
        partialDownloads.withLock { $0[sourceFile] = freshDownload }
      }
      return destinationThumbnailFile
    }
  }
  private func findLegacyCachedCover(
    storage: RemoteCoverStorageDirectory, baseFileName: String, legacyBaseFileNames: [String]
  ) -> CachedRemoteCoverFile? {
    for name in legacyBaseFileNames where !textEquals(name, baseFileName) {
      if let file = coverStore.cachedCoverFile(
        storageDirectoryName: storage.storageDirectoryName, fileName: name,
        legacyDirectoryName: storage.legacyDirectoryName)
      {
        return file
      }
    }
    return nil
  }
}
