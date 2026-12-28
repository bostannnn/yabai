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
  private let validated = Mutex([URL: CoverFileRevision]())
  private let damagedDownloads = Mutex(Set<URL>())

  // Only the off-main lookup probes images. The display hint stays memory-only.
  private func canDecode(_ file: URL) -> Bool {
    guard let revision = CoverFileRevision(file) else { return false }
    if validated.withLock({ $0[file] == revision }) { return true }
    guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
      CGImageSourceCreateThumbnailAtIndex(source, 0, [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceThumbnailMaxPixelSize: 16,
        kCGImageSourceShouldCacheImmediately: true,
      ] as CFDictionary) != nil, CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete
    else { return false }
    validated.withLock {
      if $0.count >= 4096 { $0.removeAll(keepingCapacity: true) }
      $0[file] = revision
    }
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
      let key = coverStore.filesDirectory.appendingPathComponent(folder).appendingPathComponent(baseFileName)
      let damaged = LibraryCoverThumbnailError(message: "Unable to decode cover.")
      try checkCurrent()
      if damagedDownloads.withLock({ $0.contains(key) }) { throw damaged }
      let original: URL
      do {
        // Stage outside both indexed folders, on the same volume as the final rename.
        let staging = coverStore.stagingDirectory.appendingPathComponent(UUID().uuidString + ".cover")
        defer { try? FileManager.default.removeItem(at: staging) }
        try await downloadOriginal(staging)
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
        variant: variant, checkCurrent: checkCurrent) { return thumbnail }
      try checkCurrent()
      _ = damagedDownloads.withLock { $0.insert(key) }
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
  }
  private func ensureThumbnailOrOriginal(
    sourceFile: URL, thumbnailDirectory: String, thumbnailName: String,
    variant: LibraryCoverVariant, checkCurrent: @Sendable () throws -> Void
  ) async throws -> URL? {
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
