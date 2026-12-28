import Foundation
import Synchronization
import Testing

@testable import DataRepository
@testable import FeatureLibraryCovers

private let STORAGE_DIRECTORY = "remote-cover-store-test"
private let LEGACY_DIRECTORY = "remote-cover-store-test-legacy"
private let THUMBNAIL_DIRECTORY = "remote-cover-store-test-thumbnails"
private let FILE_NAME = "issue-1.cover"
private let LEGACY_ONLY_FILE_NAME = "issue-2.cover"
struct PersistentRemoteCoverStoreTest {
  @Test func clearReportsDeletionFailureAndKeepsSurvivingFilesVisible() async throws {
    let files = CoverTestFiles()
    let store = files.store
    let directory = files.files.appendingPathComponent(STORAGE_DIRECTORY)
    let file = directory.appendingPathComponent(FILE_NAME)
    try files.write(file)
    try await store.warmStorageDirectoryIndex(storageDirectoryName: STORAGE_DIRECTORY)
    let manager = FileManager.default
    try manager.setAttributes([.posixPermissions: 0o555], ofItemAtPath: directory.path)
    defer { try? manager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path) }
    await #expect(throws: (any Error).self) {
      try await store.clearStorageDirectory(storageDirectoryName: STORAGE_DIRECTORY)
    }
    #expect(store.cachedCoverFile(storageDirectoryName: STORAGE_DIRECTORY, fileName: FILE_NAME)?.file == file)
  }

  @Test("cached cover lookup can discover unwarmed legacy file and move still migrates it")
  func migrate() async throws {
    let files = CoverTestFiles()
    let store = files.store
    let bytes = Data([1, 2, 3, 4])
    let legacy = files.cache.appendingPathComponent(LEGACY_DIRECTORY).appendingPathComponent(
      FILE_NAME)
    try files.write(legacy, bytes)
    let cached = try #require(
      store.cachedCoverFile(
        storageDirectoryName: STORAGE_DIRECTORY, fileName: FILE_NAME,
        legacyDirectoryName: LEGACY_DIRECTORY))
    #expect(!cached.isPersistent && cached.file == legacy)
    let migrated = try #require(
      try await store.moveLegacyCoverIfPresent(
        storageDirectoryName: STORAGE_DIRECTORY, fileName: FILE_NAME,
        legacyDirectoryName: LEGACY_DIRECTORY))
    #expect(isNonemptyCoverFile(migrated))
    #expect(
      migrated.deletingLastPathComponent().path
        == files.files.appendingPathComponent(STORAGE_DIRECTORY).path)
    #expect(!FileManager.default.fileExists(atPath: legacy.path))
    #expect(try Data(contentsOf: migrated) == bytes)
  }
  @Test("cached thumbnail lookup can discover unwarmed file immediately") func unwarmedThumbnail()
    async throws
  {
    let files = CoverTestFiles()
    let store = files.store
    let file = files.files.appendingPathComponent(THUMBNAIL_DIRECTORY).appendingPathComponent(
      FILE_NAME)
    try files.write(file, Data([7, 7, 7]))
    #expect(
      store.cachedThumbnailFile(thumbnailDirectoryName: THUMBNAIL_DIRECTORY, fileName: FILE_NAME)
        == file)
    try await store.warmStorageDirectoryIndex(storageDirectoryName: THUMBNAIL_DIRECTORY)
    #expect(
      store.cachedThumbnailFile(thumbnailDirectoryName: THUMBNAIL_DIRECTORY, fileName: FILE_NAME)
        == file)
  }
  /// The first covers after opening the app may not wait for the whole folder to be read.
  @Test func displayFindsAnUnreadFolderAndThenTrustsMemory() async throws {
    let files = CoverTestFiles()
    let store = files.store
    let folder = files.files.appendingPathComponent(THUMBNAIL_DIRECTORY)
    let file = folder.appendingPathComponent(FILE_NAME)
    func shown(_ name: String) -> URL? {
      store.indexedThumbnailFile(thumbnailDirectoryName: THUMBNAIL_DIRECTORY, fileName: name)
    }
    #expect(shown(FILE_NAME) == nil)
    try files.write(file, Data([7, 7, 7]))
    #expect(shown(FILE_NAME) == file)
    try await store.warmStorageDirectoryIndex(storageDirectoryName: THUMBNAIL_DIRECTORY)
    #expect(shown(FILE_NAME) == file)
    try files.write(folder.appendingPathComponent("later.jpg"), Data([7]))
    #expect(shown("later.jpg") == nil)
  }
  @Test("warmStorageDirectoryIndex indexes existing persistent and legacy covers") func warm()
    async throws
  {
    let files = CoverTestFiles()
    let store = files.store
    let persistent = files.files.appendingPathComponent(STORAGE_DIRECTORY).appendingPathComponent(
      FILE_NAME)
    let legacy = files.cache.appendingPathComponent(LEGACY_DIRECTORY).appendingPathComponent(
      LEGACY_ONLY_FILE_NAME)
    try files.write(persistent, Data([9, 8, 7]))
    try files.write(legacy, Data([4, 5, 6]))
    try await store.warmStorageDirectoryIndex(
      storageDirectoryName: STORAGE_DIRECTORY, legacyDirectoryName: LEGACY_DIRECTORY)
    let cached = try #require(
      store.cachedCoverFile(
        storageDirectoryName: STORAGE_DIRECTORY, fileName: FILE_NAME,
        legacyDirectoryName: LEGACY_DIRECTORY))
    let fallback = try #require(
      store.cachedCoverFile(
        storageDirectoryName: STORAGE_DIRECTORY, fileName: LEGACY_ONLY_FILE_NAME,
        legacyDirectoryName: LEGACY_DIRECTORY))
    #expect(cached.isPersistent && cached.file == persistent)
    #expect(!fallback.isPersistent && fallback.file == legacy)
  }
  @Test("clearStorageDirectory waits for in flight storage work") func clearWaits() async throws {
    let files = CoverTestFiles()
    let store = files.store
    let entered = CoverGate()
    let release = CoverGate()
    let clearStarted = CoverGate()
    let done = Mutex(false)
    let held = Task {
      try await store.withStorageLock(storageDirectoryName: STORAGE_DIRECTORY) {
        await entered.open()
        await release.wait()
      }
    }
    await entered.wait()
    let clear = Task {
      await clearStarted.open()
      try await store.clearStorageDirectory(
        storageDirectoryName: STORAGE_DIRECTORY, legacyDirectoryName: LEGACY_DIRECTORY)
      done.withLock { $0 = true }
    }
    await clearStarted.wait()
    // Observe the actual lock queue, not a timing delay.
    let mutex = store.storageMutex(STORAGE_DIRECTORY)
    while mutex.queuedWaiterCount == 0 { await Task.yield() }
    #expect(!done.withLock { $0 })
    await release.open()
    try await clear.value
    try await held.value
    #expect(done.withLock { $0 })
  }
  @Test("Added: warm indexes only nonempty files and suppresses unrecorded new files")
  func addedIndex() async throws {
    let files = CoverTestFiles()
    let store = files.store
    let directory = files.files.appendingPathComponent("covers")
    try files.write(directory.appendingPathComponent("good"))
    try files.write(directory.appendingPathComponent("empty"), Data())
    try FileManager.default.createDirectory(
      at: directory.appendingPathComponent("folder"), withIntermediateDirectories: true)
    try await store.warmStorageDirectoryIndex(storageDirectoryName: "covers")
    #expect(store.cachedCoverFile(storageDirectoryName: "covers", fileName: "good") != nil)
    #expect(store.cachedCoverFile(storageDirectoryName: "covers", fileName: "empty") == nil)
    #expect(store.cachedCoverFile(storageDirectoryName: "covers", fileName: "folder") == nil)
    let late = directory.appendingPathComponent("late")
    try files.write(late)
    #expect(store.cachedCoverFile(storageDirectoryName: "covers", fileName: "late") == nil)
    store.recordPersistentCoverFile(storageDirectoryName: "covers", fileName: "late", file: late)
    #expect(store.cachedCoverFile(storageDirectoryName: "covers", fileName: "late")?.file == late)
  }
  @Test("Added: persistent miss falls back to legacy cache directory") func addedLegacyFallback()
    async throws
  {
    let files = CoverTestFiles()
    let store = files.store
    let file = files.cache.appendingPathComponent("old/cover")
    try files.write(file)
    try await store.warmStorageDirectoryIndex(
      storageDirectoryName: "new", legacyDirectoryName: "old")
    #expect(
      store.cachedCoverFile(
        storageDirectoryName: "new", fileName: "cover", legacyDirectoryName: "old")
        == CachedRemoteCoverFile(file: file, isPersistent: false))
  }
  @Test("Added: prefix deletion removes only matching folders") func addedPrefix() async throws {
    let files = CoverTestFiles()
    let store = files.store
    for name in ["covers-thumbs-old", "covers-thumbs-keep", "unrelated"] {
      try files.write(files.files.appendingPathComponent(name).appendingPathComponent("cover"))
    }
    try files.write(files.files.appendingPathComponent("covers-thumbs-file"))
    try await store.deleteStorageDirectoriesWithPrefix(
      prefix: "covers-thumbs-", keep: ["covers-thumbs-keep"])
    #expect(
      !FileManager.default.fileExists(
        atPath: files.files.appendingPathComponent("covers-thumbs-old").path))
    for name in ["covers-thumbs-keep", "unrelated", "covers-thumbs-file"] {
      #expect(FileManager.default.fileExists(atPath: files.files.appendingPathComponent(name).path))
    }
  }
  @Test("Added: concurrent storage calls serialize one directory") func addedSerialization()
    async throws
  {
    let files = CoverTestFiles()
    let store = files.store
    let inside = Mutex(0)
    let peak = Mutex(0)
    try await withThrowingTaskGroup(of: Void.self) { group in
      for _ in 0..<32 {
        group.addTask {
          try await store.withStorageLock(storageDirectoryName: "same") {
            let active = inside.withLock {
              $0 += 1
              return $0
            }
            peak.withLock { $0 = max($0, active) }
            await Task.yield()
            inside.withLock { $0 -= 1 }
          }
        }
      }
      try await group.waitForAll()
    }
    #expect(peak.withLock { $0 } == 1)
    #expect(inside.withLock { $0 } == 0)
  }
}

