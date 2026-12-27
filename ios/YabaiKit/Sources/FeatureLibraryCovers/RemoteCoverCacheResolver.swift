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
    let cachedFile = coverStore.persistentCoverFile(
      storageDirectoryName: storage.storageDirectoryName, fileName: baseFileName)
    let directory = thumbnailDirectoryName(
      storageDirectoryName: storage.storageDirectoryName, variant: variant)
    let name = thumbnailFileName(baseFileName: baseFileName, variant: variant)
    let thumbnailFile = coverStore.thumbnailCoverFile(
      thumbnailDirectoryName: directory, fileName: name)
    if let existing = coverStore.cachedThumbnailFile(
      thumbnailDirectoryName: directory, fileName: name)
    {
      return existing
    }
    @Sendable func ensure(_ source: URL) async throws -> URL {
      try await self.ensureThumbnailOrOriginal(
        sourceFile: source, thumbnailDirectory: directory, thumbnailName: name,
        destinationThumbnailFile: thumbnailFile, variant: variant)
    }
    if isNonemptyCoverFile(cachedFile) { return try await ensure(cachedFile) }
    if let legacy = findLegacyCachedCover(
      storage: storage, baseFileName: baseFileName, legacyBaseFileNames: legacyBaseFileNames)
    {
      return try await ensure(legacy.file)
    }
    return try await coverStore.withStorageLock(storageDirectoryName: storage.storageDirectoryName)
    {
      if let legacyDirectory = storage.legacyDirectoryName,
        let migrated = try await self.coverStore.moveLegacyCoverIfPresent(
          storageDirectoryName: storage.storageDirectoryName, fileName: baseFileName,
          legacyDirectoryName: legacyDirectory), isNonemptyCoverFile(migrated)
      {
        return try await ensure(migrated)
      }
      if isNonemptyCoverFile(cachedFile) { return try await ensure(cachedFile) }
      if let legacy = self.findLegacyCachedCover(
        storage: storage, baseFileName: baseFileName, legacyBaseFileNames: legacyBaseFileNames)
      {
        return try await ensure(legacy.file)
      }
      try await downloadOriginal(cachedFile)
      self.coverStore.recordPersistentCoverFile(
        storageDirectoryName: storage.storageDirectoryName, fileName: baseFileName, file: cachedFile
      )
      return try await ensure(cachedFile)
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
    destinationThumbnailFile: URL, variant: LibraryCoverVariant
  ) async throws -> URL {
    // Generation uses a deterministic staging name. Serialize it with index sweeps
    // and repairs for this variant, including simultaneous shelf preview/row requests.
    return try await coverStore.withStorageLock(storageDirectoryName: thumbnailDirectory) { [self] in
      let generated = try await thumbnailGenerator.ensureThumbnail(
        sourceFile: sourceFile, destinationFile: destinationThumbnailFile, variant: variant)
      if let generated {
        coverStore.recordThumbnailFile(
          thumbnailDirectoryName: thumbnailDirectory, fileName: thumbnailName, file: generated)
      }
      return generated ?? sourceFile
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
