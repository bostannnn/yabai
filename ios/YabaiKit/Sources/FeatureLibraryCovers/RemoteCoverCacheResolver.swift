import CoreModel
import Foundation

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
    if let file = coverStore.cachedThumbnailFile(thumbnailDirectoryName: directory, fileName: name)
    {
      return CachedCoverAsset(file: file, isPersistent: true, matchesRequestedVariant: true)
    }
    let cached =
      coverStore.cachedCoverFile(
        storageDirectoryName: storage.storageDirectoryName, fileName: baseFileName,
        legacyDirectoryName: storage.legacyDirectoryName)
      ?? findLegacyCachedCover(
        storage: storage, baseFileName: baseFileName, legacyBaseFileNames: legacyBaseFileNames())
    return cached.map {
      CachedCoverAsset(file: $0.file, isPersistent: $0.isPersistent, matchesRequestedVariant: false)
    }
  }
  @concurrent public func resolveCoverFile(
    storage: RemoteCoverStorageDirectory, baseFileName: String, variant: LibraryCoverVariant,
    legacyBaseFileNames: [String] = [], downloadOriginal: @Sendable (URL) async throws -> Void
  ) async throws -> URL {
    let directory = thumbnailDirectoryName(
      storageDirectoryName: storage.storageDirectoryName, variant: variant)
    let name = thumbnailFileName(baseFileName: baseFileName, variant: variant)
    if let existing = coverStore.cachedThumbnailFile(
      thumbnailDirectoryName: directory, fileName: name)
    {
      return existing
    }
    let folder = storage.storageDirectoryName
    return try await coverStore.withCoverLock(storageDirectoryName: folder, fileName: baseFileName) {
      [self] checkCurrent in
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
      let original: URL
      if let source {
        // A previous request for this original may have filled the cache while we waited.
        if let existing = coverStore.cachedThumbnailFile(
          thumbnailDirectoryName: directory, fileName: name)
        {
          return existing
        }
        original = source
      } else {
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
      return try await ensureThumbnailOrOriginal(
        sourceFile: original, thumbnailDirectory: directory, thumbnailName: name,
        variant: variant, checkCurrent: checkCurrent)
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
  ) async throws -> URL {
    let staging = coverStore.stagingDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
    defer { try? FileManager.default.removeItem(at: staging) }
    guard try await thumbnailGenerator.ensureThumbnail(
      sourceFile: sourceFile, destinationFile: staging, variant: variant) != nil
    else {
      try checkCurrent()
      return sourceFile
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
