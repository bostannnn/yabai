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

  @Test func budgetFollowsTheDeviceAndHoldsMoreThanOneScreen() {
    let gigabyte: UInt64 = 1 << 30, megabyte = 1 << 20
    #expect(DecodedCoverCache.budget(physicalMemory: 8 * gigabyte) == 341 * megabyte + megabyte / 3)
    #expect(DecodedCoverCache.budget(physicalMemory: 4 * gigabyte) > 160 * megabyte)
    #expect(DecodedCoverCache.budget(physicalMemory: gigabyte) == 64 * megabyte)
    #expect(DecodedCoverCache.budget(physicalMemory: 64 * gigabyte) == 384 * megabyte)
  }

  @Test func aDecodeUnderWayDoesNotUndoATrim() async throws {
    let files = CoverTestFiles()
    let file = files.files.appendingPathComponent("book.jpg")
    try files.image(file)
    let image = try coverImage(file)
    let cache = DecodedCoverCache()
    let result = try await cache.image(file: file, width: 50, height: 100, resolver: nil) {
      cache.trim(toFraction: 0)
      return image
    }
    #expect(result === image)
    #expect(cache.hint(file: file, width: 50, height: 100) == nil)
  }

  @Test func trimmingKeepsTheCoversSeenLast() async throws {
    let files = CoverTestFiles()
    let file = files.files.appendingPathComponent("book.jpg")
    try files.image(file)
    let image = try coverImage(file)
    let cache = DecodedCoverCache(budget: image.height * image.bytesPerRow * 200)
    func load(_ width: Int) async throws {
      _ = try await cache.image(file: file, width: width, height: 100, resolver: nil) { image }
    }
    // More than the 96 covers that used to fit.
    for width in 1...200 { try await load(width) }
    #expect((1...200).allSatisfy { cache.hint(file: file, width: $0, height: 100) != nil })
    try await load(1)
    cache.trim(toFraction: 0.1)
    #expect((1...200).filter { cache.hint(file: file, width: $0, height: 100) != nil } == [1] + Array(182...200))
    cache.trim(toFraction: 1)
    #expect(cache.hint(file: file, width: 200, height: 100) != nil)
  }
}
