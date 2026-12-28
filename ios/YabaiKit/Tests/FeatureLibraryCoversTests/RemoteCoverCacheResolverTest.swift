import CoreModel
import Foundation
import Synchronization
import Testing

@testable import DataRepository
@testable import FeatureLibraryCovers

private let STORAGE = RemoteCoverStorageDirectory(
  storageDirectoryName: "resolver-cover-store-test",
  legacyDirectoryName: "resolver-cover-store-test-legacy")
struct RemoteCoverCacheResolverTest {
  @Test func startupIndexesEachCoverFolderOnce() async throws {
    let files = CoverTestFiles()
    let visits = Mutex<[String]>([])
    let store = PersistentRemoteCoverStore(filesDirectory: files.files, cacheDirectory: files.cache) { url in
      visits.withLock { $0.append(url.path) }
    }
    let resolver = RemoteCoverCacheResolver(
      coverStore: store, thumbnailGenerator: LibraryCoverThumbnailGenerator())
    let name = STORAGE.storageDirectoryName
    let legacy = try #require(STORAGE.legacyDirectoryName)
    let thumbnails = LibraryCoverVariant.allCases.map {
      thumbnailDirectoryName(storageDirectoryName: name, variant: $0)
    }
    let expected = (thumbnails + [name]).map { files.files.appendingPathComponent($0).path }
      + [files.cache.appendingPathComponent(legacy).path]
    try await resolver.warmCacheIndexes(storage: STORAGE)
    #expect(visits.withLock { $0.sorted() } == expected.sorted())
  }

  @Test func mixedCoverFolderIndexesOnlyNonemptyRegularFiles() async throws {
    let files = CoverTestFiles()
    let store = files.store
    let folder = files.files.appendingPathComponent("mixed")
    let regular = folder.appendingPathComponent("regular")
    try files.write(regular)
    try files.write(folder.appendingPathComponent("empty"), Data())
    try files.write(folder.appendingPathComponent("folder/nested"))
    try FileManager.default.createSymbolicLink(
      at: folder.appendingPathComponent("link"), withDestinationURL: regular)
    try await store.warmStorageDirectoryIndex(storageDirectoryName: "mixed")
    // Read the in-memory hints directly. A validating lookup could hide a bad index.
    #expect(store.indexedThumbnailFile(thumbnailDirectoryName: "mixed", fileName: "regular") == regular)
    for name in ["empty", "folder", "nested", "link"] {
      #expect(store.indexedThumbnailFile(thumbnailDirectoryName: "mixed", fileName: name) == nil)
    }
    try await store.warmStorageDirectoryIndex(storageDirectoryName: "absent")
    try files.write(files.files.appendingPathComponent("absent/later"))
    #expect(store.indexedThumbnailFile(thumbnailDirectoryName: "absent", fileName: "later") == nil)
  }

  @Test func firstStoreSweepsStagingAndAnotherStorePreservesLiveDownload() async throws {
    let files = CoverTestFiles()
    let staging = files.cache.appendingPathComponent("remote-cover-staging")
    let unrelated = files.files.appendingPathComponent("unrelated.jpg")
    try files.write(unrelated)
    for name in ["old.cover", "old.jpg", "old.cover.tmp", "old.jpg.tmp"] {
      try files.write(staging.appendingPathComponent(name))
    }
    let resolver = RemoteCoverCacheResolver(
      coverStore: files.store, thumbnailGenerator: LibraryCoverThumbnailGenerator())
    #expect(try FileManager.default.contentsOfDirectory(atPath: staging.path).isEmpty)
    #expect(isNonemptyCoverFile(unrelated))
    let result = try await resolver.resolveCoverFile(
      storage: STORAGE, baseFileName: "live.cover", variant: .Grid
    ) { destination in
      #expect(destination.deletingLastPathComponent().path == staging.path)
      try files.image(destination, jpeg: true)
      _ = files.store
      #expect(isNonemptyCoverFile(destination))
    }
    try expectBluePixel(coverImage(result))
    #expect(try FileManager.default.contentsOfDirectory(atPath: staging.path).isEmpty)
  }

