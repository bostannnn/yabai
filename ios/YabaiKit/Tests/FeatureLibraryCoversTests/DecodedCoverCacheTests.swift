import CoreGraphics
import Foundation
import Synchronization
import Testing
@testable import FeatureLibraryCovers

struct DecodedCoverCacheTests {
  @Test func concurrentRequestsShareDecodeAndRespectSizeAndBudget() async throws {
    let files = CoverTestFiles()
    let file = files.files.appendingPathComponent("book.jpg")
    try files.image(file)
    let image = try coverImage(file)
    let cache = DecodedCoverCache(budget: image.height * image.bytesPerRow)
    let calls = Mutex(0)
    @Sendable func load(width: Int) async throws -> CGImage? {
      try await cache.image(file: file, width: width, height: 100, resolver: nil) {
        calls.withLock { $0 += 1 }
        try await Task.sleep(for: .milliseconds(5))
        return image
      }
    }
    try await withThrowingTaskGroup(of: Void.self) { group in
      for _ in 0..<12 {
        group.addTask {
          let result = try await load(width: 50)
          #expect(result === image)
        }
      }
      try await group.waitForAll()
    }
    #expect(calls.withLock { $0 } == 1)
    _ = try await load(width: 51)
    #expect(cache.hint(file: file, width: 50, height: 100) == nil)
    #expect(cache.hint(file: file, width: 51, height: 100) === image)
    _ = try await load(width: 50)
    #expect(calls.withLock { $0 } == 3)
    cache.clear()
    #expect(cache.hint(file: file, width: 50, height: 100) == nil)
  }

  @Test func failureAndCancellationNeverPoisonCache() async throws {
    let files = CoverTestFiles()
    let file = files.files.appendingPathComponent("book.jpg")
    try files.image(file)
    let cache = DecodedCoverCache()
    let first = try await cache.image(file: file, width: 50, height: 100, resolver: nil) { nil }
    #expect(first == nil)
    await #expect(throws: CancellationError.self) {
      _ = try await cache.image(file: file, width: 50, height: 100, resolver: nil) {
        throw CancellationError()
      }
    }
    let next = try await cache.image(file: file, width: 50, height: 100, resolver: nil) {
      try coverImage(file)
    }
    #expect(next != nil)
  }

  @Test func delayedRepairPreservesNewerThumbnailAndIgnoresUnmanagedPaths() async throws {
    let files = CoverTestFiles()
    let resolver = RemoteCoverCacheResolver(coverStore: files.store, thumbnailGenerator: .init())
    let original = files.files.appendingPathComponent("test-covers/book.cover")
    let file = files.files.appendingPathComponent("test-covers-thumbs-grid-v3/book-grid-v3.jpg")
    try files.image(original, width: 12)
    try files.write(file)
    let failed = try #require(CoverFileRevision(file))
    try files.image(file, width: 31)
    #expect(try await resolver.repairThumbnail(file, failed: failed))
    #expect(try coverImage(file).width == 31)
    let foreign = files.cache.appendingPathComponent("test-covers-thumbs-grid-v3/book-grid-v3.jpg")
    try files.write(foreign)
    let revision = try #require(CoverFileRevision(foreign))
    #expect(try await resolver.repairThumbnail(foreign, failed: revision) == false)
    #expect(CoverFileRevision(foreign) == revision)
  }
}
