import AppCore
import CoreGraphics
import CoreModel
import DataKavita
import DataRepository
import FeatureLibrary
import FeatureLibraryCovers
import Foundation
import ImageIO
import Synchronization
import Testing

@testable import AppKavita

struct KavitaCoverRepositoryTest {
  private let root: URL
  private let coverStore: PersistentRemoteCoverStore
  init() {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    root = directory
    coverStore = PersistentRemoteCoverStore(
      filesDirectory: directory.appendingPathComponent("files"),
      cacheDirectory: directory.appendingPathComponent("cache"))
  }
  private var files: URL { root.appendingPathComponent("files") }
  private let session = KavitaStoredSession(
    displayName: "Kavita", baseUrl: "http://primary.example:5000",
    backupBaseUrl: "http://backup.example:5000", activeBaseUrl: "http://backup.example:5000",
    username: "reader", accessToken: "access-token", refreshToken: "refresh-token",
    apiKey: "api-key")

  private func repository(_ store: FakeStore, _ api: RecordingCoverKavitaApi? = nil)
    -> KavitaCoverRepository
  {
    KavitaCoverRepository(
      kavitaApiFactory: ClosureKavitaApiFactory { base in
        guard let api else {
          Issue.record("Unexpected API call")
          return RecordingCoverKavitaApi()
        }
        #expect(base == "http://backup.example:5000")
        return api
      }, kavitaCredentialStore: store,
      coverCacheResolver: RemoteCoverCacheResolver(
        coverStore: coverStore,
        thumbnailGenerator: LibraryCoverThumbnailGenerator()))
  }

  private func issue(_ id: String, _ title: String, _ url: String, series: String = "12")
    -> ReadableItem
  {
    sampleItem(id: "kavita:item:\(id)", title: title, format: .CBZ).copy {
      $0.remoteId = id
      $0.remoteFileType = series
      $0.coverUrl = url
    }
  }

  private func seed(_ item: ReadableItem) async throws -> URL {
    let directory = files.appendingPathComponent(KAVITA_COVER_DIRECTORY_NAME)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let original = directory.appendingPathComponent(item.remoteCacheFileName(extension: "cover"))
    try validCoverBytes().write(to: original)
    try await coverStore.warmStorageDirectoryIndex(
      storageDirectoryName: KAVITA_COVER_DIRECTORY_NAME)
    return original
  }

  @Test("cachedCover marks original as fallback and getCoverUri backfills grid thumbnail")
  func cachedCoverMarksOriginalAsFallbackAndGetCoverUriBackfillsGridThumbnail() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    let repository = repository(FakeStore(nil))
    let item = issue(
      "issue-cached", "Cached Issue",
      "https://kavita.example/api/Image/chapter-cover?chapterId=1&apiKey=test", series: "akira")
    let original = try await seed(item)
    let thumbnail = files.appendingPathComponent(
      thumbnailDirectoryName(storageDirectoryName: KAVITA_COVER_DIRECTORY_NAME, variant: .Grid)
    ).appendingPathComponent(
      thumbnailFileName(baseFileName: item.remoteCacheFileName(extension: "cover"), variant: .Grid))
    let fallback = try #require(repository.cachedCover(item: item, variant: .Grid))
    #expect(fallback.uri == original)
    #expect(fallback.isPersistent)
    #expect(!fallback.matchesRequestedVariant)
    let uri = try await repository.getCoverUri(item: item, variant: .Grid)
    let cached = try #require(repository.cachedCover(item: item, variant: .Grid))
    #expect(uri == thumbnail)
    #expect(try thumbnail.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true)
    #expect(cached.uri == thumbnail)
    #expect(cached.matchesRequestedVariant)
  }

  @Test("getCoverUri rewrites synced primary cover URL to active backup server")
  func getCoverUriRewritesSyncedPrimaryCoverURLToActiveBackupServer() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    let api = RecordingCoverKavitaApi()
    let repository = repository(FakeStore(session), api)
    let item = issue(
      "issue-backup", "Backup Issue",
      "http://primary.example:5000/api/Image/chapter-cover?chapterId=1&apiKey=old")
    let uri = try #require(try await repository.getCoverUri(item: item, variant: .Grid))
    #expect(try uri.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true)
    #expect(
      api.calls.withLock { $0 } == [
        [
          "http://backup.example:5000/api/Image/chapter-cover?chapterId=1&apiKey=old",
          "access-token", "api-key",
        ]
      ])
  }

  @Test("cachedCover reuses primary address cache while connected through backup address")
  func cachedCoverReusesPrimaryAddressCacheWhileConnectedThroughBackupAddress() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    let repository = repository(FakeStore(session))
    let backup = issue(
      "issue-address-reuse", "Address Reuse Issue",
      "http://backup.example:5000/api/Image/chapter-cover?chapterId=1&apiKey=new")
    let primary = backup.copy {
      $0.coverUrl = "http://primary.example:5000/api/Image/chapter-cover?chapterId=1&apiKey=old"
    }
    let original = try await seed(primary)
    let cached = try #require(repository.cachedCover(item: backup, variant: .Grid))
    #expect(cached.uri == original)
    #expect(cached.isPersistent)
    #expect(!cached.matchesRequestedVariant)
  }

  @Test func addedCoverAccessUsesActiveServerAndSharedStorageNames() {
    let store = FakeStore(session)
    let access = KavitaCoverAccess(credentialStore: store)
    let item = issue(
      "issue-backup", "Backup Issue",
      "http://primary.example:5000/api/Image/chapter-cover?chapterId=1&apiKey=old")
    #expect(
      access.remoteCoverUrl(item: item)
        == "http://backup.example:5000/api/Image/chapter-cover?chapterId=1&apiKey=old")
    #expect(
      access.backfillTarget(item: item)
        == DownloadedRemoteCoverBackfillTarget(
          storage: .init(
            storageDirectoryName: KAVITA_COVER_DIRECTORY_NAME,
            legacyDirectoryName: KAVITA_LEGACY_COVER_DIRECTORY_NAME),
          baseFileName: item.remoteCacheFileName(extension: "cover"),
          legacyBaseFileNames: item.remoteLegacyCacheFileNames(extension: "cover", session: session)
        ))
    let source: any RemoteCoverDataSource = repository(store)
    #expect(!source.usesRemoteDisplayFallback)
  }
}

private final class RecordingCoverKavitaApi: StubKavitaApi {
  let calls = Mutex<[[String?]]>([])
  func downloadCover(accessToken: String, coverUrl: String, apiKey: String?) async throws -> Data {
    calls.withLock { $0.append([coverUrl, accessToken, apiKey]) }
    return try validCoverBytes()
  }
}

private func validCoverBytes() throws -> Data {
  let context = try #require(
    CGContext(
      data: nil, width: 6, height: 9, bitsPerComponent: 8, bytesPerRow: 24,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
  )
  context.setFillColor(red: 0, green: 0, blue: 1, alpha: 1)
  context.fill(CGRect(x: 0, y: 0, width: 6, height: 9))
  let bytes = NSMutableData()
  let destination = try #require(
    CGImageDestinationCreateWithData(bytes, "public.jpeg" as CFString, 1, nil))
  CGImageDestinationAddImage(
    destination, try #require(context.makeImage()),
    [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
  try #require(CGImageDestinationFinalize(destination))
  return bytes as Data
}