struct PersistentRemoteCoverStoreAddedFailureTest {
  @Test("Added: failed legacy migration preserves a nonempty destination directory")
  func nonemptyDestination() async throws {
    let files = CoverTestFiles()
    let store = files.store
    let legacy = files.cache.appendingPathComponent("old/cover")
    let child = files.files.appendingPathComponent("new/cover/child")
    try files.write(legacy)
    try files.write(child, Data([8]))
    #expect(
      try await store.moveLegacyCoverIfPresent(
        storageDirectoryName: "new", fileName: "cover", legacyDirectoryName: "old") == legacy)
    #expect(try Data(contentsOf: child) == Data([8]))
    #expect(isNonemptyCoverFile(legacy))
  }
  @Test("Added: cancelled lock waiter never executes its block") func cancellation() async throws {
    let files = CoverTestFiles()
    let store = files.store
    let entered = CoverGate()
    let release = CoverGate()
    let called = Mutex(false)
    let held = Task {
      try await store.withStorageLock(storageDirectoryName: "cancel") {
        await entered.open()
        await release.wait()
      }
    }
    await entered.wait()
    let waiter = Task {
      try await store.withStorageLock(storageDirectoryName: "cancel") {
        called.withLock { $0 = true }
      }
    }
    while store.storageMutex("cancel").queuedWaiterCount == 0 { await Task.yield() }
    waiter.cancel()
    do {
      try await waiter.value
      Issue.record("Expected cancellation")
    } catch { #expect(error is CancellationError) }
    await release.open()
    try await held.value
    #expect(!called.withLock { $0 })
  }
}
