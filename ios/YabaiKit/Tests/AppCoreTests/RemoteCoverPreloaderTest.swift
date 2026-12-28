@testable import AppCore
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureLibraryCovers
import Foundation
import Synchronization
import Testing

func testPreloader(_ source: TestCoverSource, online: Bool = true) -> RemoteCoverPreloader {
  let policy = RemoteSourceConnectivityPolicy()
  if online { policy.markReachable(.KAVITA) }
  return .init(coverDataSources: [.KAVITA: source, .GRIMMORY: TestCoverSource(source: .GRIMMORY)],
               remoteSourceConnectivityPolicy: policy)
}

struct RemoteCoverPreloaderTest {
  let item = ReadableItem(id: "kavita:item:1", sourceType: .KAVITA, libraryId: "kavita:library:1",
                          remoteId: "1", title: "Item", format: .CBZ)

  @Test func preloadSkipsExactCachedVariantsAndFetchesMissingVariants() async throws {
    let source = TestCoverSource(lookup: { _, variant in
      variant == .Grid ? .init(uri: URL(fileURLWithPath: "/tmp/Grid.jpg"), isPersistent: true) : nil
    }, fetch: { URL(fileURLWithPath: "/tmp/\($0)-downloaded.jpg") })
    let result = try await testPreloader(source).preload(
      sourceType: .KAVITA, items: [item], variants: [.Grid, .GridLarge]) { _ in }
    #expect(result.totalCount == 2)
    #expect(result.succeededCount == 2)
    #expect(result.failedCount == 0)
    #expect(source.requested.withLock { $0 } == [.GridLarge])
  }

  @Test func preloadDoesNotFetchWhenSourceIsOffline() async throws {
    let source = TestCoverSource()
    let result = try await testPreloader(source, online: false).preload(
      sourceType: .KAVITA, items: [item], variants: [.Grid]) { _ in }
    #expect(result.totalCount == 1)
    #expect(result.succeededCount == 0)
    #expect(source.requested.withLock { $0.count } == 0)
  }

  @Test(arguments: [false, true])
  @MainActor func unreachablePreloadCountsOnlyMissingVariants(offline: Bool) async throws {
    let policy = RemoteSourceConnectivityPolicy()
    if offline { policy.markUnavailable(.KAVITA) }
    let lookups = Mutex(0)
    let source = TestCoverSource(lookup: { _, variant in
      #expect(!Thread.isMainThread)
      lookups.withLock { $0 += 1 }
      return variant == .Grid ? .init(uri: URL(fileURLWithPath: "/tmp/Grid.jpg"), isPersistent: true) : nil
    })
    let preloader = RemoteCoverPreloader(coverDataSources: [.KAVITA: source], remoteSourceConnectivityPolicy: policy)
    let result = try await preloader.preload(
      sourceType: .KAVITA, items: [item], variants: [.Grid, .GridLarge]) { _ in }
    #expect(result.succeededCount == 1)
    #expect(result.failures.map(\.variant) == [.GridLarge])
    let cached = try await preloader.preload(sourceType: .KAVITA, items: [item], variants: [.Grid]) { _ in }
    #expect(cached.message == "Preloaded 1 covers.")
    #expect(lookups.withLock { $0 } == 3)
    #expect(source.requested.withLock { $0.isEmpty })
  }

  @Test func preloadReportsFailedCoverTargetDetails() async throws {
    let source = TestCoverSource(fetch: { _ in
      throw NSError(domain: "cover", code: 1, userInfo: [NSLocalizedDescriptionKey: "boom"])
    })
    let result = try await testPreloader(source).preload(
      sourceType: .KAVITA, items: [item], variants: [.Grid]) { _ in }
    #expect(result.totalCount == 1)
    #expect(result.succeededCount == 0)
    #expect(result.failedCount == 1)
    let failure = try #require(result.failures.first)
    #expect(failure.item.id == item.id)
    #expect(failure.variant == .Grid)
    #expect(failure.reason == "boom")
  }

  @Test func preloadRethrowsCancellationInsteadOfRecordingFailure() async {
    let source = TestCoverSource(fetch: { _ in throw CancellationError() })
    await #expect(throws: CancellationError.self) {
      try await testPreloader(source).preload(sourceType: .KAVITA, items: [item], variants: [.Grid]) { _ in }
    }
  }

  @Test func addedToCoverAssetVariantForEveryCase() {
    #expect(LibraryCoverImageVariant.allCases.map { $0.toCoverAssetVariant() }
      == [.Grid, .GridLarge, .GridExtraLarge, .Detail, .Shelf, .Shelf])
  }

  @Test func addedPreloadDeduplicatesShelfAndReportsMissingUriVerbatim() async throws {
    let source = TestCoverSource()
    let progress = CurrentValueFlow<[RemoteCoverPreloadProgress]>([])
    let result = try await testPreloader(source).preload(
      sourceType: .KAVITA, items: [item], variants: [.ShelfRow, .ShelfPreview]
    ) { value in progress.update { $0.append(value) } }
    #expect(source.requested.withLock { $0 } == [.ShelfRow])
    #expect(result.failures.first?.reason == "No cover URI was returned.")
    #expect(result.message == "Preloaded 0 of 1 covers; 1 failed.")
    #expect(progress.value.map(\.label) == ["0 / 1 covers", "1 / 1 covers, 1 failed - Item"])
  }
}