  @Test(
    "warmCacheIndexes drops the thumbnail folders of an earlier file key and keeps the current ones"
  ) func warmCache() async throws {
    let files = CoverTestFiles()
    let store = files.store
    let resolver = RemoteCoverCacheResolver(
      coverStore: store, thumbnailGenerator: LibraryCoverThumbnailGenerator())
    let outdated = files.files.appendingPathComponent(
      thumbnailDirectoryPrefix(storageDirectoryName: STORAGE.storageDirectoryName) + "grid-v2")
    let current = files.files.appendingPathComponent(
      thumbnailDirectoryName(storageDirectoryName: STORAGE.storageDirectoryName, variant: .Grid))
    try files.image(outdated.appendingPathComponent("old-cover-grid-v2.jpg"), jpeg: true)
    try files.image(current.appendingPathComponent("cover-grid-v3.jpg"), jpeg: true)
    try await resolver.warmCacheIndexes(storage: STORAGE)
    #expect(!FileManager.default.fileExists(atPath: outdated.path))
    #expect(try FileManager.default.contentsOfDirectory(atPath: current.path).count == 1)
  }
  @Test("resolveCoverFile backfills thumbnail from cached original") func original() async throws {
    let files = CoverTestFiles()
    let store = files.store
    let name = "resolver-test.cover"
    let resolver = RemoteCoverCacheResolver(
      coverStore: store, thumbnailGenerator: LibraryCoverThumbnailGenerator())
    let original = files.files.appendingPathComponent(STORAGE.storageDirectoryName)
      .appendingPathComponent(name)
    try files.image(original, jpeg: true)
    let fallback = try #require(
      resolver.cachedCover(storage: STORAGE, baseFileName: name, variant: .Grid))
    #expect(fallback.file == original && fallback.isPersistent && !fallback.matchesRequestedVariant)
    let resolved = try await resolver.resolveCoverFile(
      storage: STORAGE, baseFileName: name, variant: .Grid
    ) { _ in Issue.record("Existing original should not trigger a download.") }
    let cached = try #require(
      resolver.cachedCover(storage: STORAGE, baseFileName: name, variant: .Grid))
    #expect(isNonemptyCoverFile(resolved))
    #expect(cached.file == resolved && cached.matchesRequestedVariant)
    try expectBluePixel(coverImage(resolved))
  }
  @Test("resolveCoverFile backfills thumbnail from legacy base file name") func legacyName()
    async throws
  {
    let files = CoverTestFiles()
    let store = files.store
    let current = "resolver-test-cover-hash.cover"
    let legacy = "resolver-test.cover"
    let resolver = RemoteCoverCacheResolver(
      coverStore: store, thumbnailGenerator: LibraryCoverThumbnailGenerator())
    let original = files.files.appendingPathComponent(STORAGE.storageDirectoryName)
      .appendingPathComponent(legacy)
    try files.image(original, jpeg: true)
    let fallback = try #require(
      resolver.cachedCover(
        storage: STORAGE, baseFileName: current, variant: .Grid, legacyBaseFileNames: [legacy]))
    #expect(fallback.file == original && !fallback.matchesRequestedVariant)
    let resolved = try await resolver.resolveCoverFile(
      storage: STORAGE, baseFileName: current, variant: .Grid, legacyBaseFileNames: [legacy]
    ) { _ in Issue.record("Existing legacy original should not trigger a download.") }
    #expect(isNonemptyCoverFile(resolved))
    #expect(resolved.lastPathComponent.contains("resolver-test-cover-hash"))
  }
}

final class RemoteCoverConcurrencyTest: Sendable {
  private let files: CoverTestFiles
  private let resolver: RemoteCoverCacheResolver
  private let entered = CoverGate()
  private let release = CoverGate()
  private let calls = Mutex(0)

  init() {
    let files = CoverTestFiles()
    self.files = files
    resolver = RemoteCoverCacheResolver(
      coverStore: files.store, thumbnailGenerator: LibraryCoverThumbnailGenerator())
  }

  private func download(_ name: String, variant: LibraryCoverVariant = .Grid) async throws -> URL {
    try await resolver.resolveCoverFile(storage: STORAGE, baseFileName: name, variant: variant) {
      destination in
      calls.withLock { $0 += 1 }
      await entered.open()
      await release.wait()
      try files.image(destination, jpeg: true)
    }
  }

