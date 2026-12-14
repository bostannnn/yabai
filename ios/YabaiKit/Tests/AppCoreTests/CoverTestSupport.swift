@testable import AppCore
@testable import CoreCommon
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureLibraryCovers
import Foundation
import Synchronization
import Testing

let coverFile = URL(fileURLWithPath: "/tmp/persistent-kavita-cover.png")
let chapterURL = "https://kavita.example/api/Image/chapter-cover?chapterId="

func coverItem(_ id: String = "kavita:item:1", _ url: String? = nil, source: SourceType = .KAVITA) -> ReadableItem {
  ReadableItem(id: id, sourceType: source, libraryId: "\(rootLower(source.rawValue)):library:test",
    remoteId: id.components(separatedBy: ":").last, title: id, format: .CBZ, coverUrl: url)
}

struct TestCoverAccess: SourceCoverAccess {
  var legacy: [String] = []
  func remoteCoverUrl(item: ReadableItem) -> String? { item.coverUrl }
  func backfillTarget(item: ReadableItem) -> DownloadedRemoteCoverBackfillTarget {
    .init(storage: .init(storageDirectoryName: KAVITA_COVER_DIRECTORY_NAME,
                        legacyDirectoryName: KAVITA_LEGACY_COVER_DIRECTORY_NAME),
          baseFileName: item.remoteCacheFileName(extension: "cover"), legacyBaseFileNames: legacy)
  }
}

final class TestCoverSource: RemoteCoverDataSource {
  let sourceType: SourceType
  let usesRemoteDisplayFallback: Bool
  let cache: Mutex<CachedRemoteCover?>
  let requested = Mutex<[LibraryCoverImageVariant]>([])
  let warmCalls = Mutex(0)
  let lookup: (@Sendable (ReadableItem, LibraryCoverImageVariant) -> CachedRemoteCover?)?
  let fetch: @Sendable (LibraryCoverImageVariant) async throws -> URL?
  let warm: @Sendable () async throws -> Void
  let clear: @Sendable () async throws -> Void

  init(
    source: SourceType = .KAVITA, fallback: Bool = false, cached: CachedRemoteCover? = nil,
    lookup: (@Sendable (ReadableItem, LibraryCoverImageVariant) -> CachedRemoteCover?)? = nil,
    fetch: @escaping @Sendable (LibraryCoverImageVariant) async throws -> URL? = { _ in nil },
    warm: @escaping @Sendable () async throws -> Void = {},
    clear: @escaping @Sendable () async throws -> Void = {}
  ) {
    sourceType = source
    usesRemoteDisplayFallback = fallback
    cache = Mutex(cached)
    self.lookup = lookup
    self.fetch = fetch
    self.warm = warm
    self.clear = clear
  }

  func indexedCoverURL(item: ReadableItem, variant: LibraryCoverImageVariant) -> URL? {
    cachedCover(item: item, variant: variant)?.uri
  }
  func cachedCover(item: ReadableItem, variant: LibraryCoverImageVariant) -> CachedRemoteCover? {
    if let lookup { return lookup(item, variant) }
    return cache.withLock { $0 }
  }
  func getCoverUri(item: ReadableItem, variant: LibraryCoverImageVariant) async throws -> URL? {
    requested.withLock { $0.append(variant) }
    let url = try await fetch(variant)
    if let url { cache.withLock { $0 = .init(uri: url, isPersistent: true) } }
    return url
  }
  func warmCacheIndexes() async throws {
    warmCalls.withLock { $0 += 1 }
    try await warm()
  }
  func clearCachedCovers() async throws {
    try await clear()
    cache.withLock { $0 = nil }
  }
}

@MainActor func coverController(_ source: TestCoverSource, _ scope: TaskScope) -> RemoteCoverController {
  RemoteCoverController(
    coverDataSources: [.KAVITA: source, .GRIMMORY: TestCoverSource(source: .GRIMMORY)],
    coverAccess: [.KAVITA: TestCoverAccess(), .GRIMMORY: TestCoverAccess()],
    visibleLibraryCoverRegistry: VisibleLibraryCoverRegistry(), applicationScope: scope)
}

func drainCoverTasks(_ scope: TaskScope) async throws {
  let deadline = ContinuousClock.now + .seconds(5)
  while scope.trackedTaskCount != 0 && ContinuousClock.now < deadline {
    try await Task.sleep(for: .milliseconds(1))
  }
  try #require(scope.trackedTaskCount == 0)
}
