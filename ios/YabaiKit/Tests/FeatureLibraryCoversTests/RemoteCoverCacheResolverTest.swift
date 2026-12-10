import Foundation
import Testing

@testable import FeatureLibraryCovers

private let STORAGE = RemoteCoverStorageDirectory(
  storageDirectoryName: "resolver-cover-store-test",
  legacyDirectoryName: "resolver-cover-store-test-legacy")
struct RemoteCoverCacheResolverTest {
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

struct RemoteCoverCacheResolverAddedTest {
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
  @Test("Added: same-name legacy migrates and invalid image falls back to original")
  func migrateAndFallback() async throws {
    let files = CoverTestFiles()
    let store = files.store
    let resolver = RemoteCoverCacheResolver(
      coverStore: store, thumbnailGenerator: LibraryCoverThumbnailGenerator())
    let legacy = files.cache.appendingPathComponent("resolver-cover-store-test-legacy/legacy.cover")
    try files.write(legacy)
    let result = try await resolver.resolveCoverFile(
      storage: STORAGE, baseFileName: "legacy.cover", variant: .Grid
    ) { _ in Issue.record("Should migrate") }
    #expect(
      result
        == files.files.appendingPathComponent(STORAGE.storageDirectoryName).appendingPathComponent(
          "legacy.cover"))
    #expect(!FileManager.default.fileExists(atPath: legacy.path))
    #expect(try Data(contentsOf: result) == Data([1, 2, 3, 4]))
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