  // With the first download suspended, a waiter on its folder cannot progress.
  // Observe that queue so a regression fails without a sleep or a deadlock.
  private func checkProgress(_ finished: () -> Bool) async {
    let folder = resolver.coverStore.storageMutex(STORAGE.storageDirectoryName)
    while !finished() && folder.queuedWaiterCount == 0 { await Task.yield() }
    #expect(finished())
    await release.open()
  }

  @Test func differentCoversDownloadTogether() async throws {
    async let first = download("first.cover")
    await entered.wait()
    async let second = download("second.cover")
    await checkProgress { calls.withLock { $0 } >= 2 }
    let results = try await [first, second]
    #expect(results.allSatisfy(isNonemptyCoverFile))
  }

  @Test(arguments: [false, true])
  func diskHitDuringDownload(legacy: Bool) async throws {
    let original = legacy
      ? files.cache.appendingPathComponent("resolver-cover-store-test-legacy/hit.cover")
      : files.files.appendingPathComponent(STORAGE.storageDirectoryName + "/hit.cover")
    try files.image(original, jpeg: true)
    async let slow = download("slow.cover")
    await entered.wait()
    let done = Mutex(false)
    let hit = Task {
      defer { done.withLock { $0 = true } }
      return try await resolver.resolveCoverFile(
        storage: STORAGE, baseFileName: "hit.cover", variant: .Grid
      ) { _ in Issue.record("Disk hit downloaded again") }
    }
    await checkProgress { done.withLock { $0 } }
    try expectBluePixel(coverImage(await hit.value))
    _ = try await slow
  }

  @Test(arguments: [LibraryCoverVariant.Grid, .Shelf])
  func twoRequestsDownloadOneOriginal(variant: LibraryCoverVariant) async throws {
    async let grid = download("shared.cover")
    await entered.wait()
    let mutex = resolver.coverStore.activeCoverMutex(
      folder: textKey(STORAGE.storageDirectoryName), name: textKey("shared.cover"))
    async let second = download("shared.cover", variant: variant)
    if let mutex {
      while mutex.queuedWaiterCount == 0 && calls.withLock({ $0 }) == 1 { await Task.yield() }
      #expect(mutex.queuedWaiterCount == 1)
    } else {
      Issue.record("Missing lock for the active download")
    }
    await release.open()
    let results = try await [grid, second]
    #expect(calls.withLock { $0 } == 1)
    #expect(results.map(\.lastPathComponent) == ["shared-grid-v3.jpg", "shared-\(variant.fileKey).jpg"])
    for file in results { try expectBluePixel(coverImage(file)) }
  }

  @Test func clearDuringDownloadLeavesNoFiles() async throws {
    let slow = Task { try await download("slow.cover") }
    await entered.wait()
    let done = Mutex(false)
    let clear = Task {
      defer { done.withLock { $0 = true } }
      try await resolver.clearCachedCovers(storage: STORAGE)
    }
    await checkProgress { done.withLock { $0 } }
    try await clear.value
    do { _ = try await slow.value } catch is CancellationError {}
    #expect(resolver.cachedCover(storage: STORAGE, baseFileName: "slow.cover", variant: .Grid) == nil)
    #expect(try FileManager.default.subpathsOfDirectory(atPath: files.files.path).isEmpty)
  }

