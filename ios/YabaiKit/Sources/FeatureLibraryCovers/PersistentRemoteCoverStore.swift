import CoreModel
import Darwin
import DataRepository
import Foundation
import Synchronization

public struct CachedRemoteCoverFile: Hashable, Sendable {
  public let file: URL
  public let isPersistent: Bool
  public init(file: URL, isPersistent: Bool) {
    self.file = file
    self.isPersistent = isPersistent
  }
}

/// Single-file checks use the same criteria as the bulk directory listing.
internal func isNonemptyCoverFile(_ file: URL) -> Bool { isNonemptyRegularFile(file) }

public final class PersistentRemoteCoverStore: Sendable {
  // Identity prevents a failed validation from evicting a newer write at the same path.
  private final class IndexedFile: Sendable {
    let url: URL
    init(_ url: URL) { self.url = url }
  }
  private struct State {
    var mutexes: [[UInt16]: AsyncMutex] = [:]
    var covers: [[UInt16]: [[UInt16]: (mutex: AsyncMutex, users: Int)]] = [:]
    var persistent: [[UInt16]: [[UInt16]: IndexedFile]] = [:]
    var legacy: [[UInt16]: [[UInt16]: URL]] = [:]
    var warmed = Set<[UInt16]>()
    var warmedLegacy = Set<[UInt16]>()
  }
  private let state = Mutex(State())
  // A second store for the same cache must wait for the first sweep and leave live files alone.
  private static let sweptCaches = Mutex(Set<String>())
  let stagingDirectory: URL
  let filesDirectory: URL
  private let cacheDirectory: URL
  private let onIndex: (@Sendable (URL) -> Void)?
  public convenience init(filesDirectory: URL, cacheDirectory: URL) {
    self.init(filesDirectory: filesDirectory, cacheDirectory: cacheDirectory, onIndex: nil)
  }
  init(filesDirectory: URL, cacheDirectory: URL, onIndex: (@Sendable (URL) -> Void)?) {
    self.onIndex = onIndex
    self.filesDirectory = filesDirectory
    self.cacheDirectory = cacheDirectory
    stagingDirectory = cacheDirectory.appendingPathComponent("remote-cover-staging", isDirectory: true)
    let manager = FileManager.default
    try? manager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    let root = cacheDirectory.resolvingSymlinksInPath().path
    Self.sweptCaches.withLock { swept in
      if swept.insert(root).inserted {
        try? manager.removeItem(at: stagingDirectory)
      }
      try? manager.createDirectory(at: stagingDirectory, withIntermediateDirectories: true)
    }
  }
  public func cachedCoverFile(
    storageDirectoryName: String, fileName: String, legacyDirectoryName: String? = nil
  ) -> CachedRemoteCoverFile? {
    if let file = cachedThumbnailFile(
      thumbnailDirectoryName: storageDirectoryName, fileName: fileName)
    {
      return CachedRemoteCoverFile(file: file, isPersistent: true)
    }
    guard let legacyDirectoryName else { return nil }
    let key = textKey(legacyDirectoryName)
    let (indexed, warmed) = state.withLock {
      ($0.legacy[key]?[textKey(fileName)], $0.warmedLegacy.contains(key))
    }
    if let indexed, isNonemptyCoverFile(indexed) {
      return CachedRemoteCoverFile(file: indexed, isPersistent: false)
    }
    let file = legacyStorageDirectory(legacyDirectoryName).appendingPathComponent(fileName)
    return !warmed && isNonemptyCoverFile(file)
      ? CachedRemoteCoverFile(file: file, isPersistent: false) : nil
  }
  /// A display hint. Once the folder has been read, memory alone answers. Until then it looks for this one file,
  /// or the first covers after opening the app would wait for thousands of others.
  func indexedThumbnailFile(thumbnailDirectoryName: String, fileName: String) -> URL? {
    let key = textKey(thumbnailDirectoryName), name = textKey(fileName)
    let (indexed, warmed) = state.withLock { ($0.persistent[key]?[name], $0.warmed.contains(key)) }
    if let indexed { return indexed.url }
    return warmed ? nil : cachedThumbnailFile(thumbnailDirectoryName: thumbnailDirectoryName, fileName: fileName)
  }
  public func cachedThumbnailFile(thumbnailDirectoryName: String, fileName: String) -> URL? {
    let key = textKey(thumbnailDirectoryName), name = textKey(fileName)
    let (indexed, warmed) = state.withLock {
      ($0.persistent[key]?[name], $0.warmed.contains(key))
    }
    if let indexed {
      if isNonemptyCoverFile(indexed.url) { return indexed.url }
      state.withLock {
        if $0.persistent[key]?[name] === indexed { $0.persistent[key]?[name] = nil }
      }
    }
    guard !warmed else { return nil }
    let file = existingStorageDirectory(thumbnailDirectoryName).appendingPathComponent(fileName)
    guard isNonemptyCoverFile(file) else { return nil }
    // A targeted cold-start lookup can seed the display index before the full scan.
    state.withLock {
      if !$0.warmed.contains(key), $0.persistent[key]?[name] == nil {
        $0.persistent[key, default: [:]][name] = IndexedFile(file)
      }
    }
    return file
  }
  public func persistentCoverFile(storageDirectoryName: String, fileName: String) -> URL {
    storageDirectory(storageDirectoryName).appendingPathComponent(fileName)
  }
  public func thumbnailCoverFile(thumbnailDirectoryName: String, fileName: String) -> URL {
    storageDirectory(thumbnailDirectoryName).appendingPathComponent(fileName)
  }
  public func withStorageLock<T: Sendable>(
    storageDirectoryName: String, block: @Sendable () async throws -> T
  ) async throws -> T {
    try await storageMutex(storageDirectoryName).withLock(block)
  }
  // All variants share the original. Count queued callers too, so the last one
  // releases the entry even when a waiter is cancelled.
  func withCoverLock<T: Sendable>(
    storageDirectoryName: String, fileName: String,
    block: @Sendable (_ checkCurrent: @Sendable () throws -> Void) async throws -> T
  ) async throws -> T {
    let folder = textKey(storageDirectoryName), name = textKey(fileName)
    let mutex = state.withLock { state in
      var entry = state.covers[folder]?[name] ?? (mutex: AsyncMutex(), users: 0)
      entry.users += 1
      state.covers[folder, default: [:]][name] = entry
      return entry.mutex
    }
    defer {
      state.withLock { state in
        guard let entry = state.covers[folder]?[name], entry.mutex === mutex else { return }
        if entry.users == 1 {
          state.covers[folder]?[name] = nil
        } else {
          state.covers[folder]?[name]?.users -= 1
        }
      }
    }
    return try await mutex.withLock {
      try await block {
        try Task.checkCancellation()
        guard self.activeCoverMutex(folder: folder, name: name) === mutex
        else { throw CancellationError() }
      }
    }
  }
  func activeCoverMutex(folder: [UInt16], name: [UInt16]) -> AsyncMutex? {
    state.withLock { $0.covers[folder]?[name]?.mutex }
  }
  @concurrent public func warmStorageDirectoryIndex(
    storageDirectoryName: String, legacyDirectoryName: String? = nil
  ) async throws {
    try await withStorageLock(storageDirectoryName: storageDirectoryName) {
      let indexed = self.indexFiles(self.existingStorageDirectory(storageDirectoryName))
        .mapValues(IndexedFile.init)
      try Task.checkCancellation()
      self.state.withLock {
        $0.persistent[textKey(storageDirectoryName)] = indexed
        $0.warmed.insert(textKey(storageDirectoryName))
      }
      if let legacyDirectoryName {
        let legacy = self.indexFiles(self.legacyStorageDirectory(legacyDirectoryName))
        self.state.withLock {
          $0.legacy[textKey(legacyDirectoryName)] = legacy
          $0.warmedLegacy.insert(textKey(legacyDirectoryName))
        }
      }
    }
    try Task.checkCancellation()
  }
  @concurrent public func deleteStorageDirectoriesWithPrefix(prefix: String, keep: [String])
    async throws
  {
    try Task.checkCancellation()
    let kept = ModelStringSet(keep)
    for directory in listFiles(filesDirectory) {
      var isDirectory: ObjCBool = false
      guard FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory),
        isDirectory.boolValue,
        literalPrefix(directory.lastPathComponent, prefix),
        !kept.contains(directory.lastPathComponent)
      else { continue }
      try? FileManager.default.removeItem(at: directory)
      state.withLock {
        $0.persistent.removeValue(forKey: textKey(directory.lastPathComponent))
        $0.warmed.remove(textKey(directory.lastPathComponent))
      }
    }
    try Task.checkCancellation()
  }
  @concurrent public func moveLegacyCoverIfPresent(
    storageDirectoryName: String, fileName: String, legacyDirectoryName: String
  ) async throws -> URL? {
    try Task.checkCancellation()
    let destination = persistentCoverFile(
      storageDirectoryName: storageDirectoryName, fileName: fileName)
    if isNonemptyCoverFile(destination) {
      recordPersistentCoverFile(
        storageDirectoryName: storageDirectoryName, fileName: fileName, file: destination)
      return destination
    }
    let legacyFile = legacyStorageDirectory(legacyDirectoryName).appendingPathComponent(fileName)
    guard isNonemptyCoverFile(legacyFile) else { return nil }
    try? FileManager.default.createDirectory(
      at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
    var moved = rename(legacyFile.path, destination.path) == 0
    if !moved {
      do {
        try Task.checkCancellation()
        // copyTo(overwrite=true) replaces an existing empty destination as well.
        if FileManager.default.fileExists(atPath: destination.path) {
          // Kotlin File.delete does not recursively remove a destination directory.
          guard remove(destination.path) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
          }
        }
        try FileManager.default.copyItem(at: legacyFile, to: destination)
        try? FileManager.default.removeItem(at: legacyFile)
        moved = true
      } catch {
        if error is CancellationError { throw error }
        try Task.checkCancellation()
        moved = false
      }
    }
    if moved && isNonemptyCoverFile(destination) {
      recordPersistentCoverFile(
        storageDirectoryName: storageDirectoryName, fileName: fileName, file: destination)
      _ = state.withLock {
        $0.legacy[textKey(legacyDirectoryName)]?.removeValue(forKey: textKey(fileName))
      }
      return destination
    }
    guard isNonemptyCoverFile(legacyFile) else { return nil }
    state.withLock {
      $0.legacy[textKey(legacyDirectoryName), default: [:]][textKey(fileName)] = legacyFile
    }
    return legacyFile
  }
  public func recordPersistentCoverFile(storageDirectoryName: String, fileName: String, file: URL) {
    guard isNonemptyCoverFile(file) else { return }
    state.withLock {
      $0.persistent[textKey(storageDirectoryName), default: [:]][textKey(fileName)] = IndexedFile(file)
    }
  }
  public func recordThumbnailFile(thumbnailDirectoryName: String, fileName: String, file: URL) {
    recordPersistentCoverFile(
      storageDirectoryName: thumbnailDirectoryName, fileName: fileName, file: file)
  }
  @concurrent public func clearStorageDirectory(
    storageDirectoryName: String, legacyDirectoryName: String? = nil,
    additionalStorageDirectories: [String] = []
  ) async throws {
    try await withStorageLock(storageDirectoryName: storageDirectoryName) {
      // Invalidate before touching any folder. An old thumbnail already committing
      // holds its variant lock, so the removal below will run after it.
      self.state.withLock { $0.covers[textKey(storageDirectoryName)] = nil }
      try self.removeCacheDirectory(self.existingStorageDirectory(storageDirectoryName))
      if let legacyDirectoryName {
        try self.removeCacheDirectory(self.legacyStorageDirectory(legacyDirectoryName))
      }
      self.state.withLock {
        $0.persistent[textKey(storageDirectoryName)] = [:]
        $0.warmed.insert(textKey(storageDirectoryName))
        if let legacyDirectoryName {
          $0.legacy[textKey(legacyDirectoryName)] = [:]
          $0.warmedLegacy.insert(textKey(legacyDirectoryName))
        }
      }
      for name in additionalStorageDirectories where !textEquals(name, storageDirectoryName) {
        try await self.withStorageLock(storageDirectoryName: name) {
          try self.removeCacheDirectory(self.existingStorageDirectory(name))
          self.state.withLock {
            $0.persistent[textKey(name)] = [:]
            $0.warmed.insert(textKey(name))
          }
        }
      }
    }
    try Task.checkCancellation()
  }
  private func removeCacheDirectory(_ directory: URL) throws {
    do { try FileManager.default.removeItem(at: directory) }
    catch CocoaError.fileNoSuchFile { return }
  }
  internal func storageMutex(_ name: String) -> AsyncMutex {
    state.withLock {
      let key = textKey(name)
      if let existing = $0.mutexes[key] { return existing }
      let mutex = AsyncMutex()
      $0.mutexes[key] = mutex
      return mutex
    }
  }
  private func listFiles(_ directory: URL) -> [URL] {
    // FileManager may canonicalize /var to /private/var. File.listFiles keeps its parent path.
    let children =
      (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil))
      ?? []
    return children.map { directory.appendingPathComponent($0.lastPathComponent) }
  }
  private func indexFiles(_ directory: URL) -> [[UInt16]: URL] {
    onIndex?(directory)
    var files: [[UInt16]: URL] = [:]
    for name in nonemptyRegularFileNames(directory) {
      files[textKey(name)] = directory.appendingPathComponent(name, isDirectory: false)
    }
    return files
  }
  private func storageDirectory(_ name: String) -> URL {
    let directory = existingStorageDirectory(name)
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory
  }
  private func existingStorageDirectory(_ name: String) -> URL {
    filesDirectory.appendingPathComponent(name)
  }
  private func legacyStorageDirectory(_ name: String) -> URL {
    cacheDirectory.appendingPathComponent(name)
  }
}