  @Test func clearDuringThumbnailLeavesNoFiles() async throws {
    let name = "slow.cover"
    let folder = thumbnailDirectoryName(storageDirectoryName: STORAGE.storageDirectoryName, variant: .Grid)
    let mutex = resolver.coverStore.storageMutex(folder)
    // Hold publication until clear has invalidated the original and queued on the same lock.
    try await mutex.lock()
    let finished = Mutex(false)
    let thumbnail = Task {
      defer { finished.withLock { $0 = true } }
      return try await resolver.resolveCoverFile(storage: STORAGE, baseFileName: name, variant: .Grid) {
        try files.image($0, jpeg: true)
      }
    }
    while mutex.queuedWaiterCount == 0 && !finished.withLock({ $0 }) { await Task.yield() }
    #expect(mutex.queuedWaiterCount == 1)
    let staging = files.cache.appendingPathComponent("remote-cover-staging")
    let staged = try? FileManager.default.contentsOfDirectory(atPath: staging.path)
    #expect(staged?.count == 1 && staged?.first?.hasSuffix(".jpg") == true)
    let clear = Task {
      defer { finished.withLock { $0 = true } }
      try await resolver.clearCachedCovers(storage: STORAGE)
    }
    while mutex.queuedWaiterCount < 2 && !finished.withLock({ $0 }) { await Task.yield() }
    mutex.unlock()
    try await clear.value
    await #expect(throws: CancellationError.self) { try await thumbnail.value }
    #expect(resolver.indexedThumbnail(storage: STORAGE, baseFileName: name, variant: .Grid) == nil)
    #expect(resolver.cachedCover(storage: STORAGE, baseFileName: name, variant: .Grid) == nil)
    #expect(try FileManager.default.subpathsOfDirectory(atPath: files.files.path).isEmpty)
    #expect(try FileManager.default.contentsOfDirectory(atPath: staging.path).isEmpty)
  }

  @Test func indexNeverSeesPartialDownload() async throws {
    let slow = Task {
      try await resolver.resolveCoverFile(storage: STORAGE, baseFileName: "slow.cover", variant: .Grid) {
        destination in
        try files.write(destination)
        await entered.open()
        await release.wait()
        try files.image(destination, jpeg: true)
      }
    }
    await entered.wait()
    let done = Mutex(false)
    let scan = Task {
      defer { done.withLock { $0 = true } }
      try await resolver.warmCacheIndexes(storage: STORAGE)
      #expect(resolver.cachedCover(storage: STORAGE, baseFileName: "slow.cover", variant: .Grid) == nil)
    }
    await checkProgress { done.withLock { $0 } }
    try await scan.value
    let result = try await slow.value
    #expect(resolver.cachedCover(storage: STORAGE, baseFileName: "slow.cover", variant: .Grid)?.file == result)
    try expectBluePixel(coverImage(result))
  }
}

struct RemoteCoverCacheResolverAddedTest {
  @Test func missingJPEGEndMarkerIsRefetchedOnceAndShownAcrossVariants() async throws {
    let files = CoverTestFiles()
    let resolver = RemoteCoverCacheResolver(coverStore: files.store, thumbnailGenerator: .init())
    let original = files.files.appendingPathComponent(STORAGE.storageDirectoryName + "/short.cover")
    try files.image(original, width: 800, height: 1200, jpeg: true)
    let complete = try Data(contentsOf: original)
    try #require(complete.suffix(2) == Data([0xff, 0xd9]))
    let short = complete.dropLast(2)
    try short.write(to: original)
    #expect(resolver.cachedCover(storage: STORAGE, baseFileName: "short.cover", variant: .Grid) == nil)
    let downloads = Mutex(0)
    for variant in [LibraryCoverVariant.Grid, .Grid, .Shelf] {
      let result = try await resolver.resolveCoverFile(
        storage: STORAGE, baseFileName: "short.cover", variant: variant
      ) { destination in
        downloads.withLock { $0 += 1 }
        try short.write(to: destination)
      }
      try expectBluePixel(coverImage(result))
      #expect(downloads.withLock { $0 } == 1)
      #expect(resolver.cachedCover(storage: STORAGE, baseFileName: "short.cover", variant: variant)?.file == result)
    }
    let nextRun = RemoteCoverCacheResolver(coverStore: files.store, thumbnailGenerator: .init())
    #expect(nextRun.cachedCover(storage: STORAGE, baseFileName: "short.cover", variant: .Detail) == nil)
  }

  @Test func truncatedJPEGIsReplacedFromDiskAndRejectedFromServer() async throws {
    let files = CoverTestFiles()
    let resolver = RemoteCoverCacheResolver(coverStore: files.store, thumbnailGenerator: .init())
    let original = files.files.appendingPathComponent(STORAGE.storageDirectoryName + "/cut.cover")
    try files.image(original, width: 800, height: 1200, jpeg: true)
    let complete = try Data(contentsOf: original)
    let cut = complete.prefix(complete.count * 3 / 5)
    try cut.write(to: original)
    #expect(resolver.cachedCover(storage: STORAGE, baseFileName: "cut.cover", variant: .Grid) == nil)
    let downloads = Mutex(0)
    let repaired = try await resolver.resolveCoverFile(
      storage: STORAGE, baseFileName: "cut.cover", variant: .Grid
    ) { destination in
      downloads.withLock { $0 += 1 }
      try complete.write(to: destination)
    }
    #expect(downloads.withLock { $0 } == 1)
    #expect(try Data(contentsOf: original) == complete)
    try expectBluePixel(coverImage(repaired))
    await #expect(throws: LibraryCoverThumbnailError.self) {
      try await resolver.resolveCoverFile(storage: STORAGE, baseFileName: "fresh.cover", variant: .Grid) {
        // ImageIO still produces a thumbnail at 60%. A header alone cannot decode.
        try cut.prefix(8).write(to: $0)
      }
    }
    #expect(resolver.cachedCover(storage: STORAGE, baseFileName: "fresh.cover", variant: .Grid) == nil)
  }

  @Test func thumbnailRepairRejectsTruncatedReplacementOfValidatedOriginal() async throws {
    let files = CoverTestFiles()
    let resolver = RemoteCoverCacheResolver(coverStore: files.store, thumbnailGenerator: .init())
    let storage = RemoteCoverStorageDirectory(storageDirectoryName: "test-covers")
    let original = files.files.appendingPathComponent("test-covers/book.cover")
    let thumbnail = files.files.appendingPathComponent("test-covers-thumbs-grid-v3/book-grid-v3.jpg")
    try files.image(original, width: 800, height: 1200, jpeg: true)
    let complete = try Data(contentsOf: original)
    try (complete + Data([0, 0])).write(to: original)
    #expect(resolver.cachedCover(storage: storage, baseFileName: "book.cover", variant: .Grid)?.file == original)
    try complete.prefix(complete.count * 3 / 5).write(to: original, options: .atomic)
    try files.write(thumbnail)
    let failed = try #require(CoverFileRevision(thumbnail))
    #expect(try await resolver.repairThumbnail(thumbnail, failed: failed) == false)
    #expect(CoverFileRevision(thumbnail) == failed)
  }

  @Test func clearForgetsDamagedDownloadsOnlyInClearedFolder() async throws {
    let files = CoverTestFiles()
    let resolver = RemoteCoverCacheResolver(coverStore: files.store, thumbnailGenerator: .init())
    let other = RemoteCoverStorageDirectory(storageDirectoryName: "other")
    for folder in [STORAGE, other] {
      await #expect(throws: LibraryCoverThumbnailError.self) {
        try await resolver.resolveCoverFile(storage: folder, baseFileName: "bad.cover", variant: .Grid) {
          try files.write($0)
        }
      }
    }
    try await resolver.clearCachedCovers(storage: STORAGE)
    await #expect(throws: LibraryCoverThumbnailError.self) {
      try await resolver.resolveCoverFile(storage: other, baseFileName: "bad.cover", variant: .Grid) {
        _ in Issue.record("The other folder should still suppress retries")
      }
    }
    let repaired = try await resolver.resolveCoverFile(
      storage: STORAGE, baseFileName: "bad.cover", variant: .Grid
    ) { try files.image($0, jpeg: true) }
    try expectBluePixel(coverImage(repaired))
  }

  @Test("Added: download records original and thumbnail, clear removes both and legacy")
  func downloadAndClear() async throws {
    let files = CoverTestFiles()
    let store = files.store
    let resolver = RemoteCoverCacheResolver(
      coverStore: store, thumbnailGenerator: LibraryCoverThumbnailGenerator())
    let bytesFile = files.root.appendingPathComponent("blue.jpg")
    try files.image(bytesFile, jpeg: true)
    let bytes = try Data(contentsOf: bytesFile)
    let result = try await resolver.resolveCoverFile(
      storage: STORAGE, baseFileName: "download.cover", variant: .Shelf
    ) { file in try bytes.write(to: file) }
    #expect(result.lastPathComponent == "download-shelf-v3.jpg")
    #expect(
      store.cachedCoverFile(
        storageDirectoryName: STORAGE.storageDirectoryName, fileName: "download.cover")?
        .isPersistent == true)
    let legacy = files.cache.appendingPathComponent("resolver-cover-store-test-legacy/old.cover")
    try files.write(legacy)
    try await resolver.clearCachedCovers(storage: STORAGE)
    #expect(
      resolver.cachedCover(storage: STORAGE, baseFileName: "download.cover", variant: .Shelf) == nil
    )
    #expect(
      !FileManager.default.fileExists(atPath: result.path)
        && !FileManager.default.fileExists(atPath: legacy.path))
  }
  @Test("A damaged legacy original is replaced and the thumbnail is rebuilt")
  func migrateAndFallback() async throws {
    let files = CoverTestFiles()
    let store = files.store
    let resolver = RemoteCoverCacheResolver(
      coverStore: store, thumbnailGenerator: LibraryCoverThumbnailGenerator())
    let legacy = files.cache.appendingPathComponent("resolver-cover-store-test-legacy/legacy.cover")
    try files.write(legacy)
    let calls = Mutex(0)
    let result = try await resolver.resolveCoverFile(
      storage: STORAGE, baseFileName: "legacy.cover", variant: .Grid
    ) { destination in
      calls.withLock { $0 += 1 }
      try files.image(destination, jpeg: true)
    }
    #expect(calls.withLock { $0 } == 1)
    #expect(!FileManager.default.fileExists(atPath: legacy.path))
    try expectBluePixel(coverImage(result))
    try files.write(result)
    #expect(resolver.cachedCover(storage: STORAGE, baseFileName: "legacy.cover", variant: .Grid)?
      .matchesRequestedVariant != true)
    let repaired = try await resolver.resolveCoverFile(
      storage: STORAGE, baseFileName: "legacy.cover", variant: .Grid
    ) { _ in Issue.record("A good original is already on disk") }
    try expectBluePixel(coverImage(repaired))
  }

  @Test func damagedServerCoverStopsAfterOneFetchAcrossVariants() async throws {
    let files = CoverTestFiles()
    let resolver = RemoteCoverCacheResolver(coverStore: files.store, thumbnailGenerator: .init())
    let original = files.files.appendingPathComponent(STORAGE.storageDirectoryName + "/bad.cover")
    try files.write(original)
    try await resolver.warmCacheIndexes(storage: STORAGE)
    let calls = Mutex(0)
    for variant in [LibraryCoverVariant.Grid, .Shelf, .Grid] {
      #expect(resolver.cachedCover(storage: STORAGE, baseFileName: "bad.cover", variant: variant) == nil)
      await #expect(throws: LibraryCoverThumbnailError.self) {
        try await resolver.resolveCoverFile(storage: STORAGE, baseFileName: "bad.cover", variant: variant) {
          calls.withLock { $0 += 1 }
          try files.write($0)
        }
      }
      #expect(!FileManager.default.fileExists(atPath: original.path))
    }
    #expect(calls.withLock { $0 } == 1)
  }
  @Test("Added: variant names and thumbnail names retain Kotlin spelling and order") func names() {
    #expect(
      LibraryCoverVariant.allCases.map(\.rawValue) == [
        "Grid", "GridLarge", "GridExtraLarge", "Shelf", "Detail",
      ])
    #expect(LibraryCoverVariant.allCases.map(\.width) == [480, 720, 960, 432, 960])
    #expect(LibraryCoverVariant.allCases.map(\.height) == [720, 1080, 1440, 648, 1440])
    #expect(
      thumbnailDirectoryName(storageDirectoryName: "covers", variant: .GridLarge)
        == "covers-thumbs-grid-large-v3")
    for (input, output) in [
      ("a.b.cover", "a.b-grid-v3.jpg"), ("nodot", "nodot-grid-v3.jpg"), (".hidden", "-grid-v3.jpg"),
    ] {
      #expect(thumbnailFileName(baseFileName: input, variant: .Grid) == output)
    }
  }
}
